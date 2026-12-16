import 'package:crash_sos/services/alert_feedback_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(DeviceAlertFeedbackService.channelName);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('DeviceAlertFeedbackService', () {
    test('invokes MethodChannel methods with expected payloads', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });

      final service = DeviceAlertFeedbackService();
      await service.setKeepScreenOn(true);
      await service.triggerCountdownPulse();
      await service.stopAlertFeedback();
      await service.setKeepScreenOn(false);

      expect(calls.map((c) => c.method).toList(), [
        'setKeepScreenOn',
        'playAlarmPulse',
        'stopAlarm',
        'setKeepScreenOn',
      ]);
      expect(calls[0].arguments, {'enabled': true});
      expect(calls[3].arguments, {'enabled': false});
    });

    test('falls back safely when platform channel is missing', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);

      final service = DeviceAlertFeedbackService();

      await expectLater(service.setKeepScreenOn(true), completes);
      await expectLater(service.triggerCountdownPulse(), completes);
      await expectLater(service.stopAlertFeedback(), completes);
      await expectLater(service.setKeepScreenOn(false), completes);
    });
  });
}
