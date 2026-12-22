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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (var i = 0; i < tabs.length; i++) Expanded(child: _tab(context, i))],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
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
                  // Three words share one line at every text size: the label
                  // grows until it fills its segment and stops there.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tab.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? tk.bg : tk.textMuted,
                      ),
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
