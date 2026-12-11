import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import '../theme/styles.dart';
import '../theme/theme.dart';

/// True when the Glass (Apple design) style is active: SF type, Cupertino controls and large titles.
bool isApple(BuildContext context) => context.spec.style == UiStyle.classic;

/// A switch that is a real iOS switch in the Glass style and the themed Material switch elsewhere.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => isApple(context)
      ? CupertinoSwitch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: const Color(0xFF34C759),
        )
      : Switch(value: value, onChanged: onChanged);
}

/// Wraps a tab's page in a large-title navigation bar that collapses on scroll (iOS "large title").
/// The page keeps its own scroll view; NestedScrollView joins the two so the title collapses with it.
/// In the Glass style, Listen Now tints its background from the current artwork.
class LargeTitlePage extends StatelessWidget {
  const LargeTitlePage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => NestedScrollView(
    headerSliverBuilder: (context, _) => [
      if (isApple(context) && title == 'Listen Now')
        ValueListenableBuilder<Color?>(
          valueListenable: AppController.I.tint,
          builder: (context, art, _) {
            final base = context.bg.withValues(alpha: 0.72);
            if (art == null) return CupertinoSliverNavigationBar(
              largeTitle: Text(title),
              automaticallyImplyLeading: false,
              backgroundColor: base,
            );
            return CupertinoSliverNavigationBar(
              largeTitle: Text(title),
              automaticallyImplyLeading: false,
              backgroundColor: Color.lerp(base, art, 0.55)!,
            );
          },
        )
      else
        CupertinoSliverNavigationBar(
          largeTitle: Text(title),
          automaticallyImplyLeading: false,
          backgroundColor: context.bg.withValues(alpha: 0.72),
        ),
    ],
    body: child,
  );
}

/// SF Symbols-style icons for the tab bar in the Glass style.
IconData appleTabIcon(String label, {required bool active}) => switch (label) {
  'Home' => active ? CupertinoIcons.house_fill : CupertinoIcons.house,
  'Explore' => active ? CupertinoIcons.compass_fill : CupertinoIcons.compass,
  'Library' =>
    active ? CupertinoIcons.music_albums_fill : CupertinoIcons.music_albums,
  'Search' => CupertinoIcons.search,
  _ => active ? CupertinoIcons.settings_solid : CupertinoIcons.settings,
};
