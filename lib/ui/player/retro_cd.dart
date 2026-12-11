import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app.dart';
import '../../core/models.dart';
import '../widgets/artwork.dart';

/// A 90s "CD Player" window: blue title bar, bevelled grey body, the cover in a sunken frame, Artist and
/// Track fields and a position slider that follows the song. Play state shows in the status strip.
class RetroCdArt extends StatelessWidget {
  const RetroCdArt({super.key, required this.track, required this.playing});
  final Track? track;
  final bool playing;

  static const _face = Color(0xFFC0C0C0);

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.getFont('VT323', color: Colors.black);
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.biggest.width;
          final u = w / 100; // layout unit
          return Center(
            child: Container(
              width: w,
              decoration: BoxDecoration(
                color: _face,
                border: const Border(
                  top: BorderSide(color: Colors.white, width: 2),
                  left: BorderSide(color: Colors.white, width: 2),
                  right: BorderSide(color: Color(0xFF404040), width: 2),
                  bottom: BorderSide(color: Color(0xFF404040), width: 2),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 0,
                    offset: Offset(6, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Title bar.
                  Container(
                    height: u * 9,
                    padding: EdgeInsets.symmetric(horizontal: u * 2),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF0A246A), Color(0xFF3A6EA5)],
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.album_rounded,
                          size: u * 6,
                          color: Colors.white,
                        ),
                        SizedBox(width: u * 2),
                        Expanded(
                          child: Text(
                            'CD Player',
                            style: mono.copyWith(
                              fontSize: u * 7,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        for (final g in const ['_', '□', '×']) ...[
                          Container(
                            width: u * 6.5,
                            height: u * 6,
                            margin: EdgeInsets.only(left: u * 1),
                            alignment: Alignment.center,
                            decoration: _bevel(),
                            child: Text(
                              g,
                              style: mono.copyWith(fontSize: u * 6),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(u * 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Cover in a sunken frame.
                        Container(
                          width: u * 38,
                          height: u * 38,
                          padding: const EdgeInsets.all(2),
                          decoration: _sunken(),
                          child: Artwork(
                            track,
                            radius: 0,
                            px: 300,
                            shadow: false,
                          ),
                        ),
                        SizedBox(width: u * 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _field('Artist:', track?.artist ?? '', mono, u),
                              SizedBox(height: u * 3),
                              _field('Track:', track?.title ?? '', mono, u),
                              SizedBox(height: u * 4),
                              ListenableBuilder(
                                listenable: AppController.I.clock,
                                builder: (_, __) => _slider(
                                  AppController.I.clock.fraction.clamp(
                                    0.0,
                                    1.0,
                                  ),
                                  u,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Status strip.
                  Container(
                    margin: EdgeInsets.fromLTRB(u * 4, 0, u * 4, u * 4),
                    padding: EdgeInsets.symmetric(
                      horizontal: u * 2,
                      vertical: u * 1,
                    ),
                    decoration: _sunken(),
                    child: Row(
                      children: [
                        Icon(
                          playing
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          size: u * 6,
                          color: Colors.black,
                        ),
                        SizedBox(width: u * 2),
                        Text(
                          playing ? 'Playing' : 'Paused',
                          style: mono.copyWith(fontSize: u * 6.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _field(String label, String value, TextStyle mono, double u) => Row(
    children: [
      Text(label, style: mono.copyWith(fontSize: u * 6)),
      SizedBox(width: u * 1.5),
      Expanded(
        child: Container(
          height: u * 8,
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.symmetric(horizontal: u * 1.5),
          decoration: _sunken(white: true),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: mono.copyWith(fontSize: u * 6.5),
          ),
        ),
      ),
    ],
  );

  Widget _slider(double f, double u) => SizedBox(
    height: u * 9,
    child: LayoutBuilder(
      builder: (context, c) {
        final x = (c.maxWidth - u * 4) * f;
        return Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(height: 3, color: const Color(0xFF404040)),
            Positioned(
              left: x,
              child: Container(
                width: u * 4,
                height: u * 8,
                decoration: _bevel(),
              ),
            ),
          ],
        );
      },
    ),
  );

  static BoxDecoration _bevel() => const BoxDecoration(
    color: _face,
    border: Border(
      top: BorderSide(color: Colors.white),
      left: BorderSide(color: Colors.white),
      right: BorderSide(color: Color(0xFF404040)),
      bottom: BorderSide(color: Color(0xFF404040)),
    ),
  );

  static BoxDecoration _sunken({bool white = false}) => BoxDecoration(
    color: white ? Colors.white : _face,
    border: const Border(
      top: BorderSide(color: Color(0xFF404040)),
      left: BorderSide(color: Color(0xFF404040)),
      right: BorderSide(color: Colors.white),
      bottom: BorderSide(color: Colors.white),
    ),
  );
}
