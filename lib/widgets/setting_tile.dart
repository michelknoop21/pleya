import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../i18n/strings.g.dart';
import '../screens/settings/settings_utils.dart';
import '../services/settings_service.dart';
import '../theme/mono_tokens.dart';
import '../utils/platform_detector.dart';
import 'app_icon.dart';
import 'clickable_cursor.dart';
import 'media_markers.dart';
import 'settings/setting_value_label.dart';
import 'settings_section.dart';

export 'settings/setting_value_tiles.dart';

/// Reactive setting tiles bound to a [Pref] via [SettingsService.listenable].
/// Eliminates the field-mirror + setState + manual reload pattern that used to
/// surround every settings row.

class _TileBase {
  static SettingsService get _svc => SettingsService.instance;
}

/// SwitchListTile bound to a [Pref<bool>].
class SettingSwitchTile extends StatelessWidget {
  final Pref<bool> pref;
  final IconData icon;
  final String title;
  final String? subtitle;
  final FutureOr<void> Function(bool)? onAfterWrite;

  /// Asked before the new value is written; anything but true leaves the
  /// setting as it is. For a switch that not everyone at the device may flip.
  final FutureOr<bool> Function(bool)? mayWrite;
  final bool enabled;
  final FocusNode? focusNode;

  const SettingSwitchTile({
    super.key,
    required this.pref,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onAfterWrite,
    this.mayWrite,
    this.enabled = true,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final svc = _TileBase._svc;
    final shown = settingsRowDescription(context, subtitle, enabled: enabled);
    return ValueListenableBuilder<bool>(
      valueListenable: svc.listenable(pref),
      builder: (_, value, _) => SettingRowFocus(
        enabled: enabled,
        focusNode: focusNode,
        onSelect: () => _write(svc, !value),
        automationInstance: 'setting.${pref.key}',
        automationState: () => {'value': value},
        child: ClickableCursor(
          enabled: enabled,
          // SwitchListTile merges its own semantics, so the hint goes on the
          // title inside that node, where VoiceOver reads it with the switch.
          child: SwitchListTile(
            contentPadding: settingRowPadding(),
            secondary: settingsRowLeading(context, icon),
            title: settingsRowWithHint(settingsRowHint(context, subtitle, enabled: enabled), Text(title)),
            subtitle: shown != null ? Text(shown) : null,
            value: value,
            onChanged: enabled ? (v) => _write(svc, v) : null,
          ),
        ),
      ),
    );
  }

  Future<void> _write(SettingsService svc, bool value) async {
    final allowed = mayWrite;
    if (allowed != null && await allowed(value) != true) return;
    await svc.write(pref, value);
    final callback = onAfterWrite;
    if (callback != null) await callback(value);
  }
}

/// A switch row that looks exactly like [SettingSwitchTile] but is driven by an
/// explicit value instead of a [Pref].
///
/// For state that deliberately does not live in preferences: the Tautulli
/// history policy belongs to the server's integration record, next to the
/// credential it authorises, so it survives a disconnect and cannot be flipped
/// by hand-editing a plain preference key.
class SettingSwitchRow extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool enabled;
  final FocusNode? focusNode;

  /// Fixed by something else (a Plex restriction): drawn in the active
  /// colour with a lock in the thumb, and still focusable so the D-pad
  /// reaches it and its subtitle is read, but it does nothing.
  final bool locked;

  const SettingSwitchRow({
    super.key,
    required this.value,
    required this.onChanged,
    required this.icon,
    required this.title,
    this.subtitle,
    this.enabled = true,
    this.focusNode,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final active = enabled && onChanged != null && !locked;
    // A locked switch keeps its line: it says what holds the value.
    final shown = settingsRowDescription(context, subtitle, enabled: active);
    return SettingRowFocus(
      enabled: active || locked,
      focusNode: focusNode,
      onSelect: () {
        if (active) onChanged!(!value);
      },
      child: ClickableCursor(
        enabled: active,
        // The description a Studio page hides stays the VoiceOver hint, on the
        // title inside the switch's own merged node, as on [SettingSwitchTile].
        child: SwitchListTile(
          contentPadding: settingRowPadding(),
          secondary: settingsRowLeading(context, icon),
          title: settingsRowWithHint(settingsRowHint(context, subtitle, enabled: active), Text(title)),
          subtitle: shown != null ? Text(shown) : null,
          value: value,
          // A no-op keeps a locked switch in the active colour.
          onChanged: active ? onChanged : (locked ? (_) {} : null),
          // The track's colour: the theme draws a thumb icon white on the white thumb.
          thumbIcon: locked
              ? WidgetStatePropertyAll(Icon(Symbols.lock_rounded, color: Theme.of(context).colorScheme.primary))
              : null,
        ),
      ),
    );
  }
}

/// Standard settings row that navigates to another screen.
class SettingNavigationTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final WidgetBuilder? destinationBuilder;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final IconData trailingIcon;

  /// What the destination asks for next ("API-sleutel"), right-aligned
  /// before the chevron.
  final String? trailingLabel;

  /// A row that removes or resets something: its title in the Studio
  /// series' destructive ink ([settingsDestructiveInk]). The confirmation
  /// behind it is the action's own.
  final bool destructive;

  /// Amber dot next to the chevron, same convention and color
  /// (`kAccentAlt`) as `TvTopNavigation`'s expired-session marker: something
  /// the viewer can fix from here, not breakage, so it stays off the brand
  /// red.
  final bool needsAttention;

  /// Registers the row as `my_pleya.section.tile[<automationInstance>]`, the
  /// focusable id a TV scenario walks to. A-24b keeps the ids these rows had
  /// as tiles on the TV Instellingen page (`settings.<key>`).
  final String? automationInstance;

  const SettingNavigationTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.destinationBuilder,
    this.onTap,
    this.focusNode,
    this.trailingIcon = Symbols.chevron_right_rounded,
    this.trailingLabel,
    this.needsAttention = false,
    this.destructive = false,
    this.automationInstance,
  }) : assert(destinationBuilder != null || onTap != null);

  @override
  Widget build(BuildContext context) {
    void activate() {
      final handler = onTap;
      if (handler != null) {
        handler();
        return;
      }
      pushSettingsPage(context, destinationBuilder!, id: title);
    }

    // A-24, off TV: where the value goes ([settingValuePlacement]). A value
    // that does not fit beside the title takes the line under it, as the
    // main settings page showed it before, so nothing is cut.
    final label = trailingLabel;
    final description = settingsRowDescription(context, subtitle);
    final placement = label == null || PlatformDetector.isTV()
        ? null
        : settingValuePlacement(context, title: title, value: label, hasDescription: description != null);
    // Joined, like the value tiles do: the value never pushes the description out.
    final subtitleText = placement == SettingValuePlacement.subtitle
        ? (description == null ? label : '$label · $description')
        : description;

    return SettingRowFocus(
      focusNode: focusNode,
      onSelect: activate,
      automationInstance: automationInstance,
      automationState: automationInstance == null ? null : () => {'title': title, 'value': ?label},
      child: ClickableCursor(
        child: settingsRowWithHint(
          settingsRowHint(context, subtitle),
          ListTile(
            contentPadding: settingRowPadding(),
            leading: settingsRowLeading(context, icon),
            title: placement == SettingValuePlacement.titleLine
                ? SettingTitleWithValue(title: title, value: label!)
                : Text(title, style: destructive ? TextStyle(color: settingsDestructiveInk(context)) : null),
            subtitle: subtitleText != null ? Text(subtitleText) : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // TV keeps its own text style from TvSettingsDensity.
                if (label != null && PlatformDetector.isTV()) ...[Text(label), const SizedBox(width: 16)],
                if (placement == SettingValuePlacement.trailing) ...[
                  SettingValueLabel(label!, title: title),
                  const SizedBox(width: 8),
                ],
                if (needsAttention) ...[
                  Semantics(label: t.tvNavigation.attentionRequired, child: const NewEpisodeDot()),
                  const SizedBox(width: 8),
                ],
                AppIcon(trailingIcon, fill: 1, size: 20, color: tokens(context).textMuted),
              ],
            ),
            onTap: activate,
          ),
        ),
      ),
    );
  }
}

/// ListTile that opens [showRegexInputDialog] for a [Pref<String>].
class SettingRegexTile extends StatelessWidget {
  final Pref<String> pref;
  final IconData icon;
  final String title;
  final String subtitle;
  final String defaultValue;
  final FutureOr<void> Function(String)? onAfterWrite;

  const SettingRegexTile({
    super.key,
    required this.pref,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.defaultValue,
    this.onAfterWrite,
  });

  @override
  Widget build(BuildContext context) {
    final svc = _TileBase._svc;
    return ValueListenableBuilder<String>(
      valueListenable: svc.listenable(pref),
      builder: (_, value, _) {
        void activate() => showRegexInputDialog(
          context: context,
          title: title,
          currentValue: value,
          defaultValue: defaultValue,
          onSave: (v) async {
            await svc.write(pref, v);
            final callback = onAfterWrite;
            if (callback != null) await callback(v);
          },
        );

        final shown = settingsRowDescription(context, subtitle);
        return SettingRowFocus(
          onSelect: activate,
          child: ClickableCursor(
            child: settingsRowWithHint(
              settingsRowHint(context, subtitle),
              ListTile(
                leading: settingsRowLeading(context, icon),
                contentPadding: settingRowPadding(),
                title: Text(title),
                subtitle: shown == null ? null : Text(shown),
                trailing: AppIcon(Symbols.chevron_right_rounded, fill: 1, size: 20, color: tokens(context).textMuted),
                onTap: activate,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// SegmentedSetting bound to a [Pref<T>]. Use [encode]/[decode] when the
/// stored type differs from the segment type (e.g. bool stored, segments
/// over enum).
class SettingSegmentedTile<T, S> extends StatelessWidget {
  final Pref<S> pref;
  final IconData icon;
  final String title;
  final List<ButtonSegment<T>> segments;
  final T Function(S) decode;
  final S Function(T) encode;
  final FutureOr<void> Function(T)? onAfterWrite;

  const SettingSegmentedTile({
    super.key,
    required this.pref,
    required this.icon,
    required this.title,
    required this.segments,
    required this.decode,
    required this.encode,
    this.onAfterWrite,
  });

  @override
  Widget build(BuildContext context) {
    final svc = _TileBase._svc;
    return ValueListenableBuilder<S>(
      valueListenable: svc.listenable(pref),
      builder: (_, raw, _) {
        final value = decode(raw);
        return SegmentedSetting<T>(
          icon: icon,
          title: title,
          segments: segments,
          selected: value,
          onChanged: (v) async {
            await svc.write(pref, encode(v));
            final callback = onAfterWrite;
            if (callback != null) await callback(v);
          },
        );
      },
    );
  }
}

/// ListTile that opens [showColorInputDialog] for a hex-string [Pref].
/// Trailing widget is a small color swatch.
class SettingColorTile extends StatelessWidget {
  final Pref<String> pref;
  final IconData icon;
  final String title;
  final String? subtitle;
  final FutureOr<void> Function(String hex)? onAfterWrite;

  const SettingColorTile({
    super.key,
    required this.pref,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onAfterWrite,
  });

  @override
  Widget build(BuildContext context) {
    final svc = _TileBase._svc;
    return ValueListenableBuilder<String>(
      valueListenable: svc.listenable(pref),
      builder: (_, hex, _) {
        void activate() => showColorInputDialog(
          context: context,
          title: title,
          currentHex: hex,
          onSave: (v) async {
            await svc.write(pref, v);
            final callback = onAfterWrite;
            if (callback != null) await callback(v);
          },
        );

        final shown = settingsRowDescription(context, subtitle);
        return SettingRowFocus(
          onSelect: activate,
          child: ClickableCursor(
            child: ListTile(
              leading: settingsRowLeading(context, icon),
              contentPadding: settingRowPadding(),
              title: Text(title),
              subtitle: shown != null ? Text(shown) : null,
              trailing: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: hexToColor(hex),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                ),
              ),
              onTap: activate,
            ),
          ),
        );
      },
    );
  }
}
