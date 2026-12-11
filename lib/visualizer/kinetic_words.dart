import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../app.dart';
import '../sources/lyrics.dart';
import 'audio_spectrum_engine.dart';

/// Word-by-word kinetic typography. Lyrics only carry line times, so each line's duration is shared out
/// between its words by length; the layout then reacts to whichever word is being sung.
///
/// Layouts: stack, slide, zoom, letters, graph, branch and flow. "auto" picks one per line from the line's
/// length and position so a song keeps changing shape without ever repeating one twice in a row.
const kineticStyles = <(String, String)>[
  ('auto', 'Auto'),
  ('stack', 'Stack'),
  ('slide', 'Slide'),
  ('zoom', 'Zoom'),
  ('letters', 'Letters'),
  ('graph', 'Graph'),
  ('branch', 'Branch'),
  ('flow', 'Flow'),
  ('lines', 'Lines'),
];

class _Timed {
  _Timed(this.words, this.starts, this.end);
  final List<String> words;
  final List<int> starts;
  final int end;
}

_Timed _time(LyricLine line, int? nextMs) {
  final words = line.text
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty)
    return _Timed(const ['♪'], [line.timeMs], line.timeMs + 2000);
  // Singing rarely fills the whole gap to the next line: keep the last word inside ~92% of it.
  final span = ((nextMs ?? line.timeMs + 4000) - line.timeMs)
      .clamp(600, 9000)
      .toInt();
  final usable = span * 0.92;
  final weights = [for (final w in words) w.length + 2.0];
  final total = weights.fold<double>(0, (a, b) => a + b);
  final starts = <int>[];
  var acc = 0.0;
  for (final w in weights) {
    starts.add(line.timeMs + (acc / total * usable).round());
    acc += w;
  }
  return _Timed(words, starts, line.timeMs + span);
}

String _pickStyle(String setting, int lineIndex, int wordCount) {
  if (setting != 'auto') return setting;
  // Deterministic rotation; layouts that need room are only used when the line has the words for it.
  const rotation = [
    'stack',
    'zoom',
    'slide',
    'letters',
    'flow',
    'graph',
    'branch',
  ];
  var s = rotation[lineIndex % rotation.length];
  if ((s == 'graph' || s == 'branch') && wordCount < 4) s = 'stack';
  if (s == 'flow' && wordCount < 5) s = 'slide';
  if (s == 'letters' && wordCount > 4) s = 'zoom';
  return s;
}

class KineticWords extends StatelessWidget {
  const KineticWords({
    super.key,
    required this.lines,
    required this.active,
    required this.spectrum,
    required this.style,
    this.offset = Duration.zero,
  });

  final List<LyricLine> lines;
  final int active;
  final ValueListenable<AudioSpectrumData> spectrum;
  final String style;
  final Duration offset;

  @override
  Widget build(BuildContext context) {
    if (active < 0 || active >= lines.length) return const SizedBox.expand();
    final line = lines[active];
    final next = active + 1 < lines.length ? lines[active + 1].timeMs : null;
    final timed = _time(line, next);
    final chosen = _pickStyle(style, active, timed.words.length);
    final size = MediaQuery.sizeOf(context);
    final base = (size.shortestSide * 0.2).clamp(52.0, 150.0);
    return ListenableBuilder(
      listenable: AppController.I.clock,
      builder: (context, _) {
        final pos = AppController.I.clock.positionMs + offset.inMilliseconds;
        var cur = 0;
        for (var i = 0; i < timed.starts.length; i++) {
          if (pos >= timed.starts[i]) cur = i;
        }
        return RepaintBoundary(
          child: ValueListenableBuilder<AudioSpectrumData>(
            valueListenable: spectrum,
            builder: (context, d, _) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: KeyedSubtree(
                key: ValueKey('$active-$chosen'),
                child: switch (chosen) {
                  'slide' => _Slide(timed.words, cur, base, d),
                  'zoom' => _Zoom(timed.words, cur, base, d),
                  'letters' => _Letters(timed.words, cur, base, d),
                  'graph' => _Graph(timed.words, cur, base, d, active),
                  'branch' => _Branch(timed.words, cur, base, d, active),
                  'flow' => _Flow(timed.words, cur, base, d),
                  _ => _Stack(timed.words, cur, base, d),
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

TextStyle _big(double size, {FontWeight w = FontWeight.w900}) =>
    GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: w,
      height: 1.0,
      letterSpacing: -size * 0.03,
      color: Colors.white,
      shadows: const [Shadow(color: Color(0x88000000), blurRadius: 18)],
    );

/// Shrinks a word so it never runs wider than the screen.
double _fit(String word, double size, double maxWidth) {
  final est = word.length * size * 0.62;
  return est > maxWidth ? size * maxWidth / est : size;
}

Widget _motionBlur(double t, Widget child, {double max = 9}) {
  final s = (1 - t) * max;
  return s < 0.2
      ? child
      : ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
            sigmaX: s,
            sigmaY: s * 0.4,
            tileMode: TileMode.decal,
          ),
          child: child,
        );
}

class _Stack extends StatelessWidget {
  const _Stack(this.words, this.cur, this.base, this.d);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width - 56;
    final prev = cur > 0 ? words[cur - 1] : '';
    final next = cur + 1 < words.length ? words[cur + 1] : '';
    final size = _fit(words[cur], base, w);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: const Alignment(0.35, 0),
            child: Text(
              prev,
              style: _big(
                base * 0.3,
                w: FontWeight.w700,
              ).copyWith(color: Colors.white54),
            ),
          ),
          SizedBox(height: base * 0.12),
          TweenAnimationBuilder<double>(
            key: ValueKey('s$cur'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            builder: (context, t, child) => _motionBlur(
              t.clamp(0.0, 1.0),
              Transform.scale(
                scale: (0.7 + 0.3 * t) * (1 + 0.05 * d.bass),
                child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
              ),
            ),
            child: Text(
              words[cur],
              style: _big(size),
              textAlign: TextAlign.center,
            ),
          ),
          SizedBox(height: base * 0.12),
          Align(
            alignment: const Alignment(-0.3, 0),
            child: Text(
              next,
              style: _big(
                base * 0.28,
                w: FontWeight.w600,
              ).copyWith(fontStyle: FontStyle.italic, color: Colors.white38),
            ),
          ),
        ],
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide(this.words, this.cur, this.base, this.d);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width - 56;
    final size = _fit(words[cur], base * 0.95, w);
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Words that have been sung drift left and fade.
          for (var k = 2; k >= 1; k--)
            if (cur - k >= 0)
              Transform.translate(
                offset: Offset(-w * (0.16 * k), -base * 0.05 * k),
                child: Opacity(
                  opacity: 0.4 / k,
                  child: Text(
                    words[cur - k],
                    style: _big(base * (0.5 - 0.08 * k)),
                  ),
                ),
              ),
          TweenAnimationBuilder<double>(
            key: ValueKey('sl$cur'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Transform.translate(
              offset: Offset((1 - t) * w * 0.45, 0),
              child: _motionBlur(t, Opacity(opacity: t, child: child), max: 14),
            ),
            child: Transform.scale(
              scale: 1 + 0.04 * d.bass,
              child: Text(words[cur], style: _big(size)),
            ),
          ),
          if (cur + 1 < words.length)
            Transform.translate(
              offset: Offset(w * 0.2, base * 0.45),
              child: Opacity(
                opacity: 0.32,
                child: Text(
                  words[cur + 1],
                  style: _big(base * 0.3, w: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Zoom extends StatelessWidget {
  const _Zoom(this.words, this.cur, this.base, this.d);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width - 56;
    final size = _fit(words[cur], base * 1.15, w);
    return Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (cur > 0)
            TweenAnimationBuilder<double>(
              key: ValueKey('zo$cur'),
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeIn,
              builder: (context, t, child) => Opacity(
                opacity: 0.5 * t,
                child: Transform.scale(scale: 1 + (1 - t) * 1.6, child: child),
              ),
              child: Text(words[cur - 1], style: _big(size * 0.6)),
            ),
          TweenAnimationBuilder<double>(
            key: ValueKey('zi$cur'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutExpo,
            builder: (context, t, child) => _motionBlur(
              t,
              Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: (2.2 - 1.2 * t) * (1 + 0.06 * d.bass),
                  child: child,
                ),
              ),
              max: 12,
            ),
            child: Text(
              words[cur],
              style: _big(size),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _Letters extends StatelessWidget {
  const _Letters(this.words, this.cur, this.base, this.d);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width - 56;
    final word = words[cur];
    final size = _fit(word, base * 1.1, w);
    final prev = cur > 0 ? words[cur - 1] : '';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            prev,
            style: _big(
              base * 0.28,
              w: FontWeight.w600,
            ).copyWith(color: Colors.white38),
          ),
          SizedBox(height: base * 0.14),
          TweenAnimationBuilder<double>(
            key: ValueKey('le$cur'),
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 260 + word.length * 45),
            curve: Curves.linear,
            builder: (context, v, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < word.length; i++)
                  () {
                    // Each letter starts a little after the one before it and springs into place.
                    final local = ((v * (word.length + 4) - i) / 4).clamp(
                      0.0,
                      1.0,
                    );
                    final e = Curves.easeOutBack.transform(local);
                    return Transform.translate(
                      offset: Offset(0, (1 - e) * -size * 0.7),
                      child: Opacity(
                        opacity: local,
                        child: Text(
                          word[i],
                          style: _big(size * (1 + 0.04 * d.bass)),
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Flow extends StatelessWidget {
  const _Flow(this.words, this.cur, this.base, this.d);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;

  @override
  Widget build(BuildContext context) {
    final size = (base * 0.42).clamp(26.0, 64.0);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: size * 0.35,
            runSpacing: size * 0.25,
            children: [
              for (var i = 0; i < words.length; i++)
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  style: _big(i == cur ? size * (1.18 + 0.06 * d.bass) : size)
                      .copyWith(
                        color: i < cur
                            ? Colors.white.withValues(alpha: 0.85)
                            : i == cur
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.26),
                      ),
                  child: Text(words[i]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Graph extends StatelessWidget {
  const _Graph(this.words, this.cur, this.base, this.d, this.seed);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;
  final int seed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _GraphPainter(words, cur, base, d.bass, seed),
  );
}

/// Words become nodes of a constellation: each new word is linked to the one before it and to one
/// earlier word, and the current word gets a crosshair that breathes with the bass.
class _GraphPainter extends CustomPainter {
  _GraphPainter(this.words, this.cur, this.base, this.bass, this.seed);
  final List<String> words;
  final int cur;
  final double base;
  final double bass;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed * 7919 + words.length);
    final pts = <Offset>[];
    for (var i = 0; i < words.length; i++) {
      // A loose left-to-right sweep with random height, so lines read in order.
      final x =
          size.width *
          (0.12 + 0.76 * (words.length == 1 ? 0.5 : i / (words.length - 1)));
      final y = size.height * (0.28 + 0.44 * rnd.nextDouble());
      pts.add(Offset(x, y));
    }
    final edge = Paint()
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.55);
    for (var i = 1; i <= cur && i < pts.length; i++) {
      canvas.drawLine(pts[i - 1], pts[i], edge);
      if (i > 1) {
        final j = rnd.nextInt(i - 1);
        canvas.drawLine(
          pts[j],
          pts[i],
          edge..color = Colors.white.withValues(alpha: 0.22),
        );
        edge.color = Colors.white.withValues(alpha: 0.55);
      }
    }
    for (var i = 0; i <= cur && i < pts.length; i++) {
      final isCur = i == cur;
      final fs = isCur ? base * 0.42 : base * 0.2;
      final tp = TextPainter(
        text: TextSpan(
          text: words[i],
          style: GoogleFonts.plusJakartaSans(
            fontSize: fs,
            fontWeight: isCur ? FontWeight.w900 : FontWeight.w600,
            color: Colors.white.withValues(alpha: isCur ? 1 : 0.6),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.drawCircle(
        pts[i],
        isCur ? 3.5 : 2.2,
        Paint()..color = Colors.white,
      );
      final at = Offset(
        (pts[i].dx - tp.width / 2).clamp(8.0, size.width - tp.width - 8),
        pts[i].dy + (isCur ? 22 + 8 * bass : 10),
      );
      tp.paint(canvas, at);
      if (isCur) {
        final r = 15 + 8 * bass;
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white;
        canvas.drawCircle(pts[i], r, ring);
        canvas.drawLine(
          pts[i] - Offset(r + 6, 0),
          pts[i] + Offset(r + 6, 0),
          ring..strokeWidth = 1,
        );
        canvas.drawLine(
          pts[i] - Offset(0, r + 6),
          pts[i] + Offset(0, r + 6),
          ring,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GraphPainter old) =>
      old.cur != cur || old.bass != bass || old.words != words;
}

class _Branch extends StatelessWidget {
  const _Branch(this.words, this.cur, this.base, this.d, this.seed);
  final List<String> words;
  final int cur;
  final double base;
  final AudioSpectrumData d;
  final int seed;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _BranchPainter(words, cur, base, d.bass, seed),
  );
}

/// Big uppercase words sit on one flowing ribbon that sweeps along each row and swings down to the next.
/// Short filler words (in, the, my) hang off the nearest big word as small nodes on thin lines. Sung
/// words turn white, the current one is amber, upcoming ones stay dim.
class _BranchPainter extends CustomPainter {
  _BranchPainter(this.words, this.cur, this.base, this.bass, this.seed);
  final List<String> words;
  final int cur;
  final double base;
  final double bass;
  final int seed;

  static const _amber = Color(0xFFF5B942);

  TextPainter _text(String w, double fs, Color c) =>
      TextPainter(
        text: TextSpan(
          text: w.toUpperCase(),
          style: GoogleFonts.plusJakartaSans(
            fontSize: fs,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: c,
            shadows: const [Shadow(color: Color(0x88000000), blurRadius: 14)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  /// Smooth curve through [pts] (Catmull-Rom turned into cubic Béziers).
  Path _ribbon(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = pts[i + 2 < pts.length ? i + 2 : i + 1];
      path.cubicTo(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
        p2.dx,
        p2.dy,
      );
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (words.isEmpty) return;
    final rnd = math.Random(seed * 7919 + words.length);
    final big = <int>[
      for (var i = 0; i < words.length; i++)
        if (words[i].replaceAll(RegExp(r'[^\w]'), '').length > 3) i,
    ];
    if (big.isEmpty) big.addAll([for (var i = 0; i < words.length; i++) i]);

    // Rows of up to four big words; the ribbon runs left to right on each row.
    final rows = (big.length / 4).ceil().clamp(1, 3);
    final perRow = (big.length / rows).ceil();
    final node = <int, Offset>{};
    for (var k = 0; k < big.length; k++) {
      final r = k ~/ perRow;
      final c = k % perRow;
      final inRow = math.min(perRow, big.length - r * perRow);
      final x =
          size.width * (0.14 + 0.72 * (inRow == 1 ? 0.5 : c / (inRow - 1)));
      final y =
          size.height * (rows == 1 ? 0.45 : 0.3 + 0.38 * r / (rows - 1)) +
          (rnd.nextDouble() - 0.5) * size.height * 0.06;
      node[big[k]] = Offset(x, y);
    }
    int bigFor(int i) =>
        big.reduce((a, b) => (a - i).abs() <= (b - i).abs() ? a : b);

    // Ribbon up to the current big word, with a short lead-in tail.
    final reached = [
      for (final i in big)
        if (i <= cur) i,
    ];
    final shown = reached.isEmpty ? [big.first] : reached;
    final pts = [for (final i in shown) node[i]!];
    if (pts.length > 1) {
      final first = pts.first;
      pts.insert(0, first + Offset(-size.width * 0.04, size.height * 0.03));
      canvas.drawPath(
        _ribbon(pts),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = _amber.withValues(alpha: 0.85),
      );
    }

    for (var i = 0; i < words.length; i++) {
      final isCur = i == cur;
      final past = i < cur;
      final color = isCur
          ? _amber
          : Colors.white.withValues(alpha: past ? 1 : 0.35);
      if (node.containsKey(i)) {
        final at = node[i]!;
        final tp = _text(
          words[i],
          base * (isCur ? 0.62 : 0.52) * (1 + (isCur ? 0.04 * bass : 0)),
          color,
        );
        tp.paint(
          canvas,
          Offset(
            (at.dx - tp.width / 2).clamp(8.0, size.width - tp.width - 8),
            at.dy - tp.height - 4,
          ),
        );
        if (i <= cur)
          canvas.drawCircle(
            at,
            isCur ? 4.5 : 3.5,
            Paint()..color = isCur ? _amber : Colors.white,
          );
      } else if (i <= cur + 1) {
        // Small filler word: hangs below its big neighbour on a thin line.
        final anchor = node[bigFor(i)]!;
        final side = (i.isEven ? -1 : 1) * (28 + 22 * ((i * 37) % 3));
        final at = anchor + Offset(side.toDouble(), 46 + 14.0 * (i % 2));
        canvas.drawLine(
          anchor,
          at,
          Paint()
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.4),
        );
        canvas.drawCircle(at, 2.2, Paint()..color = Colors.white);
        final tp = _text(words[i], base * 0.26, color);
        tp.paint(canvas, at + Offset(6, -tp.height / 2 + 6));
      }
    }
  }

  @override
  bool shouldRepaint(_BranchPainter old) =>
      old.cur != cur || old.bass != bass || old.words != words;
}
