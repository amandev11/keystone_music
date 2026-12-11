import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import '../app.dart';
import '../backend/backend.dart';

/// Mirrors the current song into platform widgets:
/// - iOS: WidgetKit (home screen + Lock Screen + Live Activity)
/// - Android: Glance widgets via platform channel
/// - Other platforms: no widget host
class WidgetSync {
  WidgetSync(this._backend) {
    if (!_supported) return;
    unawaited(_init());
    _backend.snapshot.addListener(_push);
  }

  static const appGroup = 'group.com.aurora.music';
  static const iosWidgetName = 'AuroraNowPlaying';
  static const androidWidgetProvider = 'com.aurora.music.AuroraWidgetProvider';

  final Backend _backend;
  String? _last;
  String _group = appGroup;
  static const _live = MethodChannel('aurora/liveactivity');
  static const _androidWidget = MethodChannel('aurora/widget');

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
       defaultTargetPlatform == TargetPlatform.android);

  Future<void> _init() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        var group = appGroup;
        try {
          // Sideloaded installs get a renamed App Group; the native side reports the real one.
          group =
              (await const MethodChannel('aurora/pcm')
                  .invokeMethod<String>('appGroup')) ??
              appGroup;
        } catch (_) {}
        _group = group;
        await HomeWidget.setAppGroupId(group);
      }
      _push();
    } catch (e) {
      debugPrint('widget init failed: $e');
    }
  }

  void _push() {
    final s = _backend.snapshot.value;
    final t = s.current;
    final key = '${t?.mediaId}|${s.isPlaying}';
    if (key == _last) return;
    _last = key;
    unawaited(_write(t?.title, t?.artist, t?.artworkUri, s.isPlaying));
  }

  Future<void> _write(
    String? title,
    String? artist,
    String? art,
    bool playing,
  ) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await HomeWidget.saveWidgetData<String>('title', title ?? '');
        await HomeWidget.saveWidgetData<String>('artist', artist ?? '');
        await HomeWidget.saveWidgetData<String>(
          'art',
          (art != null && art.startsWith('http')) ? art : '',
        );
        await HomeWidget.saveWidgetData<bool>('playing', playing);
        await HomeWidget.updateWidget(iOSName: iosWidgetName);
        // Lock Screen poster (Live Activity): ends itself when nothing is loaded or the setting is off.
        final on = AppController.I.settings.lockPoster;
        await _live.invokeMethod<void>('update', {
          'title': on ? (title ?? '') : '',
          'artist': artist ?? '',
          'playing': playing,
          'art': art ?? '',
          'group': _group,
        });
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        // Send to Android Glance widget via platform channel
        await _androidWidget.invokeMethod('updateWidget', {
          'title': title ?? '',
          'artist': artist ?? '',
          'art': (art != null && art.startsWith('http')) ? art : '',
          'playing': playing,
        });
      }
    } catch (e) {
      debugPrint('widget update failed: $e');
    }
  }

  /// Tells the platform widget which look to use.
  static Future<void> setTheme(String name) async {
    if (kIsWeb) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await HomeWidget.saveWidgetData<String>('theme', name);
        await HomeWidget.updateWidget(iOSName: iosWidgetName);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await const MethodChannel('aurora/widget').invokeMethod('setTheme', {'name': name});
      }
    } catch (e) {
      debugPrint('widget theme failed: $e');
    }
  }

  void dispose() => _backend.snapshot.removeListener(_push);
}
