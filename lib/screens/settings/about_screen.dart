import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pleya/widgets/pleya_logo.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/focused_scroll_scaffold.dart';
import '../../widgets/setting_tile.dart';
import '../../widgets/settings_section.dart';
import '../../i18n/strings.g.dart';
import 'licenses_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static final Future<PackageInfo> _packageInfoFuture = PackageInfo.fromPlatform();

  // Pleya is a fork of Plezy (GPL-3.0). Attribution and the corresponding-source
  // offer below are required by the licence; the public source and privacy
  // policy URLs are supplied at build time.
  /// Shared with `TvAboutScreen`: one place for the attribution URLs and the
  /// licence notice, so the two presentations cannot drift into two
  /// different offers of corresponding source.
  static const String upstreamUrl = 'https://github.com/edde746/plezy';
  static const String sourceRepoUrl = String.fromEnvironment(
    'SOURCE_REPO_URL',
    defaultValue: 'https://github.com/michelknoop21/pleya',
  );
  static const String privacyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://pleya.app/privacy',
  );

  /// The source of this very build: the commit it was made from, when the
  /// build says which one that is.
  static final String sourceUrl = sourceUrlFor(sourceRepoUrl, const String.fromEnvironment('GIT_COMMIT'));

  /// Only GitHub's `/tree/<commit>` is known to work, so any other host, or a
  /// build without a commit, falls back to the repository.
  static String sourceUrlFor(String repoUrl, String commit) {
    final isCommit = RegExp(r'^[0-9a-f]{7,40}$').hasMatch(commit);
    if (!isCommit || Uri.tryParse(repoUrl)?.host != 'github.com') return repoUrl;
    return '${repoUrl.replaceFirst(RegExp(r'(\.git)?/*$'), '')}/tree/$commit';
  }

  /// The attribution and corresponding-source offer the GPL requires.
  static const String licenceNotice =
      'Developed by BuildMind.\n\n'
      'Pleya is based on Plezy (© edde746) and is free software, '
      'licensed under the GNU General Public License v3.0. '
      'You may redistribute and modify it under those terms.';

  /// TMDB's own logo, which its attribution rules ask for next to the notice.
  static const tmdbLogo = 'assets/rating_icons/tmdb.svg';

  /// The data sources of Big P's title facts, shared with `TvAboutScreen`.
  /// No icon means the TMDB logo; its line ends in the notice TMDB requires,
  /// in English in every language.
  static List<(IconData?, String)> sourceLines() => [
    (null, '${t.about.tmdbSource}\n${t.about.tmdbAttribution}'),
    (Symbols.database_rounded, t.about.wikidataSource),
    (Symbols.tv_rounded, t.about.tvmazeSource),
    (Symbols.thumbs_up_down_rounded, t.about.traktSource),
  ];

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final appName = t.app.title;

    return FutureBuilder<PackageInfo>(
      future: _packageInfoFuture,
      builder: (context, snapshot) {
        final appVersion = snapshot.data?.version ?? '';
        return FocusedScrollScaffold(
          title: Text(t.about.title),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // App Icon and Name
                  Center(
                    child: Column(
                      children: [
                        const SizedBox(height: 24),
                        const PleyaLogo(size: 88),
                        const SizedBox(height: 16),
                        Text(appName, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: .bold)),
                        const SizedBox(height: 8),
                        Text(
                          t.about.versionLabel(version: appVersion),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          t.about.appDescription,
                          style: Theme.of(context).textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Developer + attribution + GPL notice (licence requirement)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        licenceNotice,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  SettingsGroup(
                    children: [
                      SettingNavigationTile(
                        icon: Symbols.code_rounded,
                        title: t.about.sourceCode,
                        subtitle: t.about.sourceCodeDescription,
                        trailingIcon: Symbols.open_in_new_rounded,
                        onTap: () => _open(sourceUrl),
                      ),
                      SettingNavigationTile(
                        icon: Symbols.fork_right_rounded,
                        title: t.about.basedOnPlezy,
                        subtitle: t.about.upstreamProject,
                        trailingIcon: Symbols.open_in_new_rounded,
                        onTap: () => _open(upstreamUrl),
                      ),
                      SettingNavigationTile(
                        icon: Symbols.privacy_tip_rounded,
                        title: t.about.privacyPolicy,
                        trailingIcon: Symbols.open_in_new_rounded,
                        onTap: () => _open(privacyUrl),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Data sources Big P uses.
                  SettingsGroup(
                    children: [
                      for (final (icon, text) in sourceLines())
                        ListTile(
                          leading: icon == null
                              ? SvgPicture.asset(tmdbLogo, width: 36, semanticsLabel: 'TMDB')
                              : SettingsIconBadge(icon),
                          title: Text(text),
                        ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Open Source Licenses
                  SettingsGroup(
                    children: [
                      SettingNavigationTile(
                        icon: Symbols.description_rounded,
                        title: t.about.openSourceLicenses,
                        subtitle: t.about.viewLicensesDescription,
                        onTap: () {
                          Navigator.push(
                            context,
                            settingsStudioRoute<void>(context, (context) => const LicensesScreen()),
                          );
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}
