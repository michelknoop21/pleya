import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../theme/mono_tokens.dart';
import '../../../widgets/app_icon.dart';

/// Lines and fills of the iPhone player panel (mock I8b). An overlay of the
/// text colour rather than a fixed grey, so a card also reads as a card on the
/// Liquid Glass plate and on a light sheet.
Color phonePanelFill(BuildContext context) => tokens(context).text.withValues(alpha: 0.06);

const double kPhonePanelMargin = 16;
const double kPhonePanelInset = 14;
const double kPhonePanelTabHeight = 44;
const double kPhonePanelRowHeight = 52;

/// From this text size on, a row stacks its value under the label and drops
/// the line limits: side by side neither would keep a readable width.
bool phonePanelLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(16) > 16 * 1.3;

class PhonePanelTab {
  final String label;
  final String automationId;
  final String automationInstance;

  const PhonePanelTab({required this.label, required this.automationId, required this.automationInstance});
}

/// The segmented control on top of the panel. The pill is 38 high, the touch
/// target the full 44 of the bar.
class PhonePanelTabBar extends StatelessWidget {
  final List<PhonePanelTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const PhonePanelTabBar({super.key, required this.tabs, required this.selectedIndex, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: phonePanelFill(context), borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        height: kPhonePanelTabHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fontSize = _fontSize(context, constraints.maxWidth / tabs.length - 2 * _labelInset);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (var i = 0; i < tabs.length; i++) Expanded(child: _tab(context, i, fontSize))],
            );
          },
        ),
      ),
    );
  }

  static const double _labelInset = 11;

  static TextStyle _style(double fontSize, {required bool selected}) =>
      TextStyle(fontSize: fontSize, height: 1.2, fontWeight: selected ? FontWeight.w700 : FontWeight.w500);

  /// One size for all three words: the text size of the device, up to where the
  /// longest one (bold, as when chosen) still fits its segment on one line.
  double _fontSize(BuildContext context, double maxWidth) {
    final wanted = math.min(MediaQuery.textScalerOf(context).scale(15), 28.0);
    final base = DefaultTextStyle.of(context).style;
    var widest = 0.0;
    for (final tab in tabs) {
      final painter = TextPainter(
        text: TextSpan(text: tab.label, style: base.merge(_style(wanted, selected: true))),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest <= maxWidth ? wanted : wanted * maxWidth / widest * 0.99;
  }

  Widget _tab(BuildContext context, int index, double fontSize) {
    final tk = tokens(context);
    final tab = tabs[index];
    final selected = index == selectedIndex;
    return AutomationNode(
      id: tab.automationId,
      instance: tab.automationInstance,
      role: 'tab',
      label: tab.label,
      state: () => {'selected': selected},
      child: MergeSemantics(
        child: Semantics(
          button: true,
          selected: selected,
          inMutuallyExclusiveGroup: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelected(index),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selected ? tk.text : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Center(
                    child: Text(
                      tab.label,
                      maxLines: 1,
                      softWrap: false,
                      textScaler: TextScaler.noScaling,
                      style: _style(fontSize, selected: selected).copyWith(color: selected ? tk.bg : tk.textMuted),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades the edge of a scrolling list for as long as there is more behind it.
/// Paint only: a row in the fade still takes its tap.
class PhonePanelEdgeFade extends StatefulWidget {
  static const double extent = 28;

  final Widget child;

  const PhonePanelEdgeFade({super.key, required this.child});

  @override
  State<PhonePanelEdgeFade> createState() => PhonePanelEdgeFadeState();
}

class PhonePanelEdgeFadeState extends State<PhonePanelEdgeFade> {
  /// Height of each fade; shrinks to nothing over the last points of the list.
  double top = 0;
  double bottom = 0;

  bool _onMetrics(ScrollMetrics metrics) {
    final newTop = metrics.extentBefore.clamp(0.0, PhonePanelEdgeFade.extent);
    final newBottom = metrics.extentAfter.clamp(0.0, PhonePanelEdgeFade.extent);
    if (newTop != top || newBottom != bottom) {
      setState(() {
        top = newTop;
        bottom = newBottom;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => _onMetrics(notification.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) => _onMetrics(notification.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final height = math.max(bounds.height, 1.0);
            const solid = Color(0xFFFFFFFF);
            const clear = Color(0x00FFFFFF);
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [top > 0 ? clear : solid, solid, solid, bottom > 0 ? clear : solid],
              stops: [0, math.min(top / height, 0.5), math.max(1 - bottom / height, 0.5), 1],
            ).createShader(bounds);
          },
          child: widget.child,
        ),
      ),
    );
  }
}

/// A rounded card with a hairline between its rows.
class PhonePanelCard extends StatelessWidget {
  final List<Widget> children;

  const PhonePanelCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: phonePanelFill(context),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: kPhonePanelInset,
                endIndent: kPhonePanelInset,
                color: tokens(context).outline,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Small heading above a card, only where two cards need telling apart.
class PhonePanelHeading extends StatelessWidget {
  final String label;

  const PhonePanelHeading(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(kPhonePanelInset, 0, kPhonePanelInset, 6),
        child: Text(
          label,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tokens(context).textMuted),
        ),
      ),
    );
  }
}

/// One line of text in a card: nothing to choose, or a wait with a spinner.
class PhonePanelNote extends StatelessWidget {
  final String text;
  final bool busy;

  const PhonePanelNote(this.text, {super.key, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    return Semantics(
      liveRegion: busy,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kPhonePanelRowHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: kPhonePanelInset, vertical: 8),
          child: Row(
            children: [
              if (busy) ...[
                SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(text, style: TextStyle(fontSize: 15, color: tk.textMuted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row in a [PhonePanelCard]: a choice (with [selected]) or an entry that
/// opens something (with [chevron]).
class PhonePanelRow extends StatelessWidget {
  final String title;
  final String? detail;
  final String? value;
  final IconData? icon;

  /// Null for a row that is not a choice; VoiceOver then says nothing about it.
  final bool? selected;

  /// Takes the place of the check mark (the primary/secondary subtitle badge).
  final Widget? badge;
  final bool chevron;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String automationId;
  final String automationInstance;

  const PhonePanelRow({
    super.key,
    required this.title,
    this.detail,
    this.value,
    this.icon,
    this.selected,
    this.badge,
    this.chevron = false,
    this.onTap,
    this.onLongPress,
    required this.automationId,
    required this.automationInstance,
  });

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    final accent = Theme.of(context).colorScheme.primary;
    final chosen = selected ?? false;
    final large = phonePanelLargeText(context);
    final value = this.value;
    final valueText = value == null
        ? null
        : Text(
            value,
            maxLines: large ? null : 1,
            overflow: large ? null : TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, color: tk.textMuted),
          );
    final trailing =
        badge ??
        (chosen
            ? AppIcon(Symbols.check_rounded, fill: 1, color: accent, size: 22)
            : chevron
            ? AppIcon(Symbols.chevron_right_rounded, color: tk.textMuted, size: 20)
            : null);
    return AutomationNode(
      id: automationId,
      instance: automationInstance,
      role: automationId == AutomationIds.playerPanelRow ? 'list.item' : 'button',
      label: title,
      state: () => {'selected': chosen},
      child: MergeSemantics(
        child: Semantics(
          button: true,
          enabled: onTap != null,
          selected: selected,
          inMutuallyExclusiveGroup: selected == null ? null : true,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kPhonePanelRowHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: kPhonePanelInset, vertical: 6),
                child: Row(
                  children: [
                    if (icon != null) ...[AppIcon(icon!, color: tk.textMuted, size: 22), const SizedBox(width: 10)],
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: large ? null : 2,
                            overflow: large ? null : TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: chosen ? accent : tk.text,
                            ),
                          ),
                          if (detail != null)
                            Text(
                              detail!,
                              maxLines: large ? null : 2,
                              overflow: large ? null : TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: tk.textMuted),
                            ),
                          if (large && valueText != null) valueText,
                        ],
                      ),
                    ),
                    if (!large && valueText != null) ...[
                      const SizedBox(width: 12),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: valueText),
                    ],
                    if (trailing != null) ...[const SizedBox(width: 8), trailing],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
