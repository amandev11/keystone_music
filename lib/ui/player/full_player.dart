import 'dart:async';

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/gestures.dart' show PointerScrollEvent;

import '../../app.dart';
import '../../backend/backend.dart';
import '../../core/models.dart';
import '../theme/styles.dart';
import '../widgets/artwork.dart';
import '../widgets/common.dart';
import '../widgets/like_button.dart';
import 'lyrics_view.dart';
import 'player_styles.dart';
import 'queue_view.dart';
import 'side_panels.dart';
import '../widgets/audio_controls.dart';
import '../widgets/particle_grid.dart';
import 'scrubber.dart';
import 'sheet_controller.dart';
import 'visualizer.dart';
import '../../visualizer/visualizer_screen.dart';

/// Efficient pulse wrapper that only rebuilds the transform, not the child.
/// Uses [ValueListenableBuilder] on [frame.envelope] via a small notifier proxy.
class _PulseWrapper extends StatefulWidget {
  const _PulseWrapper({required this.frame, required this.child, this.scaleFactor = 0.012});
  final AudioFrame frame;
  final Widget child;
  final double scaleFactor;

  @override
  State<_PulseWrapper> createState() => _PulseWrapperState();
}

class _PulseWrapperState extends State<_PulseWrapper> {
  late final ValueNotifier<double> _envelope;

  @override
  void initState() {
    super.initState();
    _envelope = ValueNotifier(widget.frame.envelope);
    widget.frame.addListener(_onFrame);
  }

  void _onFrame() {
    _envelope.value = widget.frame.envelope;
  }

  @override
  void dispose() {
    widget.frame.removeListener(_onFrame);
    _envelope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !AppController.I.settings.artworkBeatSync
      ? widget.child
      : ValueListenableBuilder<double>(
        valueListenable: _envelope,
        builder: (_, envelope, child) => Transform.scale(
          scale: 1 + widget.scaleFactor * envelope,
          child: child,
        ),
        child: widget.child,
      );
}

enum _Pane { artwork, lyrics, queue }

class FullPlayer extends StatefulWidget {
  const FullPlayer({super.key, required this.sheet});
  final PlayerSheetController sheet;

  @override
  State<FullPlayer> createState() => _FullPlayerState();
}

class _FullPlayerState extends State<FullPlayer> {
  _Pane _pane = _Pane.artwork;
  Timer? _tempoTimer;
  double _bpm = 0;
  bool _spatialAvailable = false;

  @override
  void initState() {
    super.initState();
    final b = AppController.I.backend;
    b.setFrameActive(true);
    b.spatialAvailable().then((v) {
      if (mounted) setState(() => _spatialAvailable = v);
    });
    if (b.hasBeatEngine) {
      _tempoTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
        final t = await b.tempo();
        if (mounted) setState(() => _bpm = t?.bpm ?? 0);
      });
    }
  }

  @override
  void dispose() {
    _tempoTimer?.cancel();
    AppController.I.backend.setFrameActive(false);
    super.dispose();
  }

  void _toggle(_Pane p) =>
      setState(() => _pane = _pane == p ? _Pane.artwork : p);

  @override
  Widget build(BuildContext context) {
    final backend = AppController.I.backend;
    return ListenableBuilder(
      listenable: AppController.I.settings,
      builder: (context, _) => ValueListenableBuilder<Snapshot>(
      valueListenable: backend.snapshot,
      builder: (context, snap, _) {
        final track = snap.current;
        final wide = MediaQuery.of(context).orientation == Orientation.landscape;
        final ps = currentPlayerStyle();
        final bgSetting = AppController.I.settings.playerBackground;
        final blackBackground = bgSetting == 'black';
        final albumArtBackground = bgSetting == 'albumArt';
        return Stack(
          fit: StackFit.expand,
          children: [
            if (blackBackground)
              const ColoredBox(color: Colors.black)
            else if (bgSetting == 'coverColors')
              _CoverColorsBackdrop(track: track)
            else if (albumArtBackground)
              _AlbumArtBackdrop(track: track)
            else if (ps == PlayerStyle.poster)
              PosterBackdrop(track: track)
            else if (ps == PlayerStyle.grain)
              GrainBackdrop(track: track)
            else if (ps == PlayerStyle.bigVinyl)
              FlatBackdrop(track: track)
            else
              const ColoredBox(color: Color(0xFF0B0B14)),
            if (!blackBackground &&
                !albumArtBackground &&
                bgSetting != 'coverColors' &&
                ps != PlayerStyle.poster &&
                ps != PlayerStyle.editorial &&
                AppController.I.settings.particles &&
                !AppController.I.settings.lightEffects)
              const Positioned.fill(child: ParticleGrid()),
            SafeArea(
              child: wide && MediaQuery.sizeOf(context).height < 560
                  ? _phoneLandscape(context, snap, track)
                  : wide
                  ? _wide(context, snap, track)
                  : AppController.I.settings.deskPlayer
                  ? _desk(context, snap, track)
                  : _compact(context, snap, track),
            ),
          ],
        );
      },
      ),
    );
  }

  // ---- Layouts ------------------------------------------------------------------------------------

  Widget _compact(BuildContext context, Snapshot snap, Track? track) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          _grabber(),
          Expanded(
            child: switch (_pane) {
              _Pane.artwork => _dragZone(_nowPlaying(snap, track)),
              _Pane.lyrics => Column(
                children: [
                  _miniHeader(track),
                  Expanded(child: LyricsView(track: track)),
                ],
              ),
              _Pane.queue => Column(
                children: [
                  _miniHeader(track),
                  const Expanded(child: QueueView()),
                ],
              ),
            },
          ),
          if (_pane == _Pane.artwork) _info(track),
          if (_pane == _Pane.artwork) _mixChip(),
          // One-line synced lyric under the title (same as the desktop layout), hidden while the lyrics pane is open.
          if (_pane == _Pane.artwork) ...[
            const SizedBox(height: 8),
            LyricPreview(track: track),
          ],
          const SizedBox(height: 8),
          const Scrubber(),
          const SizedBox(height: 6),
          _controls(snap),
          const SizedBox(height: 10),
          _toolbar(),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  /// The desktop player's look on a phone: big cover, "Playing from", title and artist beside the like and
  /// menu buttons, one lyric line, scrubber, large transport buttons, volume, and the round tool row.
  Widget _desk(BuildContext context, Snapshot snap, Track? track) {
    final backend = AppController.I.backend;
    final src = track == null
        ? ''
        : (track.album.isNotEmpty ? track.album : track.title);
    final Widget body = switch (_pane) {
      _Pane.lyrics => Column(
        children: [
          _miniHeader(track),
          Expanded(
            child: LyricsView(
              track: track,
              fontSize: 30,
              blur: true,
              topPad: 10,
            ),
          ),
        ],
      ),
      _Pane.queue => Column(
        children: [
          _miniHeader(track),
          const Expanded(child: QueueView()),
        ],
      ),
      _Pane.artwork => Column(
        children: [
          Expanded(
            child: _dragZone(
              Center(
                child: _PulseWrapper(
                  frame: backend.frame,
                  child: _ArtGestures(
                  child: PlayerArt(
                    style: currentPlayerStyle(),
                    track: track,
                    playing: snap.isPlaying,
                  ),
                ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              src.isEmpty ? '' : 'Playing from $src',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track?.title ?? 'Not Playing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      track?.artist ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        color: Color(0x99FFFFFF),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (track != null)
                LikeButton(track: track, size: 26, color: Colors.white70),
              if (track != null)
                Theme(
                  data: ThemeData.dark(),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0x33FFFFFF),
                    ),
                    child: TrackMenu(track: track, playNext: false),
                  ),
                ),
            ],
          ),
          _mixChip(),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: AppController.I.settings,
            builder: (context, _) => AppController.I.settings.showVisualizer
                ? Column(
                    children: [
                      const SizedBox(height: 10),
                      BeatVisualizer(frame: backend.frame, height: 40),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          LyricPreview(track: track),
          const SizedBox(height: 6),
          const SizedBox(width: double.infinity, child: Scrubber()),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _bigButton(
                Icons.fast_rewind_rounded,
                54,
                snap.hasPrevious || snap.currentIndex >= 0,
                backend.previous,
              ),
              StyledPlayButton(
                playing: snap.isPlaying,
                buffering: snap.isBuffering,
                onTap: backend.toggle,
                style: currentPlayerStyle(),
                size: 76,
              ),
              _bigButton(
                Icons.fast_forward_rounded,
                54,
                snap.hasNext,
                backend.next,
              ),
            ],
          ),
          Row(
            children: [
              const Icon(
                Icons.volume_mute_rounded,
                size: 18,
                color: Color(0xB3FFFFFF),
              ),
              const Expanded(child: VolumeSlider()),
              const Icon(
                Icons.volume_up_rounded,
                size: 18,
                color: Color(0xB3FFFFFF),
              ),
            ],
          ),
        ],
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: Column(
        children: [
          _grabber(),
          Expanded(child: body),
          const SizedBox(height: 10),
          _roundToolRow(),
          const SizedBox(height: 14),
        ],
      ),
    );
  }

  /// Phones on their side: artwork fills the height on the left; title, lyrics or queue, progress,
  /// transport and the one-line tool row stack on the right, so nothing is cropped or scrolls.
  Widget _phoneLandscape(BuildContext context, Snapshot snap, Track? track) {
    final h = MediaQuery.sizeOf(context).height;
    final artSide = (h - 48).clamp(160.0, 420.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 8),
      child: Row(
        children: [
          SizedBox(
            width: artSide,
            height: double.infinity,
            child: _dragZone(_nowPlaying(snap, track)),
          ),
          const SizedBox(width: 28),
          Expanded(
            child: _pane != _Pane.artwork
                // Lyrics and the queue take the whole right side: no transport or tool buttons, only a way back.
                ? Stack(
                    children: [
                      Positioned.fill(
                        child: _pane == _Pane.lyrics
                            ? LyricsView(
                                track: track,
                                fontSize: 28,
                                blur: true,
                                topPad: 10,
                              )
                            : const Padding(
                                padding: EdgeInsets.only(right: 44),
                                child: QueuePanel(),
                              ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: 'Close',
                          onPressed: () => _toggle(_pane),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [_info(track), _mixChip()],
                  ),
                ),
                ...[
                  const Scrubber(),
                  _controls(snap),
                  const SizedBox(height: 6),
                  _toolbar(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _wide(BuildContext context, Snapshot snap, Track? track) {
    final backend = AppController.I.backend;
    final size = MediaQuery.sizeOf(context);
    final art = (size.height - 330).clamp(260.0, 610.0);
    final rightW = (size.width - art - 160).clamp(300.0, 612.0);
    final src = track == null
        ? ''
        : (track.album.isNotEmpty ? track.album : track.title);
    final showViz = AppController.I.settings.showVisualizer;
    final Widget right = switch (_pane) {
      _Pane.lyrics => Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: i == 0 ? 0.9 : 0.3),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: LyricsView(
              track: track,
              fontSize: 34,
              blur: true,
              topPad: 10,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Lyrics by LRCLIB',
            style: TextStyle(
              fontSize: 15,
              color: Color(0xB3FFFFFF),
              decoration: TextDecoration.underline,
            ),
          ),
        ],
      ),
      _Pane.queue => const QueuePanel(),
      _Pane.artwork => SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              src.isEmpty ? '' : 'Playing from $src',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track?.title ?? 'Not Playing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track?.artist ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          color: Color(0x99FFFFFF),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (track != null)
                  LikeButton(track: track, size: 28, color: Colors.white70),
                if (track != null)
                  Theme(
                    data: ThemeData.dark(),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0x33FFFFFF),
                      ),
                      child: TrackMenu(track: track, playNext: false),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            LyricPreview(track: track),
            const SizedBox(height: 10),
            const SizedBox(width: double.infinity, child: Scrubber()),
            const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _bigButton(
                Icons.fast_rewind_rounded,
                64,
                snap.hasPrevious || snap.currentIndex >= 0,
                backend.previous,
              ),
              StyledPlayButton(
                playing: snap.isPlaying,
                buffering: snap.isBuffering,
                onTap: backend.toggle,
                style: currentPlayerStyle(),
                size: 84,
              ),
              _bigButton(
                Icons.fast_forward_rounded,
                64,
                snap.hasNext,
                backend.next,
              ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              const Icon(
                Icons.volume_mute_rounded,
                size: 18,
                color: Color(0xB3FFFFFF),
              ),
              const Expanded(child: VolumeSlider()),
              const Icon(
                Icons.volume_up_rounded,
                size: 18,
                color: Color(0xB3FFFFFF),
              ),
            ],
          ),
          if (showViz) ...[
            const SizedBox(height: 18),
            BeatVisualizer(frame: backend.frame, height: 40),
          ],
        ],
      ),
    ),
    };
    return Column(
      children: [
        _grabber(),
        Expanded(
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: art,
                  height: art,
                  child: Column(
                    children: [
                      Expanded(
                        child: _PulseWrapper(
                          frame: backend.frame,
                          child: _ArtGestures(
                  child: PlayerArt(
                    style: currentPlayerStyle(),
                    track: track,
                    playing: snap.isPlaying,
                  ),
                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 76),
                SizedBox(width: rightW, height: art, child: right),
              ],
            ),
          ),
        ),
        SizedBox(
          width: art,
          child: _roundToolRow(),
        ),
        const SizedBox(height: 26),
      ],
    );
  }

  Widget _bigButton(
    IconData icon,
    double size,
    bool enabled,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: enabled ? onTap : null,
    child: SizedBox(
      width: 90,
      height: 84,
      child: Icon(
        icon,
        size: size,
        color: Colors.white.withValues(alpha: enabled ? 0.85 : 0.3),
      ),
    ),
  );

  Widget _roundTool(IconData icon, bool on, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? const Color(0x55FFFFFF) : Colors.transparent,
          ),
          child: Icon(icon, size: 24),
        ),
      );

  Widget _roundToolRow() {
    final settings = AppController.I.settings;
    return ValueListenableBuilder<bool>(
      valueListenable: AppController.I.backend.spatial,
      builder: (context, spatialOn, _) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _roundTool(
            Icons.format_quote_rounded,
            _pane == _Pane.lyrics,
            () => _toggle(_Pane.lyrics),
          ),
          _roundTool(
            Icons.auto_awesome_outlined,
            settings.showVisualizer,
            () => VisualizerScreen.open(context),
          ),
          _roundTool(
            Icons.surround_sound_outlined,
            spatialOn && _spatialAvailable,
            () {
              if (!_spatialAvailable) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Spatial audio is not available on this device or platform.',
                    ),
                  ),
                );
                return;
              }
              AppController.I.backend.toggleSpatial();
            },
          ),
          _roundTool(
            Icons.speaker_group_outlined,
            false,
            () => showOutputDialog(context),
          ),
          _roundTool(Icons.bedtime_outlined, false, () => _sleepDialog()),
          _roundTool(
            Icons.format_list_bulleted_rounded,
            _pane == _Pane.queue,
            () => _toggle(_Pane.queue),
          ),
        ],
      ),
    );
  }

  // ---- Pieces -------------------------------------------------------------------------------------

  Widget _grabber() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragUpdate: (d) => widget.sheet.dragBy(d.delta.dy),
    onVerticalDragEnd: (d) => widget.sheet.release(d.primaryVelocity ?? 0),
    onTap: widget.sheet.collapse,
    child: SizedBox(
      height: 36,
      width: double.infinity,
      child: Center(
        child: Container(
          width: 40,
          height: 5,
          decoration: BoxDecoration(
            color: const Color(0x66FFFFFF),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    ),
  );

  Widget _dragZone(Widget child) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onVerticalDragUpdate: (d) => widget.sheet.dragBy(d.delta.dy),
    onVerticalDragEnd: (d) => widget.sheet.release(d.primaryVelocity ?? 0),
    child: child,
  );

  Widget _nowPlaying(Snapshot snap, Track? track) {
    final backend = AppController.I.backend;
    final showViz = AppController.I.settings.showVisualizer;
    if (currentPlayerStyle() == PlayerStyle.poster) {
      // The artwork is the whole background; keep the beat visualizer low on the screen.
      return Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [if (showViz) BeatVisualizer(frame: backend.frame, height: 40)],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 460),
            child: AnimatedScale(
              scale: snap.isPlaying ? 1.0 : 0.86,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutBack,
              child: _PulseWrapper(
                frame: backend.frame,
                scaleFactor: 0.018,
                child: _ArtGestures(
                  child: PlayerArt(
                    style: currentPlayerStyle(),
                    track: track,
                    playing: snap.isPlaying,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showViz) ...[
          const SizedBox(height: 18),
          BeatVisualizer(frame: backend.frame, height: 40),
        ],
      ],
    );
  }

  Widget _miniHeader(Track? track) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Artwork(track, size: 52, radius: 8, px: 200),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track?.title ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              Text(
                track?.artist ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, color: Color(0x99FFFFFF)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _info(Track? track) {
    final backend = AppController.I.backend;
    final badge = track == null ? '' : sourceLabel(track);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track?.title ?? 'Not Playing',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: currentPlayerStyle() == PlayerStyle.editorial
                    ? Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.05,
                      )
                    : const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      track?.artist ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 19,
                        color: Color(0xB3FFFFFF),
                      ),
                    ),
                  ),
                  if (badge.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      badge,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0x80FFFFFF),
                      ),
                    ),
                  ],
                ],
              ),
              if (backend.hasBeatEngine && _bpm > 0) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '${_bpm.round()} BPM',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xB3FFFFFF),
                      ),
                    ),
                    const SizedBox(width: 10),
                    BeatDots(frame: backend.frame),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (track != null)
          LikeButton(track: track, size: 26, color: Colors.white70),
        if (track != null)
          Theme(
            data: ThemeData.dark(),
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x33FFFFFF),
              ),
              child: TrackMenu(track: track, playNext: false),
            ),
          ),
      ],
    );
  }

  Widget _controls(Snapshot snap) {
    final backend = AppController.I.backend;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _iconButton(
          Icons.skip_previous_rounded,
          48,
          snap.hasPrevious || snap.currentIndex >= 0,
          backend.previous,
        ),
        StyledPlayButton(
          playing: snap.isPlaying,
          buffering: snap.isBuffering,
          onTap: backend.toggle,
          style: currentPlayerStyle(),
        ),
        _iconButton(Icons.skip_next_rounded, 48, snap.hasNext, backend.next),
      ],
    );
  }

  Widget _iconButton(
    IconData icon,
    double size,
    bool enabled,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: enabled ? onTap : null,
    child: SizedBox(
      width: 64,
      height: 64,
      child: Icon(
        icon,
        size: size,
        color: Colors.white.withValues(alpha: enabled ? 1 : 0.35),
      ),
    ),
  );

  Widget _toolbar() {
    final backend = AppController.I.backend;
    final settings = AppController.I.settings;
    return ValueListenableBuilder<bool>(
      valueListenable: backend.spatial,
      builder: (context, spatialOn, _) {
        final buttons = <Widget>[
          _toolButton(
            Icons.lyrics_outlined,
            'Lyrics',
            _pane == _Pane.lyrics,
            () => _toggle(_Pane.lyrics),
          ),
          _toolButton(
            Icons.auto_awesome_outlined,
            'Visualizer',
            settings.showVisualizer,
            () => VisualizerScreen.open(context),
          ),
          _toolButton(
            Icons.surround_sound_outlined,
            'Spatial',
            spatialOn && _spatialAvailable,
            () {
              if (!_spatialAvailable) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Spatial audio is not available on this device or platform.',
                    ),
                  ),
                );
                return;
              }
              backend.toggleSpatial();
            },
          ),
          _toolButton(
            Icons.speaker_group_outlined,
            'Audio output',
            false,
            () => showOutputDialog(context),
          ),
          _toolButton(
            Icons.bedtime_outlined,
            'Sleep timer',
            AppController.I.sleepAt.value != 0,
            _sleepDialog,
          ),
          _toolButton(
            Icons.queue_music_rounded,
            'Up Next',
            _pane == _Pane.queue,
            () => _toggle(_Pane.queue),
          ),
        ];
        // Always one line, never more than six: each slot shares the width equally.
        return Row(
          children: [
            for (final b in buttons.take(6)) Expanded(child: Center(child: b)),
          ],
        );
      },
    );
  }

  Future<void> _sleepDialog() async {
    final app = AppController.I;
    final choice = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Sleep timer'),
        children: [
          for (final m in const [15, 30, 45, 60, 90])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m),
              child: Text('$m minutes'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('End of this song'),
          ),
          if (app.sleepAt.value != 0)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, 0),
              child: const Text('Turn off'),
            ),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 0) {
      app.setSleep();
    } else if (choice == -1) {
      app.setSleep(endOfSong: true);
    } else {
      app.setSleep(after: Duration(minutes: choice));
    }
    if (mounted) setState(() {});
  }

  /// Live DJ status while a blend runs.
  Widget _mixChip() => ValueListenableBuilder<String?>(
    valueListenable: AppController.I.backend.mixInfo,
    builder: (context, v, _) => AnimatedSize(
      duration: const Duration(milliseconds: 200),
      child: v == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: playerHue(context).withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.graphic_eq_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          v,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    ),
  );

  Widget _toolButton(
    IconData icon,
    String label,
    bool on,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 64),
      width: 56,
      height: 44,
      decoration: BoxDecoration(
        color: on ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Tooltip(
        message: label,
        child: Icon(
          icon,
          size: 24,
          color: on ? Colors.black : const Color(0xB3FFFFFF),
        ),
      ),
    ),
  );
}

/// Full-screen album artwork backdrop with a dark gradient overlay for text readability.
class _AlbumArtBackdrop extends StatelessWidget {
  const _AlbumArtBackdrop({required this.track});
  final Track? track;

  @override
  Widget build(BuildContext context) {
    final art = track?.artworkUri;
    if (art == null || art.isEmpty) {
      return const ColoredBox(color: Colors.black);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.network(
          art,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.low,
          errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: 0.3),
                Colors.black.withValues(alpha: 0.7),
                Colors.black,
              ],
              stops: const [0.0, 0.4, 0.7, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}


/// Gradient built from the cover's own colours; it eases from song to song.
class _CoverColorsBackdrop extends StatelessWidget {
  const _CoverColorsBackdrop({required this.track});
  final Track? track;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Color>>(
    key: ValueKey(track?.artKey),
    future: ArtworkColors.of(track),
    initialData: ArtworkColors.peek(track) ?? ArtworkColors.fallback,
    builder: (context, snap) {
      final c = snap.data ?? ArtworkColors.fallback;
      Color at(int i) => c[i.clamp(0, c.length - 1)];
      Color deep(Color x) => Color.lerp(x, Colors.black, 0.45)!;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 700),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [deep(at(0)), deep(at(1)), Colors.black],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
      );
    },
  );
}


/// Gestures on the album art that work with a finger, a mouse or a trackpad:
/// swipe left/right = next/previous, double-tap the left/right third = seek 10 s back/forward,
/// double-tap the middle = play/pause, scroll wheel = volume.
class _ArtGestures extends StatefulWidget {
  const _ArtGestures({required this.child});
  final Widget child;

  @override
  State<_ArtGestures> createState() => _ArtGesturesState();
}

class _ArtGesturesState extends State<_ArtGestures> {
  double _tapX = 0.5;

  void _seekBy(int deltaMs) {
    final c = AppController.I.clock;
    final target = (c.positionMs + deltaMs).clamp(0, c.durationMs > 0 ? c.durationMs : 1 << 30);
    AppController.I.backend.seek(target.toInt());
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Listener(
      onPointerSignal: (e) {
        if (e is! PointerScrollEvent) return;
        final v = AppController.I.backend.volume;
        v.value = (v.value - e.scrollDelta.dy / 2000).clamp(0.0, 1.0);
        AppController.I.backend.setVolume(v.value);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -300) {
            AppController.I.backend.next();
          } else if (v > 300) {
            AppController.I.backend.previous();
          }
        },
        onDoubleTapDown: (d) => _tapX = box.maxWidth > 0 ? d.localPosition.dx / box.maxWidth : 0.5,
        onDoubleTap: () {
          if (_tapX < 0.33) {
            _seekBy(-10000);
          } else if (_tapX > 0.67) {
            _seekBy(10000);
          } else {
            AppController.I.backend.toggle();
          }
        },
        child: widget.child,
      ),
    ),
  );
}
