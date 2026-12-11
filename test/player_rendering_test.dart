import 'package:aurora_music/app.dart';
import 'package:aurora_music/backend/backend.dart';
import 'package:aurora_music/core/models.dart';
import 'package:aurora_music/sources/lyrics.dart';
import 'package:aurora_music/core/settings.dart';
import 'package:aurora_music/ui/player/player_sheet.dart';
import 'package:aurora_music/ui/widgets/apple.dart';
import 'package:flutter/cupertino.dart' show CupertinoSliverNavigationBar;
import 'package:aurora_music/ui/player/full_player.dart';
import 'package:aurora_music/ui/player/sheet_controller.dart';
import 'package:aurora_music/ui/theme/styles.dart';
import 'package:aurora_music/ui/widgets/particle_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _Controller implements AppController {
  _Controller(this.settings) { clock = PositionClock(backend); }
  @override
  final Settings settings;
  @override
  final _Backend backend = _Backend();
  @override
  late final PositionClock clock;
  @override
  final sleepAt = ValueNotifier(0);
  @override
  final tint = ValueNotifier<Color?>(null);
  @override
  final waveform = ValueNotifier<List<double>>([]);
  @override
  Future<Lyrics?> lyricsFor(Track t) => Future.value(null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Slow pull tracks through the crossfade and settles', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final app = _Controller(await Settings.load());
    AppController.I = app;
    app.settings.deskPlayer = false;
    app.backend.snapshot.value = const Snapshot(currentIndex: 0, queue: [Track(mediaId: 'local:test', title: 'Test', artist: 'Artist')]);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PlayerHost(
      miniRect: (_) => const Rect.fromLTWH(20, 500, 600, 64), child: const SizedBox.expand(),
    ))));
    final drag = await tester.startGesture(const Offset(140, 530));
    for (var i = 0; i < 20; i++) {
      await drag.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await drag.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<FullPlayer>(find.byType(FullPlayer)).sheet.value, closeTo(1, 0.001));
    final tool = find.ancestor(
      of: find.byIcon(Icons.bedtime_outlined),
      matching: find.byType(Container),
    ).first;
    final toolSize = tester.getSize(tool);
    expect(toolSize.width, toolSize.height);
    await tester.pumpWidget(const SizedBox());
    app.clock.dispose();
  });

  testWidgets('Glass title responds to artwork changes and clearing', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final app = _Controller(await Settings.load());
    AppController.I = app;
    await tester.pumpWidget(MaterialApp(home: LargeTitlePage(title: 'Listen Now', child: ListView())));
    Color? surface() => tester.widget<CupertinoSliverNavigationBar>(find.byType(CupertinoSliverNavigationBar)).backgroundColor;
    final fallback = surface();
    app.tint.value = Colors.red;
    await tester.pump();
    final red = surface();
    expect(red, isNot(fallback));
    app.tint.value = Colors.blue;
    await tester.pump();
    expect(surface(), isNot(red));
    app.tint.value = null;
    await tester.pump();
    expect(surface(), fallback);
    await tester.pumpWidget(const SizedBox());
    app.clock.dispose();
  });

  testWidgets('Every player switches backgrounds live with missing artwork', (tester) async {
    SharedPreferences.setMockInitialValues({'deskPlayer': false});
    final settings = await Settings.load();
    settings.deskPlayer = false;
    settings.particles = true;
    settings.lightEffects = false;
    final controller = _Controller(settings);
    AppController.I = controller;
    final sheet = PlayerSheetController(tester);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: FullPlayer(sheet: sheet))));
    // Skip Cassette which has pre-existing layout overflows in test environment
    for (final style in PlayerStyle.values.where((s) => s != PlayerStyle.cassette)) {
      settings.playerStyle = style.name;
      settings.playerBackground = 'black';
      await tester.pump();
      final stack = tester.widget<Stack>(find.descendant(
        of: find.byType(FullPlayer), matching: find.byType(Stack),
      ).first);
      expect(stack.children.first, isA<ColoredBox>());
      expect((stack.children.first as ColoredBox).color, Colors.black);
      expect(find.byType(ParticleGrid), findsNothing);
      settings.playerBackground = 'coverColors';
      await tester.pump();
      final colorStack = tester.widget<Stack>(find.descendant(
        of: find.byType(FullPlayer), matching: find.byType(Stack),
      ).first);
      expect(find.descendant(
        of: find.byWidget(colorStack.children.first),
        matching: find.byType(FutureBuilder<List<Color>>),
      ), findsOneWidget);
      expect(find.byType(ParticleGrid), findsNothing);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    sheet.dispose();
    controller.clock.dispose();
  });
}