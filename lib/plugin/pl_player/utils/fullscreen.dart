import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:PiliPlus/features/player_navigation/ios_orientation.dart';
import 'package:PiliPlus/utils/desktop/window_controller.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/json_file_handler.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart'
    show SystemChrome, SystemUiOverlay, DeviceOrientation;
import 'package:get/get.dart' show Get, GetNavigation;

bool _isDesktopFullScreen = false;

void enterDesktopFullScreen({bool inAppFullScreen = false}) {
  if (!inAppFullScreen && !_isDesktopFullScreen) {
    WindowController.instance.window?.isFullScreen = _isDesktopFullScreen =
        true;
  }
}

void exitDesktopFullScreen() {
  if (_isDesktopFullScreen) {
    WindowController.instance.window?.isFullScreen = _isDesktopFullScreen =
        false;
  }
}

final iosOrientation = IosOrientation();

void _recordOrientation(String message) {
  final line = jsonEncode({
    'dateTime': DateTime.now().toIso8601String(),
    'error': '[Orientation] route=${Get.currentRoute} $message',
  });
  unawaited(
    JsonFileHandler.add((file) => file.writeString('$line\n'))
        .then<void>((_) {}, onError: (Object _) {}),
  );
}

void logOrientationDecision(String message) {
  if (Platform.isIOS && Pref.enableLog) _recordOrientation(message);
}

List<DeviceOrientation>? _lastOrientation;
Future<void>? _setPreferredOrientations(
  List<DeviceOrientation> orientations,
  String reason,
) {
  if (DeviceUtils.isChromeOS) return null;

  if (Platform.isIOS) {
    return iosOrientation.apply(
      orientations,
      reason: reason,
      log: Pref.enableLog ? _recordOrientation : null,
    );
  }
  if (_lastOrientation == orientations) {
    return null;
  }
  _lastOrientation = orientations;
  return SystemChrome.setPreferredOrientations(orientations);
}

Future<void>? portraitUpMode({String reason = 'orientation'}) {
  return _setPreferredOrientations(const [.portraitUp], reason);
}

Future<void>? portraitDownMode({String reason = 'orientation'}) {
  return _setPreferredOrientations(const [.portraitDown], reason);
}

Future<void>? landscapeLeftMode({String reason = 'orientation'}) {
  return _setPreferredOrientations(const [.landscapeLeft], reason);
}

Future<void>? landscapeRightMode({String reason = 'orientation'}) {
  return _setPreferredOrientations(const [.landscapeRight], reason);
}

Future<void>? fullMode({String reason = 'orientation'}) {
  return _setPreferredOrientations(
    const [.portraitUp, .portraitDown, .landscapeLeft, .landscapeRight],
    reason,
  );
}

bool _showSystemBar = true;
bool get showSystemBar_ => _showSystemBar;
Future<void>? hideSystemBar() {
  if (!_showSystemBar) {
    return null;
  }
  _showSystemBar = false;
  return SystemChrome.setEnabledSystemUIMode(.immersiveSticky);
}

//退出全屏显示
Future<void>? showSystemBar() {
  if (_showSystemBar) {
    return null;
  }
  _showSystemBar = true;
  return SystemChrome.setEnabledSystemUIMode(
    Platform.isAndroid && DeviceUtils.sdkInt < 29 ? .manual : .edgeToEdge,
    overlays: SystemUiOverlay.values,
  );
}
