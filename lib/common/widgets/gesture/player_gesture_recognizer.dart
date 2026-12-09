import 'package:PiliPlus/common/widgets/gesture/device_kind_scale_gesture_recognizer.dart';
import 'package:flutter/gestures.dart'
    show
        RecognizerCallback,
        GestureRecognizer,
        Offset,
        PointerDeviceKind,
        PointerDownEvent,
        ScaleUpdateDetails,
        computePanSlop;

mixin PlayerGestureMixin on GestureRecognizer {
  bool isPosAllowed = true;

  @override
  T? invokeCallback<T>(
    String name,
    RecognizerCallback<T> callback, {
    String Function()? debugReport,
  }) {
    if (!isPosAllowed) return null;
    return super.invokeCallback(name, callback, debugReport: debugReport);
  }
}

class PlayerScaleGestureRecognizer extends DeviceKindScaleGestureRecognizer
    with PlayerGestureMixin {
  PlayerScaleGestureRecognizer({
    super.debugOwner,
    super.supportedDevices,
    super.allowedButtonsFilter,
    super.dragStartBehavior,
    super.trackpadScrollCausesScale,
    super.trackpadScrollToScaleFactor,
  });

  Offset? _singleTouchDown;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _singleTouchDown =
        pointerCount == 0 && event.kind == PointerDeviceKind.touch
        ? event.localPosition
        : null;
    super.addAllowedPointer(event);
  }

  bool takeCenterSwipeUp(ScaleUpdateDetails details, double width) {
    final start = _singleTouchDown;
    if (start == null ||
        details.pointerCount != 1 ||
        start.dx < width / 3 ||
        start.dx >= 2 * width / 3) {
      return false;
    }
    final delta = details.localFocalPoint - start;
    if (-delta.dy <= computePanSlop(PointerDeviceKind.touch, gestureSettings) ||
        -delta.dy <= 3 * delta.dx.abs()) {
      return false;
    }
    _singleTouchDown = null;
    return true;
  }
}
