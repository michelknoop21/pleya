import 'package:flutter/widgets.dart';

/// Cuts the text block of the tablet and desktop detail header off at the
/// height the header has for it, not at the block's own top: the shadow of the
/// title runs out above it.
class DetailHeaderContentClip extends CustomClipper<Rect> {
  final double availableHeight;

  const DetailHeaderContentClip(this.availableHeight);

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, size.height - availableHeight, size.width, size.height);

  @override
  bool shouldReclip(DetailHeaderContentClip old) => old.availableHeight != availableHeight;
}
