import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_render_warmup.dart';

void main() {
  testWidgets('draws once, answers while the drawing is still busy, and asks for one frame after it', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final drawing = Completer<void>();
    var drawings = 0;
    final warmup = AutomationRenderWarmup(
      draw: () {
        drawings++;
        return drawing.future;
      },
    );

    expect(warmup.poll()['state'], 'running');
    expect(warmup.poll()['state'], 'running');
    expect(drawings, 1);
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse, reason: 'a stall must not be hidden by a new frame');

    drawing.complete();
    await tester.idle();
    expect(SchedulerBinding.instance.hasScheduledFrame, isTrue);
    expect(warmup.poll()['state'], 'done');
    expect(drawings, 1);
    await tester.pump();
  });

  testWidgets('a drawing that fails is reported with its error and not tried again', (tester) async {
    var drawings = 0;
    final warmup = AutomationRenderWarmup(
      draw: () async {
        drawings++;
        throw StateError('no surface');
      },
    );
    warmup.poll();
    await tester.idle();
    final answer = warmup.poll();
    expect(answer['state'], 'failed');
    expect(answer['error'], contains('no surface'));
    expect(drawings, 1);
    await tester.pump();
  });

  testWidgets('the picture is really blurred: the gaps between the stripes are filled', (tester) async {
    await tester.runAsync(() async {
      final image = await drawBlurOffScreen();
      final pixels = (await image.toByteData())!;
      // The middle of the picture, in the middle of a gap: transparent without the blur.
      final alpha = pixels.getUint8((128 * image.width + 128 + 24) * 4 + 3);
      expect(alpha, greaterThan(60));
      image.dispose();
    });
  });

  testWidgets('the real drawing finishes and changes nothing in the widget tree', (tester) async {
    await tester.pumpWidget(const SizedBox(key: Key('screen')));
    final before = tester.allElements.length;
    final warmup = AutomationRenderWarmup();
    await tester.runAsync(() async {
      warmup.poll();
      for (var i = 0; i < 100 && warmup.poll()['state'] == 'running'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(warmup.poll()['error'], isNull);
    expect(warmup.poll()['state'], 'done');
    await tester.pump();
    expect(tester.allElements.length, before);
  });
}
