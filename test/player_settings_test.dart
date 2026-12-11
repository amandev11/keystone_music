import 'package:aurora_music/core/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Player background defaults to album art and persists changes', () async {
    SharedPreferences.setMockInitialValues({'vinylSize': 0.9});
    final settings = await Settings.load();
    expect(settings.playerBackground, 'albumArt');
    var notifications = 0;
    settings.addListener(() => notifications++);
    settings.playerBackground = 'black';
    expect(notifications, 1);
    final restored = await Settings.load();
    expect(restored.playerBackground, 'black');
    expect(restored.vinylSize, 0.9);
  });
}
