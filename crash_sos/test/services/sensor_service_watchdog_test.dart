import 'dart:async';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/sensor_sample.dart';
import 'package:crash_sos/services/sensor_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  group('DeviceSensorService watchdog and gyroscope fallback', () {
    test(
      'watchdog emits SensorUnavailableFailure and closes stream when accelerometer never emits',
      () async {
        final accelController = StreamController<AccelerometerEvent>();
        final gyroController = StreamController<GyroscopeEvent>();
        addTearDown(() async {
          if (!accelController.isClosed) await accelController.close();
          if (!gyroController.isClosed) await gyroController.close();
        });

        final service = DeviceSensorService(
          firstSampleTimeout: const Duration(milliseconds: 80),
          accelerometerStreamFactory: () => accelController.stream,
          gyroscopeStreamFactory: () => gyroController.stream,
        );

        final errors = <Object>[];
        final doneCompleter = Completer<void>();

        final sub = service.watchSensors().listen(
          (_) {},
          onError: errors.add,
          onDone: () {
            if (!doneCompleter.isCompleted) doneCompleter.complete();
          },
        );
        addTearDown(sub.cancel);

        await doneCompleter.future.timeout(const Duration(seconds: 2));

        expect(errors, hasLength(1));
        expect(errors.first, isA<SensorUnavailableFailure>());
      },
    );

    test(
      'receiving first accelerometer sample cancels watchdog and streams SensorSample normally',
      () async {
        final accelController = StreamController<AccelerometerEvent>();
        final gyroController = StreamController<GyroscopeEvent>();
        addTearDown(() async {
          if (!accelController.isClosed) await accelController.close();
          if (!gyroController.isClosed) await gyroController.close();
        });

        final service = DeviceSensorService(
          firstSampleTimeout: const Duration(milliseconds: 80),
          accelerometerStreamFactory: () => accelController.stream,
          gyroscopeStreamFactory: () => gyroController.stream,
        );

        final samples = <SensorSample>[];
        final errors = <Object>[];

        final sub = service.watchSensors().listen(
          samples.add,
          onError: errors.add,
        );

        gyroController.add(GyroscopeEvent(0.4, -0.2, 0.1, DateTime.now()));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        accelController.add(
          AccelerometerEvent(1.0, 2.0, 9.8, DateTime.now()),
        );

        // Espera más allá del timeout del watchdog para comprobar que fue cancelado.
        await Future<void>.delayed(const Duration(milliseconds: 140));

        expect(errors, isEmpty);
        expect(samples, hasLength(1));
        expect(samples.first.ax, 1.0);
        expect(samples.first.ay, 2.0);
        expect(samples.first.az, 9.8);
        expect(samples.first.gx, closeTo(0.4, 0.0001));
        expect(samples.first.gy, closeTo(-0.2, 0.0001));
        expect(samples.first.gz, closeTo(0.1, 0.0001));
        expect(service.gyroscopeAvailable, isTrue);

        await sub.cancel();
      },
    );

    test(
      'gyroscope error sets gyroscopeAvailable to false, invokes callback and continues accelerometer stream',
      () async {
        final accelController = StreamController<AccelerometerEvent>();
        final gyroController = StreamController<GyroscopeEvent>();
        addTearDown(() async {
          if (!accelController.isClosed) await accelController.close();
          if (!gyroController.isClosed) await gyroController.close();
        });

        int fallbackCalls = 0;
        final availabilityUpdates = <bool>[];
        final service = DeviceSensorService(
          firstSampleTimeout: const Duration(milliseconds: 200),
          accelerometerStreamFactory: () => accelController.stream,
          gyroscopeStreamFactory: () => gyroController.stream,
          onGyroscopeFallback: () => fallbackCalls++,
        );
        service.gyroscopeAvailability.addListener(() {
          availabilityUpdates.add(service.gyroscopeAvailability.value);
        });

        final samples = <SensorSample>[];
        final errors = <Object>[];

        final sub = service.watchSensors().listen(
          samples.add,
          onError: errors.add,
        );

        // El giroscopio falla antes o durante la escucha.
        gyroController.addError(StateError('No gyroscope hardware'));
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(service.gyroscopeAvailable, isFalse);
        expect(fallbackCalls, 1);
        expect(availabilityUpdates, contains(false));

        // El acelerómetro sigue emitiendo con componentes giroscópicos en 0.
        accelController.add(
          AccelerometerEvent(0.0, 0.0, 9.8, DateTime.now()),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(errors, isEmpty);
        expect(samples, hasLength(1));
        expect(samples.first.gx, 0.0);
        expect(samples.first.gy, 0.0);
        expect(samples.first.gz, 0.0);

        await sub.cancel();
      },
    );

    test(
      'accelerometer onDone emits SensorUnavailableFailure and closes stream cleanly',
      () async {
        final accelController = StreamController<AccelerometerEvent>();
        final gyroController = StreamController<GyroscopeEvent>();
        addTearDown(() async {
          if (!gyroController.isClosed) await gyroController.close();
        });

        final service = DeviceSensorService(
          firstSampleTimeout: const Duration(seconds: 2),
          accelerometerStreamFactory: () => accelController.stream,
          gyroscopeStreamFactory: () => gyroController.stream,
        );

        final errors = <Object>[];
        final doneCompleter = Completer<void>();

        final sub = service.watchSensors().listen(
          (_) {},
          onError: errors.add,
          onDone: () {
            if (!doneCompleter.isCompleted) doneCompleter.complete();
          },
        );
        addTearDown(sub.cancel);

        await accelController.close();
        await doneCompleter.future.timeout(const Duration(seconds: 2));

        expect(errors, hasLength(1));
        expect(errors.first, isA<SensorUnavailableFailure>());
      },
    );
  });
}
