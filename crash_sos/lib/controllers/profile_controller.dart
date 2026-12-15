import 'dart:async';

import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:flutter/foundation.dart';

class ProfileController extends ChangeNotifier {
  ProfileController({required this._storage});

  final SecureStorageService _storage;

  EmergencyProfile _profile = const EmergencyProfile();
  bool _isLoading = false;
  int _activeSaves = 0;
  int _mutationVersion = 0;
  Future<void> _persistChain = Future<void>.value();
  AppFailure? _error;
  bool _disposed = false;

  EmergencyProfile get profile => _profile;
  bool get isLoading => _isLoading;
  bool get isSaving => _activeSaves > 0;
  AppFailure? get error => _error;

  Future<void> load() async {
    final versionAtStart = _mutationVersion;
    _isLoading = true;
    _error = null;
    _safeNotify();
    try {
      final loaded = await _storage.loadProfile();
      if (_disposed) return;
      if (_mutationVersion == versionAtStart) {
        _profile = loaded;
      }
    } on AppFailure catch (e) {
      if (_disposed) return;
      if (_mutationVersion == versionAtStart) {
        _error = e;
      }
    } catch (_) {
      if (_disposed) return;
      if (_mutationVersion == versionAtStart) {
        _error = const StorageFailure('Error al leer el perfil seguro.');
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<bool> updateMedicalProfile({
    required String fullName,
    required String bloodType,
    required String allergies,
    required String medicalNotes,
    required int countdownSeconds,
  }) async {
    final validationError =
        Validators.validateName(fullName, field: 'Tu nombre') ??
            Validators.validateBloodType(bloodType) ??
            Validators.validateOptionalMedicalText(
              allergies,
              maxLength: Validators.maxAllergiesLength,
              fieldLabel: 'Las alergias',
            ) ??
            Validators.validateOptionalMedicalText(
              medicalNotes,
              maxLength: Validators.maxMedicalNotesLength,
              fieldLabel: 'Las notas médicas',
            );
    if (validationError != null) {
      _error = ValidationFailure(validationError);
      _safeNotify();
      return false;
    }

    final sanitizedName = Validators.sanitizeSingleLine(fullName);
    final sanitizedBloodType = bloodType.trim();
    final sanitizedAllergies = Validators.sanitizeSingleLine(allergies);
    final sanitizedNotes = Validators.sanitizeSingleLine(medicalNotes);
    final clampedCountdown = countdownSeconds.clamp(10, 30);

    return _persist(
      (current) => current.copyWith(
        fullName: sanitizedName,
        bloodType: sanitizedBloodType,
        allergies: sanitizedAllergies,
        medicalNotes: sanitizedNotes,
        countdownSeconds: clampedCountdown,
      ),
    );
  }

  Future<bool> updateSensitivityProfile(SensitivityProfile sensitivity) {
    return _persist(
      (current) => current.copyWith(preferredSensitivity: sensitivity),
    );
  }

  Future<String?> addContact({
    required String name,
    required String relationship,
    required String phone,
  }) async {
    final nameError =
        Validators.validateName(name, field: 'El nombre del contacto');
    if (nameError != null) return nameError;

    final relationshipError = Validators.validateRelationship(relationship);
    if (relationshipError != null) return relationshipError;

    final phoneError = Validators.validatePhone(phone);
    if (phoneError != null) return phoneError;

    final normalizedPhone = Validators.normalizePhone(phone);
    final isDuplicate = _profile.contacts.any(
      (c) => Validators.normalizePhone(c.phone) == normalizedPhone,
    );
    if (isDuplicate) {
      return 'Este número ya está registrado como contacto de emergencia.';
    }

    if (_profile.contacts.length >= 5) {
      return 'Puedes registrar hasta 5 contactos de emergencia.';
    }

    final sanitizedRelationship = Validators.sanitizeSingleLine(relationship);
    final contact = EmergencyContact(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: Validators.sanitizeSingleLine(name),
      relationship: sanitizedRelationship.isEmpty
          ? 'Familiar / Emergencia'
          : sanitizedRelationship,
      phone: normalizedPhone,
    );

    String? validationFailure;
    final saved = await _persist((current) {
      final dup = current.contacts.any(
        (c) => Validators.normalizePhone(c.phone) == normalizedPhone,
      );
      if (dup) {
        validationFailure =
            'Este número ya está registrado como contacto de emergencia.';
        throw ValidationFailure(validationFailure!);
      }
      if (current.contacts.length >= 5) {
        validationFailure =
            'Puedes registrar hasta 5 contactos de emergencia.';
        throw ValidationFailure(validationFailure!);
      }
      return current.copyWith(
        contacts: [...current.contacts, contact],
      );
    });
    return saved
        ? null
        : (validationFailure ?? _error?.message ?? 'No se pudo guardar el contacto.');
  }

  Future<bool> removeContact(String id) async {
    return _persist(
      (current) => current.copyWith(
        contacts: current.contacts.where((c) => c.id != id).toList(),
      ),
    );
  }

  Future<bool> _persist(
    EmergencyProfile Function(EmergencyProfile current) transform,
  ) {
    final completer = Completer<bool>();
    _activeSaves++;
    _error = null;
    _safeNotify();

    _persistChain = _persistChain.then((_) async {
      try {
        final updated = transform(_profile);
        await _storage.saveProfile(updated);
        _mutationVersion++;
        _profile = updated;
        if (!completer.isCompleted) completer.complete(true);
      } on AppFailure catch (e) {
        _error = e;
        if (!completer.isCompleted) completer.complete(false);
      } catch (_) {
        _error = const StorageFailure();
        if (!completer.isCompleted) completer.complete(false);
      } finally {
        _activeSaves--;
        _safeNotify();
      }
    });

    return completer.future;
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
