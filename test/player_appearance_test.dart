import 'package:aurora_music/app.dart';
import 'package:aurora_music/backend/backend.dart';
import 'package:aurora_music/core/models.dart';
import 'package:aurora_music/core/settings.dart';
import 'package:aurora_music/sources/lyrics.dart';
import 'package:aurora_music/ui/player/vinyl_deck.dart';
import 'package:aurora_music/ui/screens/appearance_screen.dart';
import 'package:aurora_music/ui/theme/styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Clock extends ChangeNotifier implements PositionClock {
  @override
  double get fraction => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller implements AppController {
  _Controller(this.settings);
  @override
  final Settings settings;
  @override
  final PositionClock clock = _Clock();
  @override
  final _Backend backend = _Backend();
  @override
  final tint = ValueNotifier<Color?>(null);
  @override
  final waveform = ValueNotifier<List<double>>([]);
  @override
  Future<Lyrics?> lyricsFor(Track t) => Future.value(null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Backend implements Backend {
  @override
  final ValueNotifier<Snapshot> snapshot = ValueNotifier(const Snapshot());
  @override
  final progress = ValueNotifier(const Progress());
  @override
  final frame = AudioFrame();
  @override
  final spatial = ValueNotifier(false);
  @override
  final mixInfo = ValueNotifier<String?>(null);
  @override
  final ValueNotifier<double?> blendProgress = ValueNotifier<double?>(null);
  @override
  final ValueNotifier<double> volume = ValueNotifier<double>(1.0);
  @override
  bool get hasBeatEngine => false;
  @override
  bool get canMixNow => false;
  @override
  void setFrameActive(bool active) {}
  @override
  Future<bool> spatialAvailable() async => false;
  @override
  Future<void> setVolume(double v) async => volume.value = v.clamp(0.0, 1.0);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Settings settings;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await Settings.load();
    AppController.I = _Controller(settings);
  });

  testWidgets('Custom exposes every player and size for both vinyl styles', (tester) async {
    tester.view.physicalSize = const Size(1800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    settings.uiStyle = 'custom';
    await tester.pumpWidget(const MaterialApp(home: MediaQuery(data: MediaQueryData(size: Size(1800, 4000), textScaler: TextScaler.linear(0.8)), child: Scaffold(body: AppearanceScreen()))));
    // Find all ChoiceChips in the player style section (they appear after 'Player' PanelLabel)
    final playerStyleChips = find.byWidgetPredicate((widget) =>
        widget is ChoiceChip && widget.label is Text &&
        ['Cassette', 'Grain poster', 'Big vinyl', 'Retro CD', 'Match style', 'Classic', 'Vinyl', 'Orbit', 'Poster', 'Editorial'].contains((widget.label as Text).data));
    for (final name in ['Cassette', 'Grain poster', 'Big vinyl', 'Retro CD']) {
      expect(find.descendant(of: playerStyleChips, matching: find.text(name)), findsOneWidget);
    }
    for (final style in PlayerStyle.values) {
      settings.playerStyle = style.name;
      await tester.pump();
      expect(find.text('Vinyl record size'),
          style == PlayerStyle.vinyl || style == PlayerStyle.bigVinyl
              ? findsOneWidget : findsNothing);
      for (final label in ['Horizontal position', 'Vertical position', 'Flip to right']) {
        expect(find.text(label), style == PlayerStyle.bigVinyl ? findsOneWidget : findsNothing);
      }
      for (final label in ['Original', 'Wood', 'Acrylic', 'Album cover', 'Tinted glass', 'Clear glass']) {
        expect(find.text(label), style == PlayerStyle.vinyl ? findsOneWidget : findsNothing);
      }
      if (style == PlayerStyle.bigVinyl || style == PlayerStyle.vinyl) {
        final slider = tester.widget<Slider>(find.descendant(
          of: find.widgetWithText(ListTile, 'Vinyl record size'), matching: find.byType(Slider),
        ));
        expect(slider.min, style == PlayerStyle.bigVinyl ? 0.6 : 0.8);
        expect(slider.max, style == PlayerStyle.bigVinyl ? 1.6 : 1.15);
      }
      expect(find.text('Cover colours'), findsNWidgets(2));
      expect(find.text('Black'), findsOneWidget);
    }
  });

  for (final big in [false, true]) {
    testWidgets('${big ? 'Big vinyl' : 'Vinyl'} respects saved size', (tester) async {
      for (final size in (big ? [0.6, 1.0, 1.6] : [0.8, 1.0, 1.15])) {
        if (big) {
          settings.bigVinylSize = size;
        } else {
          settings.vinylSize = size;
        }
        await tester.pumpWidget(MaterialApp(home: Center(child: SizedBox(
          width: 300, height: 300,
          child: VinylDeck(key: ValueKey(size), track: null, playing: false, big: big),
        ))));
        final circles = tester.widgetList<Positioned>(find.descendant(
          of: find.byType(VinylDeck), matching: find.byType(Positioned),
        )).where((p) => p.width != null && p.width == p.height);
        expect(circles.first.width, closeTo(300 * (big ? 1.64 : 0.76) * size, 0.001));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
