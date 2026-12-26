import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/navigation/close_own_page.dart';

void main() {
  late GlobalKey<NavigatorState> navigator;
  late BuildContext own;
  late List<Object?> results;

  Future<void> pump(WidgetTester tester) async {
    navigator = GlobalKey<NavigatorState>();
    results = [];
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const Text('beneath')));
    unawaited(
      navigator.currentState!
          .push<bool>(
            MaterialPageRoute(
              builder: (context) {
                own = context;
                return const Text('own');
              },
            ),
          )
          .then(results.add),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a page on top closes with its answer', (tester) async {
    await pump(tester);
    closeOwnPage(own, true);
    await tester.pumpAndSettle();
    expect(find.text('own'), findsNothing);
    expect(find.text('beneath'), findsOneWidget);
    expect(results, [true]);
  });

  testWidgets('a page beneath another closes alone, with its answer', (tester) async {
    await pump(tester);
    unawaited(navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('on top'))));
    await tester.pumpAndSettle();
    closeOwnPage(own, true);
    await tester.pumpAndSettle();
    expect(find.text('own', skipOffstage: false), findsNothing);
    expect(find.text('on top'), findsOneWidget);
    expect(results, [true]);
  });

  testWidgets('a page that is already closing closes nothing more', (tester) async {
    await pump(tester);
    navigator.currentState!.pop(false);
    closeOwnPage(own, true);
    await tester.pumpAndSettle();
    closeOwnPage(own, true);
    await tester.pumpAndSettle();
    expect(find.text('beneath'), findsOneWidget);
    expect(results, [false]);
  });
}
