import 'package:aurora_music/core/settings.dart';
import 'package:aurora_music/sources/playlist_import.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only trusted HTTPS Apple Music links reach the HTTP client', () async {
    SharedPreferences.setMockInitialValues({});
    final requests = <Uri>[];
    final importer = PlaylistImporter(
      await Settings.load(),
      client: MockClient((request) async {
        requests.add(request.url);
        return http.Response('', 404);
      }),
    );
    for (final link in [
      'https://music.apple.com.example/playlist/test',
      'http://music.apple.com/playlist/test',
      'https://name@music.apple.com/playlist/test',
      'https://music.apple.com:444/playlist/test',
    ]) {
      expect(await importer.fromUrl(link), isNull);
    }
    expect(requests, isEmpty);
    const allowed = 'https://music.apple.com/playlist/test';
    await importer.fromUrl(allowed);
    expect(requests, [Uri.parse(allowed)]);
  });
}
