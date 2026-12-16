import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/services/sos_dispatch_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  group('extractPrimaryPhone', () {
    test(
      'extracts and normalizes first phone from OSM multi-number formats',
      () {
        expect(
          extractPrimaryPhone('+593 2 250-1234; +593 2 250-5678'),
          '+59322501234',
        );
        expect(
          extractPrimaryPhone('+593 2 250-1234, +593 2 250-5678'),
          '+59322501234',
        );
        expect(
          extractPrimaryPhone('+593 2 250-1234 / +593 2 250-5678'),
          '+59322501234',
        );
        expect(
          extractPrimaryPhone('+593 2 250-1234 | +593 2 250-5678'),
          '+59322501234',
        );
      },
    );

    test(
      'skips invalid leading segments and accepts short emergency numbers',
      () {
        expect(extractPrimaryPhone('N/A; +593 99 123-4567'), '+593991234567');
        expect(extractPrimaryPhone('911'), '911');
      },
    );

    test('throws DispatchFailure for empty or invalid phone strings', () {
      for (final invalid in [
        '',
        '   ',
        '---',
        '+',
        '+12',
        'sin telefono',
        '; / |',
      ]) {
        expect(
          () => extractPrimaryPhone(invalid),
          throwsA(isA<DispatchFailure>()),
          reason: 'Expected DispatchFailure for "$invalid"',
        );
      }
    });
  });

  group('UrlLauncherSosDispatchService', () {
    test(
      'sendSms encodes spaces with %20 instead of + and normalizes phone',
      () async {
        Uri? launchedUri;
        LaunchMode? launchedMode;

        final service = UrlLauncherSosDispatchService(
          launcher: (url, {mode = LaunchMode.platformDefault}) async {
            launchedUri = url;
            launchedMode = mode;
            return true;
          },
        );

        await service.sendSms(
          phoneNumber: '+593 2 250-1234; +593 2 250-5678',
          message: 'ALERTA SOS necesito ayuda urgente',
        );

        expect(launchedUri, isNotNull);
        expect(launchedUri!.scheme, 'sms');
        expect(launchedUri!.path, '+59322501234');
        expect(
          launchedUri!.query,
          contains('body=ALERTA%20SOS%20necesito%20ayuda%20urgente'),
        );
        expect(launchedUri!.query, isNot(contains('+')));
        expect(launchedMode, LaunchMode.externalApplication);
      },
    );

    test('sendWhatsApp uses primary OSM phone without + prefix', () async {
      Uri? launchedUri;

      final service = UrlLauncherSosDispatchService(
        launcher: (url, {mode = LaunchMode.platformDefault}) async {
          launchedUri = url;
          return true;
        },
      );

      await service.sendWhatsApp(
        phoneNumber: '+593 99 123-4567 / +593 98 765-4321',
        message: 'Emergencia vial',
      );

      expect(launchedUri, isNotNull);
      expect(launchedUri!.scheme, 'https');
      expect(launchedUri!.host, 'wa.me');
      expect(launchedUri!.path, '/593991234567');
      expect(launchedUri!.query, 'text=Emergencia%20vial');
    });

    test(
      'placeCall uses primary OSM phone and rejects invalid phone',
      () async {
        final launchedUris = <Uri>[];

        final service = UrlLauncherSosDispatchService(
          launcher: (url, {mode = LaunchMode.platformDefault}) async {
            launchedUris.add(url);
            return true;
          },
        );

        await service.placeCall('+593 2 250-1234; +593 2 250-5678');
        expect(launchedUris, hasLength(1));
        expect(launchedUris.first.toString(), 'tel:+59322501234');

        await expectLater(
          service.placeCall('   '),
          throwsA(isA<DispatchFailure>()),
        );
        expect(launchedUris, hasLength(1));
      },
    );

    test(
      'openDirections validates coordinates before launching maps',
      () async {
        final launchedUris = <Uri>[];

        final service = UrlLauncherSosDispatchService(
          launcher: (url, {mode = LaunchMode.platformDefault}) async {
            launchedUris.add(url);
            return true;
          },
        );

        await expectLater(
          service.openDirections(latitude: double.nan, longitude: -78.5),
          throwsA(isA<DispatchFailure>()),
        );
        await expectLater(
          service.openDirections(latitude: 95.0, longitude: -78.5),
          throwsA(isA<DispatchFailure>()),
        );
        await expectLater(
          service.openDirections(latitude: -0.18, longitude: 185.0),
          throwsA(isA<DispatchFailure>()),
        );
        await expectLater(
          service.openDirections(latitude: double.infinity, longitude: -78.5),
          throwsA(isA<DispatchFailure>()),
        );
        expect(launchedUris, isEmpty);

        await service.openDirections(
          latitude: -0.180653,
          longitude: -78.467834,
        );
        expect(launchedUris, hasLength(1));
        expect(
          launchedUris.first.toString(),
          'https://www.google.com/maps/dir/?api=1&destination=-0.180653,-78.467834',
        );
      },
    );

    test('converts launchUrl returning false into DispatchFailure', () async {
      final service = UrlLauncherSosDispatchService(
        launcher: (url, {mode = LaunchMode.platformDefault}) async => false,
      );

      await expectLater(
        service.sendSms(phoneNumber: '+593991234567', message: 'SOS'),
        throwsA(isA<DispatchFailure>()),
      );
      await expectLater(
        service.sendWhatsApp(phoneNumber: '+593991234567', message: 'SOS'),
        throwsA(isA<DispatchFailure>()),
      );
      await expectLater(
        service.placeCall('911'),
        throwsA(isA<DispatchFailure>()),
      );
      await expectLater(
        service.openDirections(latitude: -0.18, longitude: -78.46),
        throwsA(isA<DispatchFailure>()),
      );
    });

    test('converts PlatformException, ArgumentError and other errors into DispatchFailure', () async {
      final platformErrorService = UrlLauncherSosDispatchService(
        launcher: (url, {mode = LaunchMode.platformDefault}) async {
          throw PlatformException(
            code: 'ACTIVITY_NOT_FOUND',
            message: 'No app found to handle intent',
          );
        },
      );

      await expectLater(
        platformErrorService.sendSms(
          phoneNumber: '+593991234567',
          message: 'SOS',
        ),
        throwsA(isA<DispatchFailure>()),
      );
      await expectLater(
        platformErrorService.placeCall('911'),
        throwsA(isA<DispatchFailure>()),
      );
      await expectLater(
        platformErrorService.openDirections(latitude: -0.18, longitude: -78.46),
        throwsA(isA<DispatchFailure>()),
      );

      final argErrorService = UrlLauncherSosDispatchService(
        launcher: (url, {mode = LaunchMode.platformDefault}) async {
          throw ArgumentError('Invalid URI');
        },
      );
      await expectLater(
        argErrorService.sendWhatsApp(
          phoneNumber: '+593991234567',
          message: 'SOS',
        ),
        throwsA(isA<DispatchFailure>()),
      );

      final unexpectedErrorService = UrlLauncherSosDispatchService(
        launcher: (url, {mode = LaunchMode.platformDefault}) async {
          throw StateError('Unexpected failure');
        },
      );
      await expectLater(
        unexpectedErrorService.placeCall('+593991234567'),
        throwsA(isA<DispatchFailure>()),
      );
    });
  });
}
