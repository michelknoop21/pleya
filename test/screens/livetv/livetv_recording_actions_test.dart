import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/live_tv_dvr_support.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/models/media_grab_operation.dart';
import 'package:pleya/models/media_subscription.dart';
import 'package:pleya/screens/livetv/livetv_recording_actions.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';

/// Refuses everything.
class _Dvr implements LiveTvDvrSupport {
  @override
  bool get canManageRecordings => true;

  @override
  Future<void> cancelGrab(String operationId) async => throw StateError('refused');

  @override
  Future<void> deleteRecordingRule(String subscriptionId) async => throw StateError('refused');

  @override
  Future<MediaSubscription?> updateRecordingRule(String subscriptionId, Map<String, Object?> prefs) async =>
      throw const MediaServerAuthException('refused', statusCode: 403);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Client implements MediaServerClient {
  @override
  LiveTvDvrSupport get liveTvDvr => _Dvr();

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // Both used to say that scheduling failed.
  for (final (name, confirm, call) in <(String, String, Future<bool> Function(BuildContext))>[
    (
      'cancelling a recording',
      t.liveTv.cancelRecording,
      (c) => confirmCancelGrab(
        c,
        _Client(),
        MediaGrabOperation.fromJson(const {'key': '/media/grabbers/operations/1', 'id': '1'}),
      ),
    ),
    (
      'deleting a rule',
      t.liveTv.deleteRule,
      (c) => confirmDeleteRule(c, _Client(), MediaSubscription.fromJson(const {'key': '1', 'title': 'Sintel'})),
    ),
  ]) {
    testWidgets('$name that fails does not say scheduling failed', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            theme: monoTheme(dark: true),
            home: Builder(
              builder: (c) {
                context = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      final result = call(context);
      await tester.pumpAndSettle();
      await tester.tap(find.text(confirm));
      await tester.pumpAndSettle();

      expect(await result, isFalse);
      expect([for (final e in noticeController.visible) e.notice.title], [t.errors.somethingWentWrongTryAgain]);
      noticeController.dismissWhere((_) => true);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('saving a rule the client refuses says the recordings are for viewing', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold(body: SizedBox());
            },
          ),
        ),
      ),
    );
    final result = editRecordingRule(
      context,
      _Client(),
      MediaSubscription.fromJson(const {'key': '1', 'title': 'A rule'}),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.common.save));
    await tester.pumpAndSettle();

    expect(await result, RecordOutcome.readOnly);
    expect([for (final e in noticeController.visible) e.notice.title], [t.liveTv.recordingsReadOnly]);
    noticeController.dismissWhere((_) => true);
    await tester.pump(const Duration(seconds: 1));
  });
}
