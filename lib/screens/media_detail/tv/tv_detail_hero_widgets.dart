import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../focus/focus_theme.dart';
import '../../../media/external_rating.dart';
import '../../../theme/mono_tokens.dart';
import '../../../utils/tv_hig.dart';
import '../../../widgets/app_icon.dart';
import 'tv_detail_layout.dart';

/// The white play pill. White at rest too: it is the page's primary action, so
/// the focus adds a ring and a lift rather than a colour.
class TvDetailPlayPill extends StatelessWidget {
  const TvDetailPlayPill({
    super.key,
    required this.label,
    required this.icon,
    required this.focused,
    this.progress,
    this.enabled = true,
  });

  final String label;
  final IconData icon;
  final bool focused;

  /// How far through the title this is, drawn as a ring instead of [icon].
  final double? progress;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final pt = TvHig.of(context);
    final height = TvDetailLayout.actionSize * pt;
    const ink = Color(0xFF101010);
    final fraction = progress;
    return AnimatedScale(
      scale: focused ? FocusTheme.focusScale : 1,
      duration: FocusTheme.getAnimationDuration(context),
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: 24 * pt),
        foregroundDecoration: FocusTheme.focusDecoration(context, isFocused: focused, borderRadius: height / 2),
        decoration: BoxDecoration(
          color: enabled ? Colors.white : Colors.white.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fraction == null)
              AppIcon(icon, fill: 1, size: TvHig.body * pt, color: ink)
            else
              SizedBox.square(
                dimension: TvDetailLayout.progressRingSize * pt,
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 4 * pt,
                  color: ink,
                  backgroundColor: ink.withValues(alpha: 0.18),
                ),
              ),
            SizedBox(width: 16 * pt),
            // Smaller only where the row has no room left, at a very large text
            // size.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(color: ink, fontSize: TvHig.caption1 * pt, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tonal action that says what it is, beside the play pill.
class TvDetailLabelButton extends StatelessWidget {
  const TvDetailLabelButton({super.key, required this.label, required this.icon, required this.focused});

  final String label;
  final Widget icon;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tk = tokens(context);
    final pt = TvHig.of(context);
    final height = TvDetailLayout.actionSize * pt;
    final ink = focused ? scheme.onInverseSurface : tk.text;
    return AnimatedScale(
      scale: focused ? FocusTheme.focusScale : 1,
      duration: FocusTheme.getAnimationDuration(context),
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: 24 * pt),
        decoration: BoxDecoration(
          color: focused ? scheme.inverseSurface : tk.text.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTheme.merge(
              data: IconThemeData(color: ink),
              child: icon,
            ),
            SizedBox(width: 12 * pt),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(color: ink, fontSize: TvHig.caption1 * pt, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round action beside the pill. Tonal at rest and inverted under focus,
/// which is what the page's other tonal buttons do too.
class TvDetailRoundButton extends StatelessWidget {
  const TvDetailRoundButton({super.key, required this.focused, required this.child});

  final bool focused;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tk = tokens(context);
    final size = TvDetailLayout.actionSize * TvHig.of(context);
    return AnimatedScale(
      scale: focused ? FocusTheme.focusScale : 1,
      duration: FocusTheme.getAnimationDuration(context),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: focused ? scheme.inverseSurface : tk.text.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: IconTheme.merge(
          data: IconThemeData(color: focused ? scheme.onInverseSurface : tk.text),
          child: child,
        ),
      ),
    );
  }
}

/// The outside scores, icon plus value per source.
class TvDetailScoreRow extends StatelessWidget {
  const TvDetailScoreRow({super.key, required this.ratings, required this.color});

  final List<ExternalRating> ratings;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pt = TvHig.of(context);
    return Wrap(
      spacing: 20 * pt,
      runSpacing: 8 * pt,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final rating in ratings)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(rating.assetPath, height: TvHig.caption2 * pt),
              SizedBox(width: 8 * pt),
              Text(
                rating.label,
                style: TextStyle(color: color, fontSize: TvHig.caption2 * pt, fontWeight: FontWeight.w500),
              ),
            ],
          ),
      ],
    );
  }
}

/// One part of the line under the actions: what it is about, and what it says.
class TvDetailTrack {
  const TvDetailTrack({required this.icon, required this.name, required this.text});

  final IconData icon;

  /// Spoken only: the icon says it on screen.
  final String name;
  final String text;
}

/// Picture, sound, subtitles and source on one line (T2). Only a long part is
/// shortened, and only when the line is full. [trailing] never is.
class TvDetailTrackLine extends StatelessWidget {
  const TvDetailTrackLine({super.key, required this.tracks, required this.color, this.trailing});

  final List<TvDetailTrack> tracks;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final pt = TvHig.of(context);
    final style = DefaultTextStyle.of(
      context,
    ).style.copyWith(color: color, fontSize: TvHig.caption2 * pt, fontWeight: FontWeight.w500);
    int widthOf(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width.ceil() + 1;
      painter.dispose();
      return width;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, track) in tracks.indexed) ...[
          if (index > 0) SizedBox(width: TvDetailLayout.trackGap * pt),
          AppIcon(track.icon, fill: 0, size: TvDetailLayout.trackIconSize * pt, color: color),
          SizedBox(width: TvDetailLayout.trackIconGap * pt),
          _part(
            widthOf(track.text),
            keeps: TvDetailLayout.trackKeepsWidth * pt,
            child: Text(
              track.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              semanticsLabel: '${track.name}: ${track.text}',
              style: style,
            ),
          ),
        ],
        if (trailing case final trailing?) ...[SizedBox(width: TvDetailLayout.trackIconGap * 2 * pt), trailing],
      ],
    );
  }

  /// Long parts share what is left by what they need.
  static Widget _part(int width, {required double keeps, required Widget child}) =>
      width <= keeps ? child : Flexible(flex: width, child: child);
}
