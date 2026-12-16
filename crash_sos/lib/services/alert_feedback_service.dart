import 'package:flutter/services.dart';

abstract class AlertFeedbackService {
  Future<void> triggerCountdownPulse();
  Future<void> stopAlertFeedback();
  Future<void> setKeepScreenOn(bool enabled);
}

class DeviceAlertFeedbackService implements AlertFeedbackService {
  DeviceAlertFeedbackService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'crash_sos/alert_feedback';

  final MethodChannel _channel;

  @override
  Future<void> triggerCountdownPulse() async {
    try {
      await _channel.invokeMethod<void>('playAlarmPulse');
    } on MissingPluginException {
      await _safeHapticFallback();
    } on PlatformException {
      await _safeHapticFallback();
    }
  }

  @override
  Future<void> stopAlertFeedback() async {
    try {
      await _channel.invokeMethod<void>('stopAlarm');
    } on MissingPluginException {
      // Canal nativo no disponible fuera de Android.
    } on PlatformException {
      // No interrumpir flujo SOS.
    }
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Canal nativo no disponible fuera de Android.
    } on PlatformException {
      // No interrumpir flujo SOS.
    }
  }

  Future<void> _safeHapticFallback() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }
}

class NoOpAlertFeedbackService implements AlertFeedbackService {
  const NoOpAlertFeedbackService();

  @override
  Future<void> triggerCountdownPulse() async {}

  @override
  Future<void> stopAlertFeedback() async {}

  @override
  Future<void> setKeepScreenOn(bool enabled) async {}
}
