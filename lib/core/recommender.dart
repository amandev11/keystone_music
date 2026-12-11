import 'dart:math';

import 'models.dart';
import 'settings.dart';
import '../sources/artist_info.dart';

/// On-device taste model. Every start, skip and like is stored locally; nothing leaves the device.
///
/// Artist affinity = sum over plays of  weight * 0.5^(age / 21 days)
///   full listen +1, skip -1.5, like +4 (likes never decay below a floor, so old favourites stay).
/// Genre affinity tracks the genres of played artists with same decay.
/// Tracks the listener skipped quickly are pushed down, tracks heard in the last hours are held back
/// so the same few songs do not loop, and a weighted random draw keeps results varied.
class Recommender {
  Recommender(this.settings);
  final Settings settings;
  final _rng = Random();
  late final _artistInfoApi = ArtistInfoApi(settings);

  static const _halfLifeDays = 21.0;

  static String artistKey(String artist) {
    final first = artist
        .split(
          RegExp(
            r'\s*(,|&| x | feat\.?| ft\.?| and )\s*',
            caseSensitive: false,
          ),
        )
        .first;
    return first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9ऀ-෿ ]'), '').trim();
  }

  static String genreKey(String genre) =>
      genre.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();

  Map<String, double> _affinity() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final out = <String, double>{};
    for (final p in settings.plays) {
      final k = artistKey('${p['artist'] ?? ''}');
      if (k.isEmpty) continue;
      final ageDays = (now - ((p['ts'] as num?)?.toInt() ?? now)) / 86400000.0;
      final w = p['skip'] == true ? -1.5 : 1.0;
      out[k] = (out[k] ?? 0) + w * pow(0.5, ageDays / _halfLifeDays);
    }
    for (final m in likedTracks()) {
      final k = artistKey('${m['artist'] ?? ''}');
      if (k.isNotEmpty) out[k] = (out[k] ?? 0) + 4;
    }
    return out;
  }

  /// Genre affinity derived from the genres of played artists.
  Map<String, double> _genreAffinity() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final out = <String, double>{};
    for (final p in settings.plays) {
      final artist = '${p['artist'] ?? ''}';
      if (artist.isEmpty) continue;
      final ageDays = (now - ((p['ts'] as num?)?.toInt() ?? now)) / 86400000.0;
      final w = p['skip'] == true ? -1.5 : 1.0;
      final genres = _genresForArtist(artist);
      for (final g in genres) {
        final k = genreKey(g);
        if (k.isEmpty) continue;
        out[k] = (out[k] ?? 0) + w * 0.7 * pow(0.5, ageDays / _halfLifeDays);
      }
    }
    for (final m in likedTracks()) {
      final artist = '${m['artist'] ?? ''}';
      final genres = _genresForArtist(artist);
      for (final g in genres) {
        final k = genreKey(g);
        if (k.isNotEmpty) out[k] = (out[k] ?? 0) + 2.0;
      }
    }
    return out;
  }

  /// Fetch and cache genres for an artist.
  List<String> _genresForArtist(String artist) {
    final k = artistKey(artist);
    if (_genreCache.containsKey(k)) return _genreCache[k]!;
    final genres = _artistInfoApi.getCachedGenres(artist);
    _genreCache[k] = genres;
    return genres;
  }

  final Map<String, List<String>> _genreCache = {};

  List<Map<String, dynamic>> likedTracks() {
    for (final p in settings.playlists) {
      if (p['id'] == 'liked')
        return [
          for (final m in (p['tracks'] as List))
            Map<String, dynamic>.from(m as Map),
        ];
    }
    return const [];
  }

  bool get hasTaste => _affinity().values.any((v) => v > 0.5) ||
      _genreAffinity().values.any((v) => v > 0.3);

  /// Display names of the artists the listener leans towards, best first.
  List<String> topArtists({int n = 5}) {
    final names = <String, String>{};
    for (final p in settings.plays.reversed) {
      final a = '${p['artist'] ?? ''}';
      names.putIfAbsent(
        artistKey(a),
        () => a.split(RegExp(r'\s*(,|&)\s*')).first,
      );
    }
    for (final m in likedTracks()) {
      final a = '${m['artist'] ?? ''}';
      names.putIfAbsent(
        artistKey(a),
        () => a.split(RegExp(r'\s*(,|&)\s*')).first,
      );
    }
    final aff =
        _affinity().entries
            .where((e) => e.value > 0 && names.containsKey(e.key))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in aff.take(n)) names[e.key]!];
  }

  /// Top genres the listener leans towards.
  List<String> topGenres({int n = 5}) {
    final aff = _genreAffinity().entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in aff.take(n)) e.key];
  }

  Set<String> get _recentlyHeard {
    final cutoff = DateTime.now().millisecondsSinceEpoch - 3 * 3600 * 1000;
    return {
      for (final p in settings.plays)
        if (((p['ts'] as num?)?.toInt() ?? 0) > cutoff) '${p['id']}',
    };
  }

  Set<String> get _skipped => {
    for (final p in settings.plays)
      if (p['skip'] == true) '${p['id']}',
  };

  double score(Track t, [Map<String, double>? aff]) {
    final artistAff = (aff ?? _affinity())[artistKey(t.artist)] ?? 0;
    final genreAff = _genreAffinityForTrack(t);
    var s = 1 + max(-0.8, min(artistAff, 12)) * 0.5;
    s += max(0, min(genreAff, 8)) * 0.3;
    if (_skipped.contains(t.mediaId)) s *= 0.25;
    if (_recentlyHeard.contains(t.mediaId)) s *= 0.3;
    return max(0.05, s);
  }

  double _genreAffinityForTrack(Track t) {
    final genres = _genresForArtist(t.artist);
    if (genres.isEmpty) return 0;
    final gAff = _genreAffinity();
    double maxAff = 0;
    for (final g in genres) {
      final k = genreKey(g);
      final aff = gAff[k] ?? 0;
      if (aff > maxAff) maxAff = aff;
    }
    return maxAff;
  }

  /// Weighted shuffle (Efraimidis-Spirakis): liked artists/genres surface earlier, but order stays random.
  List<Track> rank(List<Track> tracks) {
    final aff = _affinity();
    final keyed = [
      for (final t in tracks)
        (t, pow(_rng.nextDouble(), 1 / score(t, aff)).toDouble()),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final e in keyed) e.$1];
  }
}
