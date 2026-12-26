import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_input.dart';
import 'package:pleya/screens/profile/pin_entry_dialog.dart';

import '../test_helpers/prefs.dart';

/// Pleya Verify types through [dispatchAutomationText]. What it types has to
/// arrive the way a keyboard's text does: through the field's formatters and
/// `onChanged`, which the PIN dialog acts on.
void main() {
  setUp(resetSharedPreferencesForTest);

  testWidgets('typed text goes through the formatters and onChanged', (tester) async {
    final changes = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            autofocus: true,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: changes.add,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(dispatchAutomationText('1a2'), AutomationInputResult.dispatched);
    expect(changes, ['12']);
    expect(dispatchAutomationText('3'), AutomationInputResult.dispatched);
    expect(changes, ['12', '123']);
  });

  testWidgets('a PIN typed this way submits the dialog', (tester) async {
    String? pin;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => pin = await showPinEntryDialog(context, 'Kind'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    dispatchAutomationText('1233');
    await tester.pumpAndSettle();
    expect(pin, '1233');
  });
}
