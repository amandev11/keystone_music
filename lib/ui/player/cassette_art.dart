import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app.dart';
import '../../core/models.dart';
import '../theme/theme.dart';
import '../widgets/artwork.dart';

/// A retro cassette: tinted translucent shell, a striped paper label carrying the cover and the song name,
/// a tape window whose two spools trade tape as the song plays, and a metal head plate with its screws.
class CassetteArt extends StatefulWidget {
  const CassetteArt({super.key, required this.track, required this.playing});
  final Track? track;
  final bool playing;

  @override
  State<CassetteArt> createState() => _CassetteArtState();
}

class _CassetteArtState extends State<CassetteArt>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _a = ValueNotifier<double>(0);
  Duration _last = Duration.zero;

  List<Color>? _cols;
  String? _colKey;

  @override
  void initState() {
    super.initState();
    _ticker.start();
    _loadColors();
  }

  @override
  void didUpdateWidget(CassetteArt old) {
    super.didUpdateWidget(old);
    _loadColors();
  }

  /// The shell and stripes follow the cover of the song that is playing.
  Future<void> _loadColors() async {
    final t = widget.track;
    if (t == null || _colKey == t.mediaId) return;
    _colKey = t.mediaId;
    final cols = await ArtworkColors.of(t);
    if (!mounted || _colKey != t.mediaId) return;
    setState(() => _cols = cols);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _a.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = t;
    if (widget.playing) _a.value = (_a.value + dt * 3.2) % (math.pi * 2);
  }

  @override
  Widget build(BuildContext context) {
    final cols = _cols;
    final hue = cols == null ? context.hue : cols[0];
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.biggest.width;
          final h = w * 0.64;
          final shell = HSLColor.fromColor(hue)
              .withLightness(0.28)
              .withSaturation(0.55)
              .toColor();
          final shell2 = HSLColor.fromColor(hue)
              .withLightness(0.14)
              .withSaturation(0.5)
              .toColor();
          return Center(
            child: Container(
              width: w,
              height: h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(w * 0.045),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [shell, shell2],
                ),
                border: Border.all(color: const Color(0x44FFFFFF)),
                boxShadow: [
                  BoxShadow(
                    color: hue.withValues(alpha: 0.35),
                    blurRadius: 40,
                    spreadRadius: -6,
                    offset: const Offset(0, 18),
                  ),
                  const BoxShadow(
                    color: Color(0x88000000),
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(w * 0.045),
                child: Stack(
                  children: [
                    // Glossy highlight across the top of the shell.
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: h * 0.4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.2),
                              Colors.white.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Paper label.
                    Positioned(
                      left: w * 0.06,
                      right: w * 0.06,
                      top: h * 0.07,
                      height: h * 0.54,
                      child: _Label(track: widget.track, w: w, h: h, hue: hue),
                    ),
                    // Tape window.
                    Positioned(
                      left: w * 0.2,
                      right: w * 0.2,
                      top: h * 0.4,
                      height: h * 0.26,
                      child: ListenableBuilder(
                        listenable: Listenable.merge([
                          _a,
                          AppController.I.clock,
                        ]),
                        builder: (_, __) => CustomPaint(
                          painter: _Window(
                            _a.value,
                            AppController.I.clock.fraction.clamp(0.0, 1.0),
                          ),
                        ),
                      ),
                    ),
                    // Metal head plate with its three openings.
                    Positioned(
                      left: w * 0.22,
                      right: w * 0.22,
                      bottom: 0,
                      height: h * 0.22,
                      child: CustomPaint(painter: _HeadPlate()),
                    ),
                    for (final o in const [
                      Offset(0.035, 0.07),
                      Offset(0.965, 0.07),
                      Offset(0.035, 0.93),
                      Offset(0.965, 0.93),
                    ])
                      Positioned(
                        left: w * o.dx - 4.5,
                        top: h * o.dy - 4.5,
                        child: const _Screw(),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Screw extends StatelessWidget {
  const _Screw();

  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    height: 9,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [Color(0xFFD8D8DE), Color(0xFF6A6A72)]),
    ),
    child: Center(
      child: Container(width: 5, height: 1, color: const Color(0xAA222226)),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label({
    required this.track,
    required this.w,
    required this.h,
    required this.hue,
  });
  final Track? track;
  final double w, h;
  final Color hue;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(w * 0.02),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFFF1EADB)),
        // Cover on the left half, cut by a diagonal like a printed sleeve.
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: w * 0.36,
          child: ClipPath(
            clipper: _Slant(),
            child: Artwork(track, radius: 0, px: 500, shadow: false),
          ),
        ),
        // Colour stripes.
        Positioned(
          left: w * 0.36,
          right: 0,
          top: 0,
          height: h * 0.08,
          child: ColoredBox(color: hue),
        ),
        Positioned(
          left: w * 0.36,
          right: 0,
          top: h * 0.095,
          height: h * 0.025,
          child: const ColoredBox(color: Color(0xFFE5483B)),
        ),
        Positioned(
          left: w * 0.38,
          right: w * 0.03,
          top: h * 0.17,
          bottom: h * 0.2,
          child: OverflowBox(
            minHeight: 0,
            maxHeight: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track?.title ?? 'Keystone',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: w * 0.05,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1F1B16),
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  track?.artist ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: w * 0.036,
                    color: const Color(0xFF5A5247),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: w * 0.38,
          right: w * 0.03,
          bottom: h * 0.03,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SIDE A',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: w * 0.03,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF1F1B16),
                ),
              ),
              Text(
                'KEYSTONE C-90',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: w * 0.026,
                  color: const Color(0xFF5A5247),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Slant extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width * 0.82, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_Slant o) => false;
}

/// The tape window: two hubs with tape wound on them. The left spool shrinks and the right grows with progress.
class _Window extends CustomPainter {
  _Window(this.a, this.progress);
  final double a, progress;

  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & s,
      Radius.circular(s.height * 0.5),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xFF0A0A0C));
    canvas.save();
    canvas.clipRRect(r);
    final maxR = s.height * 0.46, minR = s.height * 0.22;
    final left = minR + (maxR - minR) * (1 - progress);
    final right = minR + (maxR - minR) * progress;
    final tape = Paint()..color = const Color(0xFF3A2A22);
    for (final e in [(s.width * 0.26, left), (s.width * 0.74, right)]) {
      final c = Offset(e.$1, s.height / 2);
      canvas.drawCircle(c, e.$2, tape);
      canvas.drawCircle(
        c,
        e.$2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x33FFFFFF),
      );
      // Hub with teeth.
      canvas.drawCircle(
        c,
        s.height * 0.2,
        Paint()..color = const Color(0xFFE9E9EE),
      );
      canvas.drawCircle(
        c,
        s.height * 0.12,
        Paint()..color = const Color(0xFF0A0A0C),
      );
      for (var i = 0; i < 6; i++) {
        final t = a + i * math.pi / 3;
        canvas.drawLine(
          c + Offset(math.cos(t), math.sin(t)) * (s.height * 0.12),
          c + Offset(math.cos(t), math.sin(t)) * (s.height * 0.2),
          Paint()
            ..color = const Color(0xFF0A0A0C)
            ..strokeWidth = 2,
        );
      }
    }
    // Tape run between the spools.
    canvas.drawLine(
      Offset(s.width * 0.26, s.height * 0.5 + left),
      Offset(s.width * 0.74, s.height * 0.5 + right),
      Paint()
        ..color = const Color(0xFF3A2A22)
        ..strokeWidth = 2,
    );
    canvas.restore();
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0x66FFFFFF),
    );
    // Glass reflection.
    canvas.drawRect(
      Rect.fromLTWH(
        s.width * 0.08,
        s.height * 0.1,
        s.width * 0.84,
        s.height * 0.22,
      ),
      Paint()..color = const Color(0x12FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_Window o) => o.a != a || o.progress != progress;
}

class _HeadPlate extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(0, s.height)
      ..lineTo(s.width * 0.07, 0)
      ..lineTo(s.width * 0.93, 0)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFBDBDC4), Color(0xFF6C6C74)],
        ).createShader(Offset.zero & s),
    );
    final hole = Paint()..color = const Color(0xFF1A1A1E);
    for (final x in [0.2, 0.5, 0.8]) {
      canvas.drawCircle(
        Offset(s.width * x, s.height * 0.5),
        s.height * 0.16,
        hole,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(s.width * 0.5, s.height * 0.5),
          width: s.width * 0.14,
          height: s.height * 0.32,
        ),
        const Radius.circular(3),
      ),
      hole,
    );
  }

  @override
  bool shouldRepaint(_HeadPlate o) => false;
}
