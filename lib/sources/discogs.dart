import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models.dart';
import '../core/settings.dart';

String _s(Object? v) => v == null ? '' : '$v';
List<dynamic> _l(Object? v) => v is List ? v : const [];

/// Discogs API: open music database with detailed releases, genres, styles.
/// Requires user-agent with contact info. Free tier: 60 req/min.
class DiscogsApi {
  DiscogsApi(this._settings, {http.Client? client})
      : _http = client ?? http.Client();

  final Settings _settings;
  final http.Client _http;

  static const _base = 'https://api.discogs.com';
  static const _userAgent = 'KeystoneMusic/1.0';

  Future<Map<dynamic, dynamic>?> _get(String path,
      [Map<String, String> q = const {}]) async {
    try {
      final url = Uri.parse('$_base$path').replace(
        queryParameters: q.isEmpty ? null : q,
      );
      final res = await _http.get(
        _settings.proxied(url),
        headers: {'User-Agent': _userAgent},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is Map && j['error'] != null) return null;
      return j is Map ? j : null;
    } catch (_) {
      return null;
    }
  }

  /// Search releases by artist/title, returns release IDs.
  Future<List<CatalogItem>> searchReleases(String query,
      {int limit = 20}) async {
    final data = await _get('/database/search', {
      'q': query,
      'type': 'release',
      'per_page': '$limit',
    });
    final results = _l(data?['results']);
    return [
      for (final r in results)
        if (r is Map && _s(r['id']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.album,
            id: 'dg:${r['id']}',
            title: _s(r['title']),
            subtitle: _s(r['artist']),
            year: int.tryParse(_s(r['year'])) ?? 0,
            imageUrl: _s(r['cover_image']),
            description: (_l(r['genre']) + _l(r['style'])).join(', '),
          ),
    ];
  }

  /// Get release details with tracklist.
  Future<CollectionPage?> release(String id) async {
    final data = await _get('/releases/$id');
    if (data == null) return null;
    final artists = _l(data['artists']);
    final artistName = artists.isNotEmpty && artists.first is Map
        ? _s(artists.first['name'])
        : _s(data['artist']);
    final genres = _l(data['genres']);
    final styles = _l(data['styles']);
    final tracklist = _l(data['tracklist']);
    return CollectionPage(
      id: 'dg:$id',
      kind: ItemKind.album,
      title: _s(data['title']),
      subtitle: artistName,
      year: int.tryParse(_s(data['year'])) ?? 0,
      imageUrl: _s(data['cover_image']),
      description: [...genres, ...styles].join(', '),
      tracks: [
        for (final t in tracklist)
          if (t is Map)
            Track(
              mediaId: 'dg:${t['id']}',
              title: _s(t['title']),
              artist: artistName,
              album: _s(data['title']),
              durationMs: (int.tryParse(_s(t['duration'])) ?? 0) * 1000,
              uri: 'dg:${t['id']}',
              artworkUri: _s(data['cover_image']),
            ),
      ],
    );
  }

  /// Get artist releases.
  Future<List<CatalogItem>> artistReleases(String artistId,
      {int limit = 20}) async {
    final data = await _get('/artists/$artistId/releases', {
      'sort': 'year',
      'sort_order': 'desc',
      'per_page': '$limit',
    });
    final releases = _l(data?['releases']);
    return [
      for (final r in releases)
        if (r is Map && _s(r['id']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.album,
            id: 'dg:${r['id']}',
            title: _s(r['title']),
            subtitle: _s(r['artist']),
            year: int.tryParse(_s(r['year'])) ?? 0,
            imageUrl: _s(r['cover_image']),
            description: (_l(r['genre']) + _l(r['style'])).join(', '),
          ),
    ];
  }

  /// Search artists.
  Future<List<CatalogItem>> searchArtists(String query,
      {int limit = 10}) async {
    final data = await _get('/database/search', {
      'q': query,
      'type': 'artist',
      'per_page': '$limit',
    });
    final results = _l(data?['results']);
    return [
      for (final r in results)
        if (r is Map && _s(r['id']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.artist,
            id: 'dg:${r['id']}',
            title: _s(r['title']),
            imageUrl: _s(r['cover_image']),
          ),
    ];
  }
}