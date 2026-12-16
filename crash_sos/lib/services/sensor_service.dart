import 'dart:async';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

abstract class SensorService {
  Stream<SensorSample> watchSensors();
  bool get gyroscopeAvailable;
  ValueListenable<bool>? get gyroscopeAvailability;
}

class DeviceSensorService implements SensorService {
  DeviceSensorService({
    this.firstSampleTimeout = const Duration(seconds: 3),
    this.accelerometerStreamFactory,
    this.gyroscopeStreamFactory,
    this.onGyroscopeFallback,
  });

  final Duration firstSampleTimeout;
  final Stream<AccelerometerEvent> Function()? accelerometerStreamFactory;
  final Stream<GyroscopeEvent> Function()? gyroscopeStreamFactory;
  final VoidCallback? onGyroscopeFallback;

  final ValueNotifier<bool> _gyroscopeAvailableNotifier = ValueNotifier<bool>(
    true,
  );

  @override
  bool get gyroscopeAvailable => _gyroscopeAvailableNotifier.value;

  @override
  ValueListenable<bool> get gyroscopeAvailability =>
      _gyroscopeAvailableNotifier;

  void _markGyroscopeUnavailable() {
    if (_gyroscopeAvailableNotifier.value) {
      _gyroscopeAvailableNotifier.value = false;
      onGyroscopeFallback?.call();
    }
  }

  @override
  Stream<SensorSample> watchSensors() {
    late StreamController<SensorSample> controller;
    StreamSubscription<AccelerometerEvent>? accelSub;
    StreamSubscription<GyroscopeEvent>? gyroSub;
    Timer? watchdog;
    bool receivedFirstAccelSample = false;
    bool isCleaningUp = false;

    double lastGx = 0.0;
    double lastGy = 0.0;
    double lastGz = 0.0;

    Future<void> awaitCancelSafely(Future<void>? cancelFuture) async {
      if (cancelFuture == null) return;
      try {
        await cancelFuture.timeout(
          const Duration(seconds: 2),
          onTimeout: () {},
        );
      } catch (_) {
        // Ignora errores de cancelación de canales nativos de sensores.
      }
    }

    Future<void> cleanup({bool closeController = false}) async {
      if (isCleaningUp) return;
      isCleaningUp = true;
      watchdog?.cancel();
      watchdog = null;
      final aFuture = accelSub?.cancel();
      final gFuture = gyroSub?.cancel();
      accelSub = null;
      gyroSub = null;
      await Future.wait([
        awaitCancelSafely(aFuture),
        awaitCancelSafely(gFuture),
      ]);
      if (closeController && !controller.isClosed) {
        try {
          await controller.close().timeout(
            const Duration(seconds: 1),
            onTimeout: () {},
          );
        } catch (_) {
          // Evita bloqueos si el controlador ya estaba cerrándose.
        }
      }
    }

    void failAndClose([AppFailure failure = const SensorUnavailableFailure()]) {
      watchdog?.cancel();
      watchdog = null;
      if (!controller.isClosed) {
        controller.addError(failure);
      }
      unawaited(cleanup(closeController: true));
    }

    controller = StreamController<SensorSample>.broadcast(
      onListen: () {
        isCleaningUp = false;
        receivedFirstAccelSample = false;
        _gyroscopeAvailableNotifier.value = true;

        watchdog?.cancel();
        watchdog = Timer(firstSampleTimeout, () {
          if (!receivedFirstAccelSample && !isCleaningUp) {
            failAndClose(
              const SensorUnavailableFailure(
                'El acelerómetro no respondió a tiempo en este dispositivo. Puedes usar el botón SOS manual o el simulador.',
              ),
            );
          }
        });

        try {
          final gyroStream = gyroscopeStreamFactory != null
              ? gyroscopeStreamFactory!()
              : gyroscopeEventStream(
                  samplingPeriod: const Duration(milliseconds: 50),
                );
          gyroSub = gyroStream.listen(
            (event) {
              lastGx = event.x;
              lastGy = event.y;
              lastGz = event.z;
            },
            onError: (_) {
              // Si el dispositivo carece de giroscopio, degrada a acelerómetro puro.
              lastGx = 0.0;
              lastGy = 0.0;
              lastGz = 0.0;
              _markGyroscopeUnavailable();
            },
          );
        } catch (_) {
          lastGx = 0.0;
          lastGy = 0.0;
          lastGz = 0.0;
          _markGyroscopeUnavailable();
        }

        try {
          final accelStream = accelerometerStreamFactory != null
              ? accelerometerStreamFactory!()
              : accelerometerEventStream(
                  samplingPeriod: const Duration(milliseconds: 50),
                );
          accelSub = accelStream.listen(
            (event) {
              if (!receivedFirstAccelSample) {
                receivedFirstAccelSample = true;
                watchdog?.cancel();
                watchdog = null;
              }
              if (!controller.isClosed) {
                controller.add(
                  SensorSample(
                    ax: event.x,
                    ay: event.y,
                    az: event.z,
                    gx: lastGx,
                    gy: lastGy,
                    gz: lastGz,
                    timestamp: DateTime.now(),
                  ),
                );
              }
            },
            onError: (_) {
              failAndClose();
            },
            onDone: () {
              if (!isCleaningUp && !controller.isClosed) {
                failAndClose(
                  receivedFirstAccelSample
                      ? const SensorUnavailableFailure(
                          'El acelerómetro dejó de emitir lecturas inesperadamente. Reactiva el escudo para continuar.',
                        )
                      : const SensorUnavailableFailure(),
                );
              }
            },
            cancelOnError: true,
          );
        } catch (_) {
          failAndClose();
        }
      },
      onCancel: () async {
        await cleanup(closeController: true);
      },
    );

    return controller.stream;
  }
}
