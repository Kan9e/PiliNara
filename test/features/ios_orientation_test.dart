import 'package:PiliPlus/features/player_navigation/ios_orientation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('pilinara/player/orientation');
  const settle = Duration(milliseconds: 500);
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late IosOrientation requests;
  late List<String> targets;
  late List<String> system;

  setUp(() {
    requests = IosOrientation();
    targets = [];
    system = [];
    messenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          system.add((call.arguments as List).join(','));
        }
        return null;
      })
      ..setMockMethodCallHandler(channel, (call) async {
        targets.add(call.arguments as String);
        return {'status': 'observed'};
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(SystemChannels.platform, null)
      ..setMockMethodCallHandler(channel, null);
  });

  testWidgets('startup waits for first frame and preserves a newer request', (
    tester,
  ) async {
    void startup() => requests.apply(const [.portraitUp], reason: 'startup');
    requests.afterFirstFrame(startup);
    expect(system, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(settle);
    expect(targets, ['portraitUp']);

    requests.afterFirstFrame(startup);
    await requests.apply(const [.landscapeRight], reason: 'fullscreen');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(settle);
    expect(targets, ['portraitUp', 'landscapeRight']);
  });

  testWidgets(
    'same target is checked again and an early exit supersedes entry',
    (tester) async {
      for (var i = 0; i < 2; i++) {
        await requests.apply(const [.landscapeRight], reason: 'fullscreen');
        await tester.pump(settle);
      }
      await requests.apply(const [.landscapeRight], reason: 'fullscreen');
      await requests.apply(const [.portraitUp], reason: 'exit');
      await tester.pump(settle);
      expect(targets, ['landscapeRight', 'landscapeRight', 'portraitUp']);
    },
  );

  testWidgets(
    'an unattached window retries once on resume using the latest intent',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      messenger.setMockMethodCallHandler(channel, (call) async {
        targets.add(call.arguments as String);
        return {'status': 'unavailable'};
      });
      await requests.apply(const [.portraitUp], reason: 'startup');
      await tester.pump(settle);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(settle);
      await tester.pump(settle);
      expect(targets, ['portraitUp', 'portraitUp']);
    },
  );

  testWidgets('unrestricted layout keeps every orientation', (tester) async {
    await requests.apply(
      DeviceOrientation.values,
      reason: 'horizontalScreen=true',
    );
    await tester.pump(settle);
    expect(targets, ['all']);
    expect(system.single, DeviceOrientation.values.join(','));
  });
}
