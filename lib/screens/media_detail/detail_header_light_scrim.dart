import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../widgets/tv/tv_unified_layout.dart';

/// The scrim of the tablet and desktop detail header: from where it starts, as
/// a share of the header, to the page ground at its foot.
const List<double> detailHeaderScrimStops = [0.3, 0.8, 1.0];
const List<double> detailHeaderScrimAlphas = [0, 0.9, 1];

/// The Light scrim of that header, painted behind the text it carries.
///
/// In Light the wash is white, so dark ink over a dark film needs it from the
/// title down. Same floor as the tvOS billboard
/// ([TvHomeLayout.heroScrimReadingAlphasLight]): flat behind the text until the
/// scrim Dark uses is as dense, and that one from there. It only does what the
/// text needs (VIS-0925-E). Above the text it runs out at that same slope.
class DetailHeaderLightScrimPainter extends CustomPainter {
  final Color color;
  final double headerHeight;

  /// From the foot of the text to the foot of the header.
  final double bottomInset;

  const DetailHeaderLightScrimPainter({required this.color, required this.headerHeight, required this.bottomInset});

  @override
  void paint(Canvas canvas, Size size) {
    final [start, dense, end] = detailHeaderScrimStops;
    final floor = TvHomeLayout.heroScrimReadingAlphasLight.first;
    final run = (dense - start) * floor / detailHeaderScrimAlphas[1];
    final meetsDark = start + run;
    // Everything below is a share of the header's height.
    final textTop = 1 - (size.height + bottomInset) / headerHeight;
    final flatFrom = math.min(textTop, meetsDark);
    final from = flatFrom - run;

    double stop(double share) => (share - from) / (end - from);
    final headerTop = size.height + bottomInset - headerHeight;
    final ramp = Rect.fromLTRB(0, headerTop + from * headerHeight, size.width, headerTop + headerHeight);
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        color.withValues(alpha: 0),
        color.withValues(alpha: floor),
        color.withValues(alpha: floor),
        color.withValues(alpha: detailHeaderScrimAlphas[1]),
        color.withValues(alpha: detailHeaderScrimAlphas[2]),
      ],
      stops: [0, stop(flatFrom), stop(meetsDark), stop(dense), 1],
    ).createShader(ramp);
    // One pixel past the foot, against a subpixel gap.
    canvas.drawRect(Rect.fromLTRB(0, headerTop, size.width, headerTop + headerHeight + 1), Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(DetailHeaderLightScrimPainter old) =>
      old.color != color || old.headerHeight != headerHeight || old.bottomInset != bottomInset;
}
