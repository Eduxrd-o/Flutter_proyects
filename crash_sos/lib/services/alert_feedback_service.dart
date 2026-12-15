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
      // Sin canal nativo disponible (Web, Desktop o entorno de tests).
    } on PlatformException {
      // Fallback silencioso para no interrumpir el flujo SOS.
    }
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Sin canal nativo disponible (Web, Desktop o entorno de tests).
    } on PlatformException {
      // Fallback silencioso para no interrumpir el flujo SOS.
    }
  }

  Future<void> _safeHapticFallback() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {
      // Evita fallos en plataformas sin motor háptico.
    }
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
