import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../backend/backend.dart';
import '../../core/models.dart';
import '../theme/theme.dart';
import '../widgets/artwork.dart';
import '../widgets/audio_controls.dart';
import '../widgets/glass.dart';
import '../widgets/like_button.dart';
import '../widgets/playlists.dart';
import 'full_player.dart';
import 'sheet_controller.dart';

/// Overlays [child] with the player. The same rounded surface morphs between the floating mini-player
/// pill and the full-screen player: rect, corner radius and cross-fade are all functions of one
/// spring-driven value, and the full player is laid out at final size the whole time so nothing
/// re-flows mid-gesture. The pill is hidden while the queue is empty and slides in once a song loads.
class PlayerHost extends StatefulWidget {
  const PlayerHost({
    super.key,
    required this.child,
    required this.miniRect,
    this.repaint,
    this.barStyle = false,
  });

  final Widget child;

  /// Where the mini-player pill sits for a given host size; re-evaluated whenever [repaint] fires.
  final Rect Function(Size size) miniRect;
  final Listenable? repaint;

  /// Desktop top-bar pill (square-ish, centred title, progress hairline) instead of the floating phone pill.
  final bool barStyle;

  @override
  State<PlayerHost> createState() => _PlayerHostState();
}

class _PlayerHostState extends State<PlayerHost>
    with SingleTickerProviderStateMixin {
  late final PlayerSheetController sheet = PlayerSheetController(this);
  bool _wasOpening = false;

  /// Closes the on-screen keyboard (search field etc.) as soon as the player starts opening.
  void _closeKeyboardWhenOpening() {
    final opening = sheet.animation.value > 0.02;
    if (opening && !_wasOpening) {
      FocusManager.instance.primaryFocus?.unfocus();
      SystemChannels.textInput
          .invokeMethod<void>('TextInput.hide')
          .catchError((_) {});
    }
    _wasOpening = opening;
  }

  @override
  void initState() {
    super.initState();
    sheet.animation.addListener(_closeKeyboardWhenOpening);
  }

  @override
  void dispose() {
    sheet.animation.removeListener(_closeKeyboardWhenOpening);
    sheet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backend = AppController.I.backend;
    return ValueListenableBuilder<Snapshot>(
      valueListenable: backend.snapshot,
      builder: (context, snap, _) {
        final hasTrack = snap.current != null;
        return LayoutBuilder(
          builder: (context, c) {
            final size = Size(c.maxWidth, c.maxHeight);
            final full = Offset.zero & size;
            return AnimatedBuilder(
              animation: Listenable.merge([
                sheet.animation,
                if (widget.repaint != null) widget.repaint!,
              ]),
              builder: (context, _) {
                final mini = widget.miniRect(size);
                sheet.travel = mini.top.clamp(200.0, 4000.0);
                final t = sheet.animation.value;
                final tc = t.clamp(0.0, 1.0);
                final rect = Rect.lerp(mini, full, t)!;
                final radius =
                    (widget.barStyle ? 6.0 : mini.height / 2) * (1 - tc);
                final miniOpacity = (1 - tc * 4).clamp(0.0, 1.0);
                final fullOpacity = ((tc - 0.12) / 0.55).clamp(0.0, 1.0);
                return PopScope(
                  canPop: !(hasTrack && sheet.isExpanded),
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) sheet.collapse();
                  },
                  child: Stack(
                    children: [
                      Positioned.fill(child: widget.child),
                      Positioned.fromRect(
                        rect: rect,
                        // Nothing loaded: the player stays out of sight and slides in when a song starts.
                        child: IgnorePointer(
                          ignoring: !hasTrack,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 280),
                            opacity: hasTrack ? 1 : 0,
                            child: AnimatedSlide(
                              duration: const Duration(milliseconds: 380),
                              curve: Curves.easeOutCubic,
                              offset: hasTrack
                                  ? Offset.zero
                                  : const Offset(0, 0.8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(radius),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    // Preserve the active mini-player drag through the crossfade.
                                    Opacity(
                                        opacity: miniOpacity,
                                        child: IgnorePointer(
                                          ignoring: tc > 0.05,
                                          child: widget.barStyle
                                              ? _BarPill(
                                                  snap: snap,
                                                  sheet: sheet,
                                                )
                                              : _MiniPlayer(
                                                  snap: snap,
                                                  sheet: sheet,
                                                ),
                                        ),
                                      ),
                                    if (hasTrack && tc > 0.001)
                                      Opacity(
                                        opacity: fullOpacity,
                                        child: IgnorePointer(
                                          ignoring: tc < 0.6,
                                          child: OverflowBox(
                                            alignment: Alignment.topCenter,
                                            minWidth: size.width,
                                            maxWidth: size.width,
                                            minHeight: size.height,
                                            maxHeight: size.height,
                                            child: Theme(
                                              data: buildTheme(Brightness.dark),
                                              child: FullPlayer(sheet: sheet),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.snap, required this.sheet});
  final Snapshot snap;
  final PlayerSheetController sheet;

  @override
  Widget build(BuildContext context) {
    final track = snap.current;
    final backend = AppController.I.backend;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: track == null ? null : sheet.expand,
      onVerticalDragUpdate: track == null
          ? null
          : (d) => sheet.dragBy(d.delta.dy),
      onVerticalDragCancel: track == null ? null : () => sheet.release(0),
      onVerticalDragEnd: track == null
          ? null
          : (d) => sheet.release(d.primaryVelocity ?? 0),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Glass(
            blur: 30,
            border: true,
            radius: BorderRadius.circular(40),
            child: const SizedBox.expand(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 6, 0),
            child: Row(
              children: [
                track == null
                    ? Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: context.separator,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.music_note_rounded,
                          color: context.secondaryText,
                          size: 22,
                        ),
                      )
                    : Artwork(track, size: 40, radius: 8, px: 120),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track?.title ?? 'Not Playing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (track != null && track.artist.isNotEmpty)
                        Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                if (track != null) ...[
                  _MiniAction(track: track, snap: snap),
                  IconButton(
                    onPressed: () => showMiniQueue(context),
                    icon: const Icon(Icons.queue_music_rounded, size: 26),
                    tooltip: 'Queue',
                  ),
                ],
                IconButton(
                  onPressed: track == null ? null : backend.toggle,
                  icon: snap.isBuffering && !snap.isPlaying && track != null
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          snap.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 30,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The mini player's extra buttons, chosen in Appearance.
class _MiniAction extends StatelessWidget {
  const _MiniAction({required this.track, required this.snap});
  final Track track;
  final Snapshot snap;

  @override
  Widget build(BuildContext context) {
    final backend = AppController.I.backend;
    return ListenableBuilder(
      listenable: AppController.I.settings,
      builder: (context, _) {
        final buttons = AppController.I.settings.miniButtons;
        if (buttons.isEmpty) return const SizedBox.shrink();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final btn in buttons) _buildButton(context, backend, btn),
          ],
        );
      },
    );
  }

  Widget _buildButton(BuildContext context, Backend backend, String btn) {
    switch (btn) {
      case 'next':
        return IconButton(
          onPressed: snap.hasNext ? backend.next : null,
          icon: const Icon(Icons.skip_next_rounded, size: 28),
        );
      case 'previous':
        return IconButton(
          onPressed: backend.previous,
          icon: const Icon(Icons.skip_previous_rounded, size: 28),
        );
      case 'playlist':
        return IconButton(
          onPressed: () => addToPlaylistDialog(context, track),
          icon: const Icon(Icons.playlist_add_rounded, size: 26),
        );
      case 'queue':
        return IconButton(
          onPressed: () => showMiniQueue(context),
          icon: const Icon(Icons.queue_music_rounded, size: 26),
        );
      case 'output':
        return IconButton(
          onPressed: () => showOutputDialog(context),
          icon: const Icon(Icons.airplay_rounded, size: 24),
        );
      default:
        return LikeButton(track: track, size: 24, color: context.accent);
    }
  }
}

/// Opens the compact tinted-glass queue (the next five songs) above the mini player.
Future<void> showMiniQueue(BuildContext context) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close queue',
  barrierColor: Colors.black26,
  transitionDuration: const Duration(milliseconds: 220),
  transitionBuilder: (ctx, anim, _, child) => FadeTransition(
    opacity: anim,
    child: SlideTransition(
      position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
          .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ),
  pageBuilder: (ctx, _, __) => SafeArea(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Material(
            color: Colors.transparent,
            child: _MiniQueuePanel(onDismiss: () => Navigator.of(ctx).pop()),
          ),
        ),
      ),
    ),
  ),
);

/// Mini queue panel: tinted glass, shows 5 upcoming songs, swipe to dismiss.
class _MiniQueuePanel extends StatelessWidget {
  const _MiniQueuePanel({required this.onDismiss});
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final backend = AppController.I.backend;
    return ValueListenableBuilder<Snapshot>(
      valueListenable: backend.snapshot,
      builder: (context, snap, _) => _body(context, backend, snap),
    );
  }

  Widget _body(BuildContext context, Backend backend, Snapshot snap) => GestureDetector(
    onTap: onDismiss,
    behavior: HitTestBehavior.opaque,
    child: GestureDetector(
      onTap: () {}, // consume taps on panel
      child: Glass(
        blur: 30,
        tint: const Color(0xFF101014),
        border: true,
        radius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 300),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    const Text(
                      'Up Next',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 22),
                      onPressed: onDismiss,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: (snap.queue.length - snap.currentIndex - 1).clamp(0, 5),
                  itemBuilder: (context, i) {
                    final idx = snap.currentIndex + 1 + i;
                    final t = snap.queue[idx];
                    final isCurrent = idx == snap.currentIndex;
                    return Dismissible(
                      key: ValueKey('${t.mediaId}#$idx'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: const Color(0xFFFA243C),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                      ),
                      onDismissed: (_) => backend.remove(idx),
                      child: InkWell(
                        onTap: () => backend.skipTo(idx),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            children: [
                              Artwork(t, size: 44, radius: 6, px: 120),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                                        color: isCurrent ? context.accent : Colors.white,
                                      ),
                                    ),
                                    Text(
                                      t.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: Color(0x99FFFFFF)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (snap.queue.length - snap.currentIndex - 1 > 5)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Text(
                    '+ ${snap.queue.length - snap.currentIndex - 6} more',
                    style: TextStyle(fontSize: 13, color: context.secondaryText),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// BitChord-style now-playing pill for the desktop top bar.
class _BarPill extends StatelessWidget {
  const _BarPill({required this.snap, required this.sheet});
  final Snapshot snap;
  final PlayerSheetController sheet;

  @override
  Widget build(BuildContext context) {
    final track = snap.current;
    final clock = AppController.I.clock;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: track == null ? null : sheet.expand,
      child: Glass(
        radius: BorderRadius.circular(6),
        border: true,
        child: Stack(
          children: [
            Row(
              children: [
                track == null
                    ? const SizedBox(width: 54, height: 54)
                    : Artwork(track, size: 54, radius: 0, px: 160),
                Expanded(
                  child: track == null
                      ? Center(
                          child: Icon(
                            Icons.music_note_rounded,
                            color: context.tertiaryText,
                            size: 26,
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.secondaryText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(width: 54),
              ],
            ),
            if (track != null)
              Positioned(
                left: 54,
                right: 0,
                bottom: 0,
                height: 2.5,
                child: AnimatedBuilder(
                  animation: clock,
                  builder: (_, __) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: clock.fraction.clamp(0.0, 1.0),
                      child: Container(color: context.secondaryText),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
