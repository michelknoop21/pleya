/// The mobile hero carousel's position indicator. iOS Unified 2026 fase 1,
/// `docs/ios-unified-2026-fase1-plan.md` stap 6.
///
/// DEC-110 closed the open Home detail B of DEC-090 §10: the transient segment
/// indicator of hoofdstuk 9.6, no permanent dots on iOS.
library;

import 'package:flutter/material.dart';

import '../../theme/mono_tokens.dart';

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

    // Decoration, as on the TV billboard: VoiceOver reads the slide itself.
    return ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: reduceMotion(context, tokens(context).fast),
        child: Row(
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
        ),
      ),
    );
  }
}
