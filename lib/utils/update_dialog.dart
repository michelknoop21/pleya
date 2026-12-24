import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../i18n/strings.g.dart';
import '../services/update_service.dart';
import '../widgets/dialog_action_button.dart';
import 'dialogs.dart';

Future<void> showUpdateAvailableDialog(
  BuildContext context,
  Map<String, dynamic> updateInfo, {
  required String title,
  required String dismissLabel,
  bool showSkipVersion = false,
}) {
  // Only the Android check names one: the page to download the new version from.
  // The dialog spells it out, because many a TV has no browser to open it with.
  final downloadAddress = updateInfo['downloadAddress'] as String?;
  final openFailed = ValueNotifier(false);

  return showScopedDialog<void>(
    context: context,
    builder: (dialogContext) {
      final latestVersion = updateInfo['latestVersion'] as String;
      final releaseUrl = updateInfo['releaseUrl'] as String;

      final dialog = AlertDialog(
        scrollable: downloadAddress != null,
        title: Text(title),
        content: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Text(
              t.update.versionAvailable(version: latestVersion),
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              t.update.currentVersion(version: updateInfo['currentVersion']),
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            if (downloadAddress != null) ...[
              const SizedBox(height: 16),
              ValueListenableBuilder(
                valueListenable: openFailed,
                builder: (_, failed, _) => Text(
                  failed
                      ? t.update.openDownloadPageFailed(address: downloadAddress)
                      : t.update.downloadHint(address: downloadAddress),
                ),
              ),
            ],
          ],
        ),
        actions: [
          DialogActionButton(
            onPressed: () => Navigator.pop(dialogContext),
            label: dismissLabel,
            // The remote needs a button to start from, and this is the harmless one.
            autofocus: downloadAddress != null,
          ),
          if (showSkipVersion)
            DialogActionButton(
              onPressed: () async {
                await UpdateService.skipVersion(latestVersion);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              label: t.update.skipVersion,
            ),
          DialogActionButton(
            onPressed: () async {
              final url = Uri.parse(releaseUrl);
              if (downloadAddress != null) {
                if (await openInBrowser(url)) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } else {
                  openFailed.value = true;
                }
                return;
              }
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            label: downloadAddress != null ? t.update.openDownloadPage : t.update.viewRelease,
            isPrimary: true,
          ),
        ],
      );
      return downloadAddress == null ? dialog : _HoldsFocus(child: dialog);
    },
  );
}

/// Whether [url] opened. Without a browser, as on many a TV, Android throws.
Future<bool> openInBrowser(Uri url) async {
  try {
    return await canLaunchUrl(url) && await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Keeps the focus in the dialog while it is the top route. At startup Home is
/// still loading underneath and asks for the focus when it is ready, which
/// would leave a remote steering a page behind the dialog.
class _HoldsFocus extends StatefulWidget {
  const _HoldsFocus({required this.child});

  final Widget child;

  @override
  State<_HoldsFocus> createState() => _HoldsFocusState();
}

class _HoldsFocusState extends State<_HoldsFocus> {
  final _scope = FocusScopeNode(debugLabel: 'update dialog');

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  void _onFocusChange(bool hasFocus) {
    if (!hasFocus && mounted && ModalRoute.of(context)?.isCurrent == true) _scope.requestFocus();
  }

  @override
  Widget build(BuildContext context) => FocusScope(node: _scope, onFocusChange: _onFocusChange, child: widget.child);
}
