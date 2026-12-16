import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _ConfigurableProfileStorage implements SecureStorageService {
  _ConfigurableProfileStorage({
    EmergencyProfile initial = const EmergencyProfile(),
  }) : stored = initial;

  EmergencyProfile stored;
  Object? saveFailure;
  int saveCalls = 0;

  @override
  Future<EmergencyProfile> loadProfile() async => stored;

  @override
  Future<void> saveProfile(EmergencyProfile profile) async {
    saveCalls++;
    if (saveFailure != null) {
      throw saveFailure!;
    }
    stored = profile;
  }
}

void main() {
  group('ProfileController contacts & validation rules', () {
    test(
      'rejects duplicate contact across different phone formats',
      () async {
        final storage = _ConfigurableProfileStorage();
        final controller = ProfileController(storage: storage);
        addTearDown(controller.dispose);

        final firstErr = await controller.addContact(
          name: 'Ana Pérez',
          relationship: 'Madre',
          phone: '0991234567',
        );
        expect(firstErr, isNull);
        expect(controller.profile.contacts, hasLength(1));
        expect(controller.profile.contacts.single.phone, '0991234567');

        final dupHyphen = await controller.addContact(
          name: 'Ana Duplicada',
          relationship: 'Familiar',
          phone: '099-123-4567',
        );
        expect(
          dupHyphen,
          'Este número ya está registrado como contacto de emergencia.',
        );

        final dupParen = await controller.addContact(
          name: 'Ana Otro Formato',
          relationship: 'Familiar',
          phone: '(099) 123.4567',
        );
        expect(
          dupParen,
          'Este número ya está registrado como contacto de emergencia.',
        );

        expect(controller.profile.contacts, hasLength(1));
        expect(storage.saveCalls, 1);
      },
    );

    test('enforces maximum of 5 emergency contacts', () async {
      final storage = _ConfigurableProfileStorage();
      final controller = ProfileController(storage: storage);
      addTearDown(controller.dispose);

      for (int i = 1; i <= 5; i++) {
        final err = await controller.addContact(
          name: 'Contacto $i',
          relationship: '',
          phone: '099123456$i',
        );
        expect(err, isNull);
      }

      expect(controller.profile.contacts, hasLength(5));
      expect(
        controller.profile.contacts.first.relationship,
        'Familiar / Emergencia',
      );

      final sixthErr = await controller.addContact(
        name: 'Contacto 6',
        relationship: 'Amigo',
        phone: '0991234566',
      );
      expect(
        sixthErr,
        'Puedes registrar hasta 5 contactos de emergencia.',
      );
      expect(controller.profile.contacts, hasLength(5));
      expect(storage.saveCalls, 5);
    });

    test('removeContact deletes matching contact and persists changes', () async {
      final storage = _ConfigurableProfileStorage(
        initial: const EmergencyProfile(
          fullName: 'Carlos Ruiz',
          contacts: [
            EmergencyContact(
              id: 'c-1',
              name: 'Laura',
              relationship: 'Hermana',
              phone: '0991111111',
            ),
            EmergencyContact(
              id: 'c-2',
              name: 'Pedro',
              relationship: 'Amigo',
              phone: '0992222222',
            ),
          ],
        ),
      );
      final controller = ProfileController(storage: storage);
      addTearDown(controller.dispose);
      await controller.load();

      final removed = await controller.removeContact('c-1');
      expect(removed, isTrue);
      expect(controller.error, isNull);
      expect(controller.profile.contacts.map((c) => c.id).toList(), ['c-2']);
      expect(storage.stored.contacts.map((c) => c.id).toList(), ['c-2']);
    });
  });

  group('ProfileController medical profile sanitization, clamping & storage errors', () {
    test(
      'sanitizes newlines in medical profile and clamps countdownSeconds to [10, 30]',
      () async {
        final storage = _ConfigurableProfileStorage();
        final controller = ProfileController(storage: storage);
        addTearDown(controller.dispose);

        final savedLow = await controller.updateMedicalProfile(
          fullName: '  María   Gómez  ',
          bloodType: ' A+ ',
          allergies: 'Penicilina\r\nSulfas\n  Mariscos  ',
          medicalNotes: 'Asma leve\nInhalador en mochila\r\n  Seguro #44 ',
          countdownSeconds: 3,
        );
        expect(savedLow, isTrue);
        expect(controller.error, isNull);
        expect(controller.profile.fullName, 'María Gómez');
        expect(controller.profile.bloodType, 'A+');
        expect(controller.profile.allergies, 'Penicilina Sulfas Mariscos');
        expect(
          controller.profile.medicalNotes,
          'Asma leve Inhalador en mochila Seguro #44',
        );
        expect(controller.profile.countdownSeconds, 10);

        final savedHigh = await controller.updateMedicalProfile(
          fullName: 'María Gómez',
          bloodType: 'A+',
          allergies: 'Penicilina',
          medicalNotes: 'Asma leve',
          countdownSeconds: 95,
        );
        expect(savedHigh, isTrue);
        expect(controller.profile.countdownSeconds, 30);

        final savedMid = await controller.updateMedicalProfile(
          fullName: 'María Gómez',
          bloodType: 'A+',
          allergies: 'Penicilina',
          medicalNotes: 'Asma leve',
          countdownSeconds: 22,
        );
        expect(savedMid, isTrue);
        expect(controller.profile.countdownSeconds, 22);
      },
    );

    test(
      'returns false and exposes StorageFailure when saveProfile fails without corrupting state',
      () async {
        final storage = _ConfigurableProfileStorage(
          initial: const EmergencyProfile(
            fullName: 'Original',
            bloodType: 'O+',
            countdownSeconds: 15,
          ),
        );
        final controller = ProfileController(storage: storage);
        addTearDown(controller.dispose);
        await controller.load();

        storage.saveFailure = const StorageFailure('Error al escribir Keystore.');

        final updated = await controller.updateMedicalProfile(
          fullName: 'Nuevo Nombre',
          bloodType: 'B+',
          allergies: 'Ninguna',
          medicalNotes: '',
          countdownSeconds: 20,
        );
        expect(updated, isFalse);
        expect(controller.error, isA<StorageFailure>());
        expect(controller.error?.message, 'Error al escribir Keystore.');
        expect(controller.profile.fullName, 'Original');
        expect(controller.profile.bloodType, 'O+');

        final contactError = await controller.addContact(
          name: 'Luis',
          relationship: 'Padre',
          phone: '0998887766',
        );
        expect(contactError, 'Error al escribir Keystore.');
        expect(controller.profile.contacts, isEmpty);
      },
    );
  });
}
