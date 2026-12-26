import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/automation/automation_registry.dart';
import 'package:pleya/automation/pleya_verify.dart';
import 'package:pleya/utils/dialogs.dart';

/// What `tvos.playback.silent-server` reads off the question: the id of the
/// button the remote is on says so. In a normal run the ids are not
/// registered, and the focus node they were given is checked instead.
void main() {
  testWidgets('the automation id of a confirm dialog button follows the focus', (tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            host = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final answer = Navigator.of(host).push(
      confirmDialogRoute(
        host,
        title: 'Title',
        message: 'Message',
        cancelText: 'Wait',
        confirmText: 'Go',
        cancelAutomationId: 'test.wait',
        confirmAutomationId: 'test.go',
      ),
    );
    await tester.pumpAndSettle();

    bool focused(String id) {
      final node = tester.widget<AutomationNode>(
        find.byWidgetPredicate((widget) => widget is AutomationNode && widget.id == id),
      );
      final has = node.focusNode?.hasPrimaryFocus ?? false;
      if (kPleyaVerify) {
        final declared = (AutomationRegistry.instance.snapshot()['declared']! as List).cast<Map<String, Object?>>();
        expect(declared.singleWhere((entry) => entry['id'] == id)['focused'], has);
      }
      return has;
    }

    expect((focused('test.wait'), focused('test.go')), (true, false));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect((focused('test.wait'), focused('test.go')), (false, true));

    final nodes = [for (final node in tester.widgetList<AutomationNode>(find.byType(AutomationNode))) node.focusNode!];
    expect(nodes, hasLength(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
    for (final node in nodes) {
      expect(() => ChangeNotifier.debugAssertNotDisposed(node), throwsFlutterError, reason: '${node.debugLabel} stays');
    }
  });
}
