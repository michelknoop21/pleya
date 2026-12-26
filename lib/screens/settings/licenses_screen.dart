import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../widgets/focused_scroll_scaffold.dart';
import '../../widgets/loading_indicator_box.dart';
import '../../i18n/strings.g.dart';
import '../../theme/mono_tokens.dart';
import '../../widgets/settings/settings_studio_theme.dart';

class MergedLicenseEntry {
  final String packageName;
  final List<LicenseEntry> licenseEntries;
  final Set<String> allPackageNames;

  MergedLicenseEntry({required this.packageName, required this.licenseEntries, required this.allPackageNames});
}

class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key});

  static final Future<List<MergedLicenseEntry>> _licensesFuture = _loadLicenses();

  static Future<List<MergedLicenseEntry>> _loadLicenses() async {
    final licenseMap = <String, List<LicenseEntry>>{};
    final allPackageNames = <String, Set<String>>{};

    await for (final license in LicenseRegistry.licenses) {
      for (final packageName in license.packages) {
        if (!licenseMap.containsKey(packageName)) {
          licenseMap[packageName] = [];
          allPackageNames[packageName] = <String>{};
        }
        licenseMap[packageName]!.add(license);
        allPackageNames[packageName]!.addAll(license.packages);
      }
    }

    final mergedLicenses = licenseMap.entries.map((entry) {
      return MergedLicenseEntry(
        packageName: entry.key,
        licenseEntries: entry.value,
        allPackageNames: allPackageNames[entry.key]!,
      );
    }).toList();

    mergedLicenses.sort((a, b) => a.packageName.compareTo(b.packageName));
    return mergedLicenses;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MergedLicenseEntry>>(
      future: _licensesFuture,
      builder: (context, snapshot) {
        final mergedLicenses = snapshot.data;
        if (mergedLicenses == null) {
          return FocusedScrollScaffold(title: Text(t.screens.licenses), slivers: [LoadingIndicatorBox.sliver]);
        }

        return FocusedScrollScaffold(
          title: Text(t.screens.licenses),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final mergedLicense = mergedLicenses[index];
                  final packageName = mergedLicense.packageName;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        packageName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: .bold),
                      ),
                      subtitle: mergedLicense.licenseEntries.length > 1
                          ? Text(t.licenses.licensesCount(count: mergedLicense.licenseEntries.length))
                          : null,
                      trailing: const AppIcon(Symbols.chevron_right_rounded, fill: 1),
                      onTap: () => _showLicenseDetail(context, mergedLicense),
                    ),
                  );
                }, childCount: mergedLicenses.length),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showLicenseDetail(BuildContext context, MergedLicenseEntry mergedLicense) {
    Navigator.push(
      context,
      settingsStudioRoute<void>(context, (context) => _LicenseDetailScreen(mergedLicense: mergedLicense)),
    );
  }
}

class _LicenseDetailScreen extends StatefulWidget {
  final MergedLicenseEntry mergedLicense;

  const _LicenseDetailScreen({required this.mergedLicense});

  @override
  State<_LicenseDetailScreen> createState() => _LicenseDetailScreenState();
}

class _LicenseDetailScreenState extends State<_LicenseDetailScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The text is the only focus stop of this page: Up and Down scroll it, on a
  /// remote as on a keyboard.
  KeyEventResult _onKeyEvent(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || !_scroll.hasClients) return KeyEventResult.ignored;
    final down = event.logicalKey == LogicalKeyboardKey.arrowDown;
    if (!down && event.logicalKey != LogicalKeyboardKey.arrowUp) return KeyEventResult.ignored;
    final position = _scroll.position;
    final target = (position.pixels + (down ? 1 : -1) * position.viewportDimension * 0.6).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    unawaited(
      position.animateTo(
        target,
        duration: reduceMotion(context, const Duration(milliseconds: 220)),
        curve: Curves.easeOut,
      ),
    );
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return PrimaryScrollController(
      controller: _scroll,
      automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
      child: _page(context),
    );
  }

  Widget _page(BuildContext context) {
    final mergedLicense = widget.mergedLicense;
    final packageName = mergedLicense.packageName;
    final licenseEntries = mergedLicense.licenseEntries;

    return FocusedScrollScaffold(
      title: Text(packageName),
      slivers: [
        Focus(
          autofocus: true,
          // Its semantics are a box, and this is a sliver.
          includeSemantics: false,
          onKeyEvent: _onKeyEvent,
          child: SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Package info card
                if (mergedLicense.allPackageNames.length > 1)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: .start,
                        children: [
                          Text(
                            t.licenses.relatedPackages,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: .bold),
                          ),
                          const SizedBox(height: 8),
                          Text(mergedLicense.allPackageNames.join(', '), style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ),
                if (mergedLicense.allPackageNames.length > 1) const SizedBox(height: 16),

                // License cards
                ...licenseEntries.asMap().entries.map((entry) {
                  final index = entry.key;
                  final license = entry.value;
                  final isMultipleLicenses = licenseEntries.length > 1;

                  return Column(
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: .start,
                            children: [
                              Text(
                                isMultipleLicenses ? t.licenses.licenseNumber(number: index + 1) : t.licenses.license,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: .bold),
                              ),
                              const SizedBox(height: 16),
                              ...license.paragraphs.map((paragraph) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: SelectableText(
                                    paragraph.text,
                                    style: TextStyle(
                                      fontFamily: paragraph.indent > 0 ? 'monospace' : null,
                                      fontSize: 14,
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                      if (index < licenseEntries.length - 1) const SizedBox(height: 16),
                    ],
                  );
                }),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}
