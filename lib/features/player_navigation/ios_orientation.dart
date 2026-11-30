import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// SystemChrome completing acknowledges the mask, not the scene rotation.
class IosOrientation {
  static const _channel = MethodChannel('pilinara/player/orientation');
  int _generation = 0;
  Timer? _timer;
  AppLifecycleListener? _resume;

  void afterFirstFrame(VoidCallback startup) {
    final generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (generation == _generation) startup();
    });
  }

  Future<void> apply(
    List<DeviceOrientation> orientations, {
    required String reason,
    void Function(String)? log,
  }) async {
    final generation = ++_generation;
    _timer?.cancel();
    _resume?.dispose();
    _resume = null;
    final target = orientations.length == 1 ? orientations.single.name : 'all';

    void trace(String message) {
      if (log == null) return;
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      log(
        '#$generation $reason target=$target '
        'flutter=${view.physicalSize / view.devicePixelRatio} $message',
      );
    }

    Future<void> reconcile({bool allowResume = true}) async {
      if (generation != _generation) return;
      try {
        final result = await _channel.invokeMapMethod<String, dynamic>(
          'reconcile',
          target,
        );
        trace('$result');
        if (generation != _generation ||
            result?['status'] != 'unavailable' ||
            !allowResume) {
          return;
        }
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          _timer = Timer(
            const Duration(milliseconds: 450),
            () => reconcile(allowResume: false),
          );
        } else {
          _resume = AppLifecycleListener(
            onResume: () {
              _resume?.dispose();
              _resume = null;
              unawaited(reconcile(allowResume: false));
            },
          );
        }
      } on PlatformException catch (error) {
        trace('platform error=$error');
      } on MissingPluginException catch (error) {
        trace('bridge unavailable=$error');
      }
    }

    if (log != null) {
      // Enqueue the read before SystemChrome without delaying the user action.
      unawaited(
        _channel
            .invokeMapMethod<String, dynamic>('inspect', target)
            .then<void>(
              (state) => trace('before=$state'),
              onError: (Object error) => trace('inspect error=$error'),
            ),
      );
    }
    trace('requested');
    await SystemChrome.setPreferredOrientations(orientations);
    if (generation == _generation) {
      _timer = Timer(const Duration(milliseconds: 450), reconcile);
    }
  }
}
