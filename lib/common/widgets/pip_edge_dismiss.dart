import 'package:PiliPlus/services/pip_transition_coordinator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

enum PipExitEdge { left, right, bottom }

/// A release starts at the painted frame, even during an implicit resize.
class PipEdgeExit {
  const PipEdgeExit(this.edge, this.from);

  final PipExitEdge edge;
  final Rect from;

  Rect rectAt(Size screen, double progress) {
    const margin = PipWindowMemory.edgeMargin; // Slide the shadow out too.
    final travel = switch (edge) {
      PipExitEdge.left => Offset(-from.right - margin, 0),
      PipExitEdge.right => Offset(screen.width - from.left + margin, 0),
      PipExitEdge.bottom => Offset(0, screen.height - from.top + margin),
    };
    return from.shift(travel * Curves.easeOutCubic.transform(progress));
  }
}

/// Button and drag share one ticker and one terminal callback.
class PipCloseAnimation extends AnimationController {
  PipCloseAnimation({required super.vsync})
    : super(duration: PipTransitionCoordinator.closeFadeDuration);

  PipEdgeExit? _exit;
  bool get sliding => _exit != null;
  late final _buttonOpacity = drive(Tween<double>(begin: 1, end: 0));
  late final _buttonScale = drive(
    Tween<double>(begin: 1, end: 0.85).chain(CurveTween(curve: Curves.easeOut)),
  );
  Animation<double> get opacity =>
      sliding ? kAlwaysCompleteAnimation : _buttonOpacity;
  Animation<double> get scale =>
      sliding ? kAlwaysCompleteAnimation : _buttonScale;
  Rect rectAt(Rect rect, Size screen) => _exit?.rectAt(screen, value) ?? rect;

  void close(VoidCallback onClosed, [PipEdgeExit? exit]) {
    if (!isDismissed) return;
    _exit = exit;
    forward().then((_) => onClosed());
  }
}

/// The existing scale recognizer still owns pan/pinch. Observe raw touch only
/// to retain the down position, detect cancellation and exclude whole pinches.
class PipDragSurface extends StatefulWidget {
  const PipDragSurface({
    super.key,
    required this.screen,
    required this.onEdgeExit,
    required this.onTap,
    required this.onDoubleTap,
    required this.onScaleStart,
    required this.onScaleUpdate,
    required this.onScaleEnd,
    required this.child,
  });

  static const double dismissDistance = 32;
  static const double axisRatio = 1.25;
  final Size screen;
  final ValueChanged<PipEdgeExit> onEdgeExit;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final GestureScaleStartCallback onScaleStart;
  final GestureScaleUpdateCallback onScaleUpdate;
  final GestureScaleEndCallback onScaleEnd;
  final Widget child;

  @override
  State<PipDragSurface> createState() => _PipDragSurfaceState();
}

class _PipDragSurfaceState extends State<PipDragSurface> {
  final _pointers = <int>{};
  final _eligible = <PipExitEdge>{};
  Offset? _down;
  bool _dragging = false;

  Rect get _frame {
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(context).context.findRenderObject();
    return box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  }

  void _start(PointerDownEvent event) {
    _pointers.add(event.pointer);
    _eligible.clear();
    _dragging = false;
    _down = null;
    if (_pointers.length != 1 || event.kind != PointerDeviceKind.touch) return;
    _down = event.position;
    final rect = _frame;
    const margin = PipWindowMemory.edgeMargin;
    if (rect.left <= margin) _eligible.add(PipExitEdge.left);
    if (widget.screen.width - rect.right <= margin) {
      _eligible.add(PipExitEdge.right);
    }
    if (widget.screen.height - rect.bottom <= margin) {
      _eligible.add(PipExitEdge.bottom);
    }
  }

  void _release(PointerUpEvent event) {
    _pointers.remove(event.pointer);
    final down = _down;
    _down = null;
    if (!_dragging || down == null || _eligible.isEmpty) return;
    final delta = event.position - down;
    final dx = delta.dx.abs();
    final dy = delta.dy.abs();
    final PipExitEdge edge;
    if (dx >= PipDragSurface.dismissDistance &&
        dx >= dy * PipDragSurface.axisRatio) {
      edge = delta.dx < 0 ? PipExitEdge.left : PipExitEdge.right;
    } else if (delta.dy >= PipDragSurface.dismissDistance &&
        dy >= dx * PipDragSurface.axisRatio) {
      edge = PipExitEdge.bottom;
    } else {
      return;
    }
    if (_eligible.contains(edge)) widget.onEdgeExit(PipEdgeExit(edge, _frame));
  }

  @override
  Widget build(BuildContext context) {
    final surface = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTap: widget.onDoubleTap,
      onScaleStart: (details) {
        _dragging = true;
        widget.onScaleStart(details);
      },
      onScaleUpdate: widget.onScaleUpdate,
      onScaleEnd: widget.onScaleEnd,
      child: widget.child,
    );
    if (defaultTargetPlatform != TargetPlatform.iOS) return surface;
    return Listener(
      onPointerDown: _start,
      onPointerUp: _release,
      onPointerCancel: (event) {
        _pointers.remove(event.pointer);
        _down = null;
      },
      child: surface,
    );
  }
}
