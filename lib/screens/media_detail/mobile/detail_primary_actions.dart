import 'package:flutter/material.dart';

import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../i18n/strings.g.dart';
import 'detail_dark_style.dart';

/// Fill of the solid play button: white in every theme (Plex look).
const Color kDetailPlayFill = Colors.white;

/// Label and icon colour on the play button.
const Color kDetailPlayInk = Colors.black;

/// One round icon under the play button (D-01 `.acts`).
class DetailActionItem {
  const DetailActionItem({
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.semanticLabel,
  });

  final Key key;
  final IconData icon;
  final String label;

  /// Bekeken or on the kijklijst. Read out as selected; the glyph shows it.
  final bool active;
  final VoidCallback onTap;

  /// What VoiceOver reads when the short [label] does not say what a tap does.
  final String? semanticLabel;
}

/// The play button, "play from start" beside it while there is progress, and
/// the icon row below (mockups D-01 and D-03, DEC-140; five short labels and
/// the time left on the button since I2), in the Plex look: a solid white
/// full-width button and loose dark translucent circles with their label
/// underneath, no plate behind them. The page around it is always dark, so
/// none of this follows the light theme.
class DetailPrimaryActions extends StatelessWidget {
  const DetailPrimaryActions({
    super.key,
    required this.playLabel,
    this.playDetail,
    this.onPlay,
    this.unavailableMessage,
    this.onPlayFromStart,
    required this.actions,
  });

  final String playLabel;

  /// The tail after the label, like "· nog 8 min".
  final String? playDetail;
  final VoidCallback? onPlay;
  final String? unavailableMessage;

  /// Null hides the restart button.
  final VoidCallback? onPlayFromStart;
  final List<DetailActionItem> actions;

  @override
  Widget build(BuildContext context) {
    final detail = playDetail;
    // At least 52 high: at a large text size the label takes a second line
    // instead of losing the time left.
    final Widget play = ConstrainedBox(
      key: const Key('media-detail.play'),
      constraints: const BoxConstraints(minHeight: 52),
      child: FilledButton.icon(
        onPressed: onPlay,
        style: FilledButton.styleFrom(
          backgroundColor: kDetailPlayFill,
          foregroundColor: kDetailPlayInk,
          disabledBackgroundColor: Colors.white12,
          disabledForegroundColor: Colors.white38,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
        icon: const Icon(Icons.play_arrow_rounded, size: 26),
        label: _PlayLabel(label: playLabel, detail: detail),
      ),
    );

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Row(
          children: [
            // Same id the TV/desktop play action registers (`action_buttons.dart`).
            Expanded(
              child: AutomationNode(
                id: AutomationIds.mediaDetailPlay,
                role: 'button',
                state: () => {'enabled': onPlay != null},
                child: play,
              ),
            ),
            if (onPlayFromStart != null) ...[
              const SizedBox(width: 12),
              AutomationNode(
                id: AutomationIds.mediaDetailPlayFromStart,
                role: 'button',
                child: Tooltip(
                  message: t.mediaMenu.playFromBeginning,
                  child: _RestartCircle(onTap: onPlayFromStart!),
                ),
              ),
            ],
          ],
        ),
        if (unavailableMessage != null) ...[
          const SizedBox(height: 8),
          Text(unavailableMessage!, style: Theme.of(context).textTheme.bodySmall),
        ],
        if (actions.isNotEmpty) ...[const SizedBox(height: 22), _ActionGrid(actions: actions)],
      ],
    );
  }
}

/// "Hervatten · nog 1 u 41 min" on one line, a step smaller where a narrow
/// phone or an episode needs it. When that is not enough the rest goes on a
/// second line, and the episode and the time left each on their own when they
/// do not fit there together. A line that is still too wide shrinks: nothing is
/// cut off, and no time is broken halfway.
class _PlayLabel extends StatelessWidget {
  const _PlayLabel({required this.label, this.detail});

  final String label;
  final String? detail;

  static const List<double> _sizes = [17, 16, 15, 14];

  /// Per line, beside a label of more than one.
  static const double _cornerRoom = 10;

  static TextStyle _style(double size) => TextStyle(fontSize: size, fontWeight: .w700);

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    if (detail == null) return Text(label, textAlign: .center, style: _style(_sizes.first));
    final line = '$label $detail';
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        bool fits(String text, double size, {double room = 0}) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: base.merge(_style(size))),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final fits = painter.width <= constraints.maxWidth - room;
          painter.dispose();
          return fits;
        }

        for (final size in _sizes) {
          if (fits(line, size)) return Text(line, maxLines: 1, style: _style(size));
        }
        final rest = detail.replaceFirst(RegExp('^· '), '');
        final lines = [label, if (fits(rest, _sizes.first, room: 2 * _cornerRoom)) rest else ...rest.split(' · ')];
        // The capsule is rounder the higher it gets: the outer lines stay clear
        // of its corner. The icon does that on the other side.
        return Padding(
          padding: EdgeInsetsDirectional.only(end: _cornerRoom * lines.length),
          child: Column(
            mainAxisSize: .min,
            children: [
              for (final text in lines)
                FittedBox(
                  fit: .scaleDown,
                  child: Text(text, maxLines: 1, softWrap: false, style: _style(_sizes.first)),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The actions side by side in equal cells. A label is one word on one line;
/// when the text size makes a word wider than its cell, the row breaks into
/// fewer columns rather than cutting the word.
class _ActionGrid extends StatelessWidget {
  const _ActionGrid({required this.actions});

  final List<DetailActionItem> actions;

  @override
  Widget build(BuildContext context) {
    // "Télécharger" on the narrowest iPhone takes the smaller step, for every
    // label alike.
    final widest = [for (final size in _ActionButton.labelSizes) _widestLabel(context, size)];
    return LayoutBuilder(
      builder: (context, constraints) {
        int columnsAt(int step) =>
            (constraints.maxWidth / (widest[step] + 2 * _ActionButton.inset)).floor().clamp(1, actions.length);
        final step = columnsAt(0) < actions.length && columnsAt(1) == actions.length ? 1 : 0;
        final columns = columnsAt(step);
        final labelSize = _ActionButton.labelSizes[step];
        return Column(
          mainAxisSize: .min,
          children: [
            for (var start = 0; start < actions.length; start += columns) ...[
              if (start > 0) const SizedBox(height: 12),
              Row(
                crossAxisAlignment: .start,
                children: [
                  for (var i = start; i < start + columns; i++)
                    Expanded(
                      child: i < actions.length
                          ? _ActionButton(action: actions[i], labelSize: labelSize)
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  double _widestLabel(BuildContext context, double fontSize) {
    final style = DefaultTextStyle.of(context).style.merge(TextStyle(fontSize: fontSize, letterSpacing: 0));
    var widest = 0.0;
    for (final action in actions) {
      final painter = TextPainter(
        text: TextSpan(text: action.label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest.ceilToDouble();
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action, required this.labelSize});

  final DetailActionItem action;
  final double labelSize;

  static const double inset = 2;
  static const List<double> labelSizes = [11.5, 11];

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    // `media-detail.action.watched` becomes `media-detail.action[watched]`.
    final key = action.key;
    return AutomationNode(
      id: AutomationIds.mediaDetailAction,
      instance: key is ValueKey<String> ? key.value.split('.').last : null,
      role: 'button',
      state: () => {'selected': action.active},
      child: Semantics(
        button: true,
        selected: action.active,
        label: action.semanticLabel ?? action.label,
        excludeSemantics: true,
        child: InkWell(
          key: action.key,
          onTap: action.onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 4),
            child: Column(
              children: [
                // The state shows in the glyph (a filled bookmark or check),
                // not in the circle, the way Plex does it.
                DecoratedBox(
                  decoration: const ShapeDecoration(
                    color: kDetailPillColor,
                    shape: CircleBorder(side: BorderSide(color: kDetailPillEdge)),
                  ),
                  child: SizedBox.square(dimension: 46, child: Icon(action.icon, size: 22, color: onSurface)),
                ),
                const SizedBox(height: 7),
                Text(
                  action.label,
                  textAlign: .center,
                  style: TextStyle(
                    fontSize: labelSize,
                    letterSpacing: 0,
                    height: 1.2,
                    color: onSurface.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The round "play from start" button beside the play button: dark and
/// translucent like the action circles.
class _RestartCircle extends StatelessWidget {
  const _RestartCircle({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      key: const Key('media-detail.play-from-start'),
      color: kDetailPillColor,
      shape: const CircleBorder(side: BorderSide(color: kDetailPillEdge)),
      clipBehavior: .antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(dimension: 52, child: Icon(Icons.replay_rounded, size: 23, color: onSurface)),
      ),
    );
  }
}
