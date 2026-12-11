import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models.dart';
import '../core/settings.dart';

String _s(Object? v) => v == null ? '' : '$v';
Map<dynamic, dynamic>? _m(Object? v) => v is Map ? v : null;
List<dynamic> _l(Object? v) => v is List ? v : const [];

/// TheAudioDB API: album details, tracklists, music videos.
/// Free tier: 2 req/s, API key optional but recommended.
class TheAudioDbApi {
  TheAudioDbApi(this._settings, {http.Client? client, String? apiKey})
      : _http = client ?? http.Client(),
        _apiKey = apiKey ?? const String.fromEnvironment('AUDIODB_API_KEY');

  final Settings _settings;
  final http.Client _http;
  final String _apiKey;

  static const _base = 'https://www.theaudiodb.com/api/v1/json';

  String _keyPart() => _apiKey.isEmpty ? '2' : _apiKey; // '2' is the free demo key

  Future<Map<dynamic, dynamic>?> _get(String endpoint,
      [Map<String, String> q = const {}]) async {
    try {
      final url = Uri.parse('$_base/$_keyPart()/$endpoint.php').replace(
        queryParameters: q.isEmpty ? null : q,
      );
      final res = await _http.get(
        _settings.proxied(url),
        headers: {'User-Agent': 'KeystoneMusic/1.0'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is Map && j['error'] != null) return null;
      return j is Map ? j : null;
    } catch (_) {
      return null;
    }
  }

  /// Search album by name.
  Future<List<CatalogItem>> searchAlbums(String query,
      {int limit = 10}) async {
    final data = await _get('searchalbum', {'s': query});
    final albums = _l(data?['album']);
    return [
      for (final a in albums.take(limit))
        if (a is Map && _s(a['idAlbum']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.album,
            id: 'adb:${a['idAlbum']}',
            title: _s(a['strAlbum']),
            subtitle: _s(a['strArtist']),
            year: int.tryParse(_s(a['intYearReleased'])) ?? 0,
            imageUrl: _s(a['strAlbumThumb']),
            description: _s(a['strGenre']),
          ),
    ];
  }

  /// Get album details with tracklist.
  Future<CollectionPage?> album(String id) async {
    final data = await _get('track', {'m': id});
    if (data == null) return null;
    final tracksData = _l(data['track']);
    final firstTrack = tracksData.isNotEmpty ? _m(tracksData.first) : null;
    final albumName = firstTrack != null ? _s(firstTrack['strAlbum']) : '';
    final artistName = firstTrack != null ? _s(firstTrack['strArtist']) : '';
    final albumThumb = firstTrack != null ? _s(firstTrack['strAlbumThumb']) : '';
    return CollectionPage(
      id: 'adb:$id',
      kind: ItemKind.album,
      title: albumName,
      subtitle: artistName,
      year: firstTrack != null
          ? int.tryParse(_s(firstTrack['intYearReleased'])) ?? 0
          : 0,
      imageUrl: albumThumb,
      description: firstTrack != null ? _s(firstTrack['strGenre']) : '',
      tracks: [
        for (final t in tracksData)
          if (t is Map && _s(t['idTrack']).isNotEmpty)
            Track(
              mediaId: 'adb:${t['idTrack']}',
              title: _s(t['strTrack']),
              artist: artistName,
              album: albumName,
              durationMs: (int.tryParse(_s(t['intDuration'])) ?? 0) * 1000,
              uri: 'adb:${t['idTrack']}',
              artworkUri: albumThumb,
            ),
      ],
    );
  }

  /// Search artist.
  Future<List<CatalogItem>> searchArtists(String query,
      {int limit = 10}) async {
    final data = await _get('searchartist', {'s': query});
    final artists = _l(data?['artists']);
    return [
      for (final a in artists.take(limit))
        if (a is Map && _s(a['idArtist']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.artist,
            id: 'adb:${a['idArtist']}',
            title: _s(a['strArtist']),
            subtitle: _s(a['strGenre']),
            imageUrl: _s(a['strArtistThumb']),
            description: _s(a['strBiographyEN']),
          ),
    ];
  }

  /// Get artist albums.
  Future<List<CatalogItem>> artistAlbums(String artistId,
      {int limit = 20}) async {
    final data = await _get('album', {'i': artistId});
    final albums = _l(data?['album']);
    return [
      for (final a in albums.take(limit))
        if (a is Map && _s(a['idAlbum']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.album,
            id: 'adb:${a['idAlbum']}',
            title: _s(a['strAlbum']),
            subtitle: _s(a['strArtist']),
            year: int.tryParse(_s(a['intYearReleased'])) ?? 0,
            imageUrl: _s(a['strAlbumThumb']),
            description: _s(a['strGenre']),
          ),
    ];
  }

  /// Get artist top tracks.
  Future<List<Track>> artistTopTracks(String artistId,
      {int limit = 10}) async {
    final data = await _get('track', {'i': artistId});
    final tracksData = _l(data?['track']);
    return [
      for (final t in tracksData.take(limit))
        if (t is Map && _s(t['idTrack']).isNotEmpty)
          Track(
            mediaId: 'adb:${t['idTrack']}',
            title: _s(t['strTrack']),
            artist: _s(t['strArtist']),
            album: _s(t['strAlbum']),
            durationMs: (int.tryParse(_s(t['intDuration'])) ?? 0) * 1000,
            uri: 'adb:${t['idTrack']}',
            artworkUri: _s(t['strTrackThumb']),
          ),
    ];
  }
}