import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aurora_music/core/secrets.dart';
import 'package:aurora_music/core/settings.dart';
import 'package:aurora_music/sources/jiosaavn.dart';
import 'package:aurora_music/sources/source.dart';

void main() {
  test(
    'missing build keys stay empty instead of using crashing placeholders',
    () {
      expect(Secrets.poTokenApiKey, isNot(startsWith('REPLACE_')));
      expect(Secrets.poTokenRequestKey, isNot(startsWith('REPLACE_')));
      expect(Secrets.jiosaavnDesKey, isNot(startsWith('REPLACE_')));
    },
  );

  test('JioSaavn playback reports missing decryption configuration', () async {
    if (Secrets.jiosaavnDesKey.isNotEmpty) return;

    SharedPreferences.setMockInitialValues({});
    final source = JioSaavnSource(await Settings.load());

    await expectLater(
      source.stream('missing-key-test'),
      throwsA(isA<MissingSourceConfiguration>()),
    );
  });
}
