import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models.dart';
import '../core/settings.dart';

String _s(Object? v) => v == null ? '' : '$v';
Map<dynamic, dynamic>? _m(Object? v) => v is Map ? v : null;
List<dynamic> _l(Object? v) => v is List ? v : const [];

/// Last.fm API: similar artists, top tracks, tags/genres.
/// Requires API key (free tier: 5 req/s).
class LastFmApi {
  LastFmApi(this._settings, {http.Client? client, String? apiKey})
      : _http = client ?? http.Client(),
        _apiKey = apiKey ?? const String.fromEnvironment('LASTFM_API_KEY');

  final Settings _settings;
  final http.Client _http;
  final String _apiKey;

  static const _base = 'https://ws.audioscrobbler.com/2.0/';

  Future<Map<dynamic, dynamic>?> _get(String method,
      [Map<String, String> q = const {}]) async {
    if (_apiKey.isEmpty) return null;
    try {
      final url = Uri.parse(_base).replace(queryParameters: {
        'method': method,
        'api_key': _apiKey,
        'format': 'json',
        ...q,
      });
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

  /// Get similar artists for seed artist.
  Future<List<CatalogItem>> similarArtists(String artist,
      {int limit = 10}) async {
    final data = await _get('artist.getSimilar', {
      'artist': artist,
      'limit': '$limit',
    });
    final artists = _l(_m(data?['similarartists'])?['artist']);
    return [
      for (final a in artists)
        if (a is Map && _s(a['name']).isNotEmpty)
          CatalogItem(
            kind: ItemKind.artist,
            id: 'lfm:${_s(a['name']).toLowerCase().replaceAll(' ', '_')}',
            title: _s(a['name']),
            imageUrl: _pic(_l(a['image'])),
          ),
    ];
  }

  /// Get top tracks for artist.
  Future<List<Track>> artistTopTracks(String artist,
      {int limit = 10}) async {
    final data = await _get('artist.getTopTracks', {
      'artist': artist,
      'limit': '$limit',
    });
    final tracks = _l(_m(data?['toptracks'])?['track']);
    return [
      for (final t in tracks)
        if (t is Map && _s(t['name']).isNotEmpty)
          Track(
            mediaId: 'lfm:${_s(t['name']).toLowerCase().replaceAll(' ', '_')}_${_s(t['artist']['name']).toLowerCase().replaceAll(' ', '_')}',
            title: _s(t['name']),
            artist: _s(t['artist']['name']),
            durationMs: (int.tryParse(_s(t['duration'])) ?? 0) * 1000,
            uri: 'lfm:${_s(t['name'])}',
            artworkUri: _pic(_l(t['image'])),
          ),
    ];
  }

  /// Get tracks by tag/genre.
  Future<List<Track>> tagTopTracks(String tag,
      {int limit = 20}) async {
    final data = await _get('tag.getTopTracks', {
      'tag': tag,
      'limit': '$limit',
    });
    final tracks = _l(_m(data?['tracks'])?['track']);
    return [
      for (final t in tracks)
        if (t is Map && _s(t['name']).isNotEmpty)
          Track(
            mediaId: 'lfm:${_s(t['name']).toLowerCase().replaceAll(' ', '_')}_${_s(t['artist']['name']).toLowerCase().replaceAll(' ', '_')}',
            title: _s(t['name']),
            artist: _s(t['artist']['name']),
            durationMs: (int.tryParse(_s(t['duration'])) ?? 0) * 1000,
            uri: 'lfm:${_s(t['name'])}',
            artworkUri: _pic(_l(t['image'])),
          ),
    ];
  }

  /// Get top tags for artist (genres).
  Future<List<String>> artistTags(String artist) async {
    final data = await _get('artist.getTopTags', {'artist': artist});
    final tags = _l(_m(data?['toptags'])?['tag']);
    return [
      for (final t in tags)
        if (t is Map && _s(t['name']).isNotEmpty) _s(t['name']),
    ].take(10).toList();
  }

  String? _pic(List<dynamic> images) {
    for (final i in images) {
      if (i is Map) {
        final size = _s(i['size']);
        if (size == 'extralarge' || size == 'large' || size == 'medium') {
          final url = _s(i['#text']);
          if (url.isNotEmpty) return url;
        }
      }
    }
    return null;
  }
}