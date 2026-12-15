import 'dart:async';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:sensors_plus/sensors_plus.dart';

abstract class SensorService {
  Stream<SensorSample> watchSensors();
  bool get gyroscopeAvailable;
}

class DeviceSensorService implements SensorService {
  bool _gyroscopeAvailable = true;

  @override
  bool get gyroscopeAvailable => _gyroscopeAvailable;

  @override
  Stream<SensorSample> watchSensors() {
    late StreamController<SensorSample> controller;
    StreamSubscription<AccelerometerEvent>? accelSub;
    StreamSubscription<GyroscopeEvent>? gyroSub;

    double lastGx = 0.0;
    double lastGy = 0.0;
    double lastGz = 0.0;

    controller = StreamController<SensorSample>.broadcast(
      onListen: () {
        _gyroscopeAvailable = true;

        gyroSub = gyroscopeEventStream(
          samplingPeriod: const Duration(milliseconds: 50),
        ).listen(
          (event) {
            lastGx = event.x;
            lastGy = event.y;
            lastGz = event.z;
          },
          onError: (_) {
            // Si el dispositivo carece de giroscopio, degrada a acelerómetro puro.
            _gyroscopeAvailable = false;
            lastGx = 0.0;
            lastGy = 0.0;
            lastGz = 0.0;
          },
        );

        accelSub = accelerometerEventStream(
          samplingPeriod: const Duration(milliseconds: 50),
        ).listen(
          (event) {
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
            if (!controller.isClosed) {
              controller.addError(const SensorUnavailableFailure());
            }
          },
        );
      },
      onCancel: () async {
        await accelSub?.cancel();
        await gyroSub?.cancel();
      },
    );

    return controller.stream;
  }
}
