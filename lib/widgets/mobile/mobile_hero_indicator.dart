/// The mobile hero carousel's position indicator. iOS Unified 2026 fase 1,
/// `docs/ios-unified-2026-fase1-plan.md` stap 6.
///
/// DEC-110 closed the open Home detail B of DEC-090 §10: the transient segment
/// indicator of hoofdstuk 9.6, the same equal segments as the tvOS billboard,
/// and no permanent dots.
library;

import 'package:flutter/material.dart';

import '../../theme/mono_tokens.dart';
import '../tv/tv_hero_billboard_controls.dart';

enum HeroIndicatorStyle {
  /// A fixed row of dots, one per slide, the selected one wider — the
  /// Home-comp's own treatment.
  persistentDots,

  /// Only there while the viewer changes slides by hand, and gone two seconds
  /// later: hoofdstuk 9.6 of the tvOS northstar report.
  transientSegment,
}

/// Frozen by DEC-110.
const HeroIndicatorStyle mobileHeroIndicatorStyleDefault = HeroIndicatorStyle.transientSegment;

class MobileHeroIndicator extends StatelessWidget {
  final int count;
  final int selectedIndex;
  final HeroIndicatorStyle style;

  /// Only meaningful for [HeroIndicatorStyle.transientSegment]: true while the
  /// viewer changes slides by hand and for the hold after it. An automatic
  /// advance does not count.
  final bool isAdvancing;

  const MobileHeroIndicator({
    super.key,
    required this.count,
    required this.selectedIndex,
    this.style = mobileHeroIndicatorStyleDefault,
    this.isAdvancing = false,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    final visible = style == HeroIndicatorStyle.persistentDots || isAdvancing;

    // At rest it is invisible, and a swipe may start right on top of it.
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: reduceMotion(context, tokens(context).fast),
        child: switch (style) {
          HeroIndicatorStyle.transientSegment => TvHeroSegmentIndicator(count: count, active: selectedIndex, scale: 1),
          HeroIndicatorStyle.persistentDots => _Dots(count: count, selectedIndex: selectedIndex),
        },
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int selectedIndex;

  const _Dots({required this.count, required this.selectedIndex});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          AnimatedContainer(
            duration: reduceMotion(context, tokens(context).fast),
            width: i == selectedIndex ? 16 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i == selectedIndex ? 0.95 : 0.5),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ],
    );
  }
}
