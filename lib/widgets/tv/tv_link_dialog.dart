import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/strings.g.dart';
import '../../utils/app_logger.dart';
import '../../utils/dialogs.dart';
import '../../utils/layout_constants.dart';
import '../../utils/platform_detector.dart';
import '../dialog_action_button.dart';

/// Opens [url] in the browser, or shows it to pick up on a phone when the TV
/// has none. Apple TV never has one; an Android TV sometimes does.
Future<void> openTvLink(BuildContext context, {required String title, required String url}) async {
  if (!PlatformDetector.isAppleTV()) {
    try {
      if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) return;
    } catch (e) {
      appLogger.d('No browser for a link on TV', error: e);
    }
  }
  if (!context.mounted) return;
  await showScopedDialog<void>(
    context: context,
    builder: (_) => TvLinkDialog(title: title, url: url),
  );
}

/// The address as a QR code and as text, as the sign-in dialogs show theirs.
class TvLinkDialog extends StatelessWidget {
  const TvLinkDialog({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = 240 * TvLayoutConstants.scaleOf(context);
    return AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t.trackers.oauthProxy.body, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 24),
          // QrImageView has no intrinsic size, which AlertDialog asks for.
          SizedBox.square(
            dimension: size,
            child: QrImageView(data: url, size: size, backgroundColor: Colors.white),
          ),
          const SizedBox(height: 24),
          Text(url, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
        ],
      ),
      actions: [
        DialogActionButton(
          autofocus: true,
          isPrimary: true,
          onPressed: () => Navigator.pop(context),
          label: t.common.close,
        ),
      ],
    );
  }
}
