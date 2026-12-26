import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/lost_focus.dart';

class _Surface extends StatefulWidget {
  const _Surface({super.key, required this.node, this.other});

  final FocusNode node;
  final FocusNode? other;

  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  bool hasCard = true;
  int rescued = 0;

  void loseCard() => setState(() {
    hasCard = false;
    rescueLostFocus(this, () => rescued++);
  });

  Future<void> openFromCard(Future<void> Function() open) =>
      rescueAfterReturn(this, open: open, gone: () => !hasCard, move: () => rescued++);

  void dropCard() => setState(() => hasCard = false);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (hasCard) Focus(focusNode: widget.node, child: const SizedBox()),
      if (widget.other case final other?) Focus(focusNode: other, child: const SizedBox()),
    ],
  );
}

void main() {
  final card = FocusNode(debugLabel: 'card');
  final other = FocusNode(debugLabel: 'other card');
  final menuItem = FocusNode(debugLabel: 'menu item');
  final menu = FocusScopeNode(debugLabel: 'menu');
  tearDownAll(() {
    card.dispose();
    other.dispose();
    menuItem.dispose();
    menu.dispose();
  });

  // [menu] is a scope beside the surface: a side menu or panel on the same route.
  Future<_SurfaceState> boot(WidgetTester tester) async {
    final key = GlobalKey<_SurfaceState>();
    await tester.pumpWidget(
      Column(
        children: [
          FocusScope(
            node: menu,
            child: Focus(focusNode: menuItem, child: const SizedBox()),
          ),
          FocusScope(
            child: _Surface(key: key, node: card, other: other),
          ),
        ],
      ),
    );
    card.requestFocus();
    await tester.pump();
    expect(card.hasPrimaryFocus, isTrue);
    return key.currentState!;
  }

  testWidgets('the card goes and nothing takes over: the focus is lost', (tester) async {
    final surface = await boot(tester);
    surface.loseCard();
    await tester.pump();
    expect(surface.rescued, 1);
  });

  testWidgets('another control holds the focus: not lost', (tester) async {
    final surface = await boot(tester);
    menuItem.requestFocus();
    await tester.pump();
    surface.loseCard();
    await tester.pump();
    expect(surface.rescued, 0);
  });

  testWidgets('a scope beside the surface holds the focus, with no control yet: not lost', (tester) async {
    final surface = await boot(tester);
    menu.requestScopeFocus();
    await tester.pump();
    expect(menu.hasPrimaryFocus, isTrue);
    surface.loseCard();
    await tester.pump();
    expect(surface.rescued, 0);
  });

  group('back from what the card opened', () {
    testWidgets('the card is gone and an older card got the focus: move', (tester) async {
      final surface = await boot(tester);
      final closed = Completer<void>();
      unawaited(surface.openFromCard(() => closed.future));
      menuItem.requestFocus();
      await tester.pump();
      surface.dropCard();
      await tester.pump();
      other.requestFocus();
      await tester.pump();
      closed.complete();
      await tester.pump();
      await tester.pump();
      expect(surface.rescued, 1);
    });

    testWidgets('the card is still there: stay', (tester) async {
      final surface = await boot(tester);
      final closed = Completer<void>();
      unawaited(surface.openFromCard(() => closed.future));
      menuItem.requestFocus();
      await tester.pump();
      card.requestFocus();
      await tester.pump();
      closed.complete();
      await tester.pump();
      await tester.pump();
      expect(surface.rescued, 0);
    });

    testWidgets('nothing opened and the viewer walked on: stay', (tester) async {
      final surface = await boot(tester);
      final closed = Completer<void>();
      unawaited(surface.openFromCard(() => closed.future));
      other.requestFocus();
      await tester.pump();
      surface.dropCard();
      await tester.pump();
      closed.complete();
      await tester.pump();
      await tester.pump();
      expect(surface.rescued, 0);
      expect(other.hasPrimaryFocus, isTrue);
    });

    testWidgets('something else still holds the focus: stay', (tester) async {
      final surface = await boot(tester);
      final closed = Completer<void>();
      unawaited(surface.openFromCard(() => closed.future));
      menuItem.requestFocus();
      await tester.pump();
      surface.dropCard();
      closed.complete();
      await tester.pump();
      await tester.pump();
      expect(surface.rescued, 0);
    });
  });
}
