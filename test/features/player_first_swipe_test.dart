import 'package:PiliPlus/common/widgets/gesture/player_gesture_recognizer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<Offset>> mountPlayerSurface(WidgetTester tester) async {
    final requests = <Offset>[];
    final tap = TapGestureRecognizer()..onTap = () {};
    final scale = PlayerScaleGestureRecognizer(dragStartBehavior: .start)
      ..gestureSettings = const DeviceGestureSettings(touchSlop: 9);
    scale.onUpdate = (details) {
      if (scale.takeCenterSwipeUp(details, 300)) {
        requests.add(details.localFocalPoint);
      }
    };
    addTearDown(tap.dispose);
    addTearDown(scale.dispose);
    await tester.pumpWidget(
      Align(
        alignment: Alignment.topLeft,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            tap.addPointer(event);
            scale.addPointer(event);
          },
          child: const SizedBox(width: 300, height: 180),
        ),
      ),
    );
    return requests;
  }

  testWidgets('first upward flick enters with just one move before lift', (
    t,
  ) async {
    final requests = await mountPlayerSurface(t);
    final finger = await t.startGesture(const Offset(150, 120));
    await finger.moveBy(const Offset(0, -55));
    await finger.up();
    expect(requests, [const Offset(150, 65)]);
  });

  testWidgets('one request per swipe, subsequent contact can enter again', (
    t,
  ) async {
    final requests = await mountPlayerSurface(t);
    for (var i = 0; i < 2; i++) {
      final finger = await t.startGesture(const Offset(150, 130));
      for (var frame = 0; frame < 9; frame++) {
        await finger.moveBy(const Offset(0, -5));
      }
      await finger.up();
      expect(requests, hasLength(i + 1));
    }
  });

  testWidgets('side, downward, diagonal, tap and jitter do not enter', (
    t,
  ) async {
    final requests = await mountPlayerSurface(t);
    for (final (start, delta) in [
      (const Offset(92, 120), const Offset(12, -60)),
      (const Offset(214, 120), const Offset(-16, -60)),
      (const Offset(150, 60), const Offset(0, 60)),
      (const Offset(150, 120), const Offset(45, -40)),
      (const Offset(150, 120), const Offset(0, -2)),
      (const Offset(150, 120), Offset.zero),
    ]) {
      final finger = await t.startGesture(start);
      await finger.moveBy(delta);
      await finger.up();
    }
    expect(requests, isEmpty);
  });

  testWidgets('a pinch or cancelled touch leaves no pending swipe', (t) async {
    final requests = await mountPlayerSurface(t);
    final first = await t.startGesture(const Offset(150, 125));
    final second = await t.startGesture(const Offset(175, 125));
    await first.moveBy(const Offset(0, -40));
    await second.up();
    await first.moveBy(const Offset(0, -40));
    await first.up();
    final cancelled = await t.startGesture(const Offset(150, 120));
    await cancelled.cancel();
    expect(requests, isEmpty);
    await t.dragFrom(const Offset(150, 120), const Offset(0, -55));
    expect(requests, hasLength(1));
  });
}
