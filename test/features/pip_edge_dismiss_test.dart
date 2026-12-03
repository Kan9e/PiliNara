import 'package:PiliPlus/common/widgets/pip_edge_dismiss.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(400, 700);
const _window = Size(180, 100);
const _windowKey = ValueKey('mini-player');

class _Window extends StatefulWidget {
  const _Window(this.start, this.onClose);
  final Offset start;
  final VoidCallback onClose;
  @override
  State<_Window> createState() => _WindowState();
}

class _WindowState extends State<_Window> with SingleTickerProviderStateMixin {
  late Offset position = widget.start;
  late final close = PipCloseAnimation(vsync: this);

  @override
  void dispose() {
    close.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: close,
    builder: (context, _) {
      final rect = close.rectAt(position & _window, _screen);
      return Stack(
        children: [
          Positioned.fromRect(
            rect: rect,
            child: PipDragSurface(
              key: _windowKey,
              screen: _screen,
              onEdgeExit: (exit) => close.close(widget.onClose, exit),
              onTap: () {},
              onDoubleTap: () {},
              onScaleStart: (_) {},
              onScaleEnd: (_) {},
              onScaleUpdate: (d) => setState(() {
                final next = position + d.focalPointDelta;
                position = Offset(next.dx.clamp(0, 220), next.dy.clamp(0, 600));
              }),
              child: const ColoredBox(color: Colors.black),
            ),
          ),
        ],
      );
    },
  );
}

void main() {
  var calls = 0;
  final window = find.byKey(_windowKey);

  Future<void> open(WidgetTester tester, Offset start) async {
    calls = 0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _screen;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: _Window(start, () => calls++)));
    await tester.pumpAndSettle();
  }

  Future<TestGesture> drag(WidgetTester tester, Offset delta) async {
    final g = await tester.startGesture(tester.getCenter(window));
    // Split the move across frames, as it would arrive from the touchscreen.
    await g.moveBy(delta * 0.55);
    await tester.pump();
    await g.moveBy(delta * 0.45);
    await tester.pump();
    return g;
  }

  for (final (name, start, travel, edge) in [
    ('left', const Offset(16, 250), const Offset(-56, 4), PipExitEdge.left),
    ('right', const Offset(204, 250), const Offset(57, -6), PipExitEdge.right),
    ('bottom', const Offset(100, 588), const Offset(2, 42), PipExitEdge.bottom),
    (
      'left corner outward',
      const Offset(0, 600),
      const Offset(-62, 10),
      PipExitEdge.left,
    ),
    (
      'left corner down',
      const Offset(0, 600),
      const Offset(-4, 40),
      PipExitEdge.bottom,
    ),
    (
      'right corner outward',
      const Offset(220, 600),
      const Offset(66, 8),
      PipExitEdge.right,
    ),
    (
      'right corner down',
      const Offset(220, 600),
      const Offset(4, 40),
      PipExitEdge.bottom,
    ),
  ]) {
    testWidgets('$name slides from visible bounds and closes once', (
      tester,
    ) async {
      await open(tester, start);
      final g = await drag(tester, travel);
      final before = tester.getRect(window);
      expect(calls, 0);
      await g.up();
      await tester.pump();
      expect(tester.getRect(window), before);
      // A second close-button request in the same frame must not replace the exit.
      final state = tester.state<_WindowState>(find.byType(_Window));
      state.close.close(() => calls++);
      await tester.pump(const Duration(milliseconds: 90));
      final mid = tester.getRect(window);
      expect(mid.width, closeTo(before.width, 1e-7));
      expect(mid.height, closeTo(before.height, 1e-7));
      expect(state.close.scale.value, 1);
      expect(state.close.opacity.value, 1);
      switch (edge) {
        case PipExitEdge.left:
          expect(mid.left, lessThan(before.left));
          expect(mid.top, before.top);
        case PipExitEdge.right:
          expect(mid.left, greaterThan(before.left));
          expect(mid.top, before.top);
        case PipExitEdge.bottom:
          expect(mid.top, greaterThan(before.top));
          expect(mid.left, before.left);
      }
      expect(calls, 0);
      await tester.pumpAndSettle();
      final end = tester.getRect(window);
      expect(switch (edge) {
        PipExitEdge.left => end.right < 0,
        PipExitEdge.right => end.left > _screen.width,
        PipExitEdge.bottom => end.top > _screen.height,
      }, isTrue);
      state.close.close(() => calls++);
      await tester.pumpAndSettle();
      expect(calls, 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  for (final x in [0.0, 220.0]) {
    testWidgets('side at $x must lift at bottom before dismissing down', (
      tester,
    ) async {
      await open(tester, Offset(x, 450));
      // Start far enough from the bottom, with a slight sideways component.
      final g = await drag(tester, Offset(x == 0 ? -8 : 8, 120));
      await g.moveBy(const Offset(0, 75));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(window).bottom, _screen.height);
      expect(calls, 0);
      final again = await drag(tester, const Offset(0, 38));
      await again.up();
      await tester.pumpAndSettle();
      expect(calls, 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  for (final move in [
    const Offset(-170, 0),
    const Offset(170, 0),
    const Offset(0, 345),
    const Offset(0, -345),
  ]) {
    testWidgets('center drag $move remains a move', (tester) async {
      await open(tester, const Offset(110, 300));
      final before = tester.getRect(window);
      final g = await drag(tester, move);
      await g.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(window), isNot(before));
      expect(calls, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  for (final move in [
    const Offset(0, -55),
    const Offset(-66, 0),
    const Offset(20, 3),
    const Offset(36, 37),
    const Offset(1, 2),
  ]) {
    testWidgets('inward, upward, ambiguous or short $move keeps playback', (
      tester,
    ) async {
      await open(tester, const Offset(220, 600));
      final g = await drag(tester, move);
      await g.up();
      await tester.pumpAndSettle();
      expect(calls, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('cancel and pinch discard the whole drag', (tester) async {
    await open(tester, const Offset(220, 600));
    final g = await drag(tester, const Offset(54, 0));
    await g.cancel();
    await tester.pumpAndSettle();
    expect(calls, 0);
    final first = await drag(tester, const Offset(35, 0));
    final second = await tester.startGesture(
      tester.getCenter(window) - const Offset(20, 0),
    );
    await second.moveBy(const Offset(-10, 0));
    await second.up();
    await first.moveBy(const Offset(15, 0));
    await first.up();
    await tester.pumpAndSettle();
    expect(calls, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('tap and outward drag starting beyond the margin stay open', (
    tester,
  ) async {
    await open(tester, const Offset(203, 250)); // 17 from the right.
    await tester.tap(window);
    await tester.pump(const Duration(milliseconds: 350));
    final g = await drag(tester, const Offset(58, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(window).right, _screen.width);
    expect(calls, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('removing an overlay during exit cancels the pending close', (
    tester,
  ) async {
    await open(tester, const Offset(220, 600));
    final g = await drag(tester, const Offset(55, 0));
    await g.up();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(calls, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('non-iOS uses ordinary drag', (tester) async {
    await open(tester, const Offset(220, 600));
    final g = await drag(tester, const Offset(52, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(calls, 0);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
