import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../core/models.dart';
import '../ui/widgets/artwork.dart';
import 'audio_spectrum_engine.dart';

/// "Album Pulse": the cover sits in the middle and everything around it breathes with the music. The
/// cover, a halo, a ring of spectrum bars and the blurred backdrop all glow in the cover's colours on each beat.
class ArtPulse extends StatelessWidget {
  const ArtPulse({
    super.key,
    required this.track,
    required this.data,
    required this.colors,
    required this.repaint,
    required this.intensity,
  });
  final Track? track;
  final ValueListenable<AudioSpectrumData> data;
  final List<Color> Function() colors;
  final Listenable repaint;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        // Soft blurred cover as the room light.
        Opacity(
          opacity: 0.55,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
            child: Transform.scale(
              scale: 1.6,
              child: Artwork(track, radius: 0, px: 200, shadow: false),
            ),
          ),
        ),
        const ColoredBox(color: Color(0x66000000)),
        LayoutBuilder(
          builder: (context, c) {
            final side = math.min(c.maxWidth, c.maxHeight);
            final art = side * 0.5;
            return AnimatedBuilder(
              animation: Listenable.merge([data, repaint]),
              builder: (context, _) {
                final d = data.value;
                final col = colors();
                final beat = (d.beatImpulse * intensity).clamp(0.0, 1.0);
                final glow = col[0];
                final accent = col.length > 2 ? col[2] : col[1];
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Ring of bars and rings around the cover.
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RingPainter(
                          bands: d.bands,
                          beat: beat,
                          bass: d.bass,
                          art: art,
                          glow: glow,
                          accent: accent,
                        ),
                      ),
                    ),
                    // The cover: scales and glows on the beat.
                    Transform.scale(
                      scale: 1 + 0.045 * beat + 0.02 * d.bass,
                      child: Container(
                        width: art,
                        height: art,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(art * 0.06),
                          boxShadow: [
                            BoxShadow(
                              color: glow.withValues(alpha: 0.35 + 0.5 * beat),
                              blurRadius: 30 + 70 * beat,
                              spreadRadius: 2 + 14 * beat,
                            ),
                            BoxShadow(
                              color: accent.withValues(alpha: 0.2 + 0.4 * beat),
                              blurRadius: 90 + 60 * beat,
                              spreadRadius: 10 * beat,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(art * 0.06),
                          child: Artwork(
                            track,
                            radius: 0,
                            px: 900,
                            shadow: false,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.bands,
    required this.beat,
    required this.bass,
    required this.art,
    required this.glow,
    required this.accent,
  });
  final Float32List? bands;
  final double beat, bass, art;
  final Color glow, accent;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    // Expanding shock ring on each beat.
    final r0 = art * 0.72;
    canvas.drawCircle(
      c,
      r0 + art * 0.35 * (1 - beat),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 + 4 * beat
        ..color = glow.withValues(alpha: 0.5 * beat)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 + 10 * beat),
    );
    // Spectrum bars on a circle, mirrored so the ring is symmetric.
    final n = 64;
    final bars = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(3, art * 0.018);
    final glowP = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bars.strokeWidth * 2.2
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 + 8 * beat);
    for (var i = 0; i < n; i++) {
      final half = i < n / 2 ? i : n - 1 - i;
      final f = half / (n / 2 - 1);
      double v = 0.15;
      final b = bands;
      if (b != null && b.isNotEmpty) {
        final x = f * (b.length - 1);
        final k = x.floor();
        v = b[k] + (b[math.min(k + 1, b.length - 1)] - b[k]) * (x - k);
      } else {
        v = 0.15 + 0.5 * bass * (1 - f);
      }
      final len = art * (0.04 + 0.26 * v.clamp(0.0, 1.0)) * (1 + 0.25 * beat);
      final a = -math.pi / 2 + i / n * math.pi * 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final p1 = c + dir * (art * 0.62);
      final p2 = c + dir * (art * 0.62 + len);
      final colr = Color.lerp(glow, accent, f)!;
      glowP.color = colr.withValues(alpha: 0.5 + 0.4 * beat);
      bars.color = colr;
      canvas.drawLine(p1, p2, glowP);
      canvas.drawLine(p1, p2, bars);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => true;
}
