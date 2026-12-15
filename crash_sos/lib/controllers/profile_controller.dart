import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/services/secure_storage_service.dart';
import 'package:flutter/foundation.dart';

class ProfileController extends ChangeNotifier {
  ProfileController({required this._storage});

  final SecureStorageService _storage;

  EmergencyProfile _profile = const EmergencyProfile();
  bool _isLoading = false;
  bool _isSaving = false;
  AppFailure? _error;
  bool _disposed = false;

  EmergencyProfile get profile => _profile;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  AppFailure? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    _safeNotify();
    try {
      _profile = await _storage.loadProfile();
    } on AppFailure catch (e) {
      _error = e;
    } catch (_) {
      _error = const StorageFailure('Error al leer el perfil seguro.');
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
    final nameError = Validators.validateName(fullName, field: 'Tu nombre');
    if (nameError != null) {
      _error = ValidationFailure(nameError);
      _safeNotify();
      return false;
    }

    final updated = _profile.copyWith(
      fullName: fullName.trim(),
      bloodType: bloodType,
      allergies: allergies.trim(),
      medicalNotes: medicalNotes.trim(),
      countdownSeconds: countdownSeconds.clamp(10, 30),
    );
    return _persist(updated);
  }

  Future<String?> addContact({
    required String name,
    required String relationship,
    required String phone,
  }) async {
    final nameError = Validators.validateName(name, field: 'El nombre del contacto');
    if (nameError != null) return nameError;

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

    final contact = EmergencyContact(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      relationship:
          relationship.trim().isEmpty ? 'Familiar / Emergencia' : relationship.trim(),
      phone: normalizedPhone,
    );

    final updated = _profile.copyWith(
      contacts: [..._profile.contacts, contact],
    );
    final saved = await _persist(updated);
    return saved ? null : (_error?.message ?? 'No se pudo guardar el contacto.');
  }

  Future<bool> removeContact(String id) async {
    final updated = _profile.copyWith(
      contacts: _profile.contacts.where((c) => c.id != id).toList(),
    );
    return _persist(updated);
  }

  Future<bool> _persist(EmergencyProfile updated) async {
    _isSaving = true;
    _error = null;
    _safeNotify();
    try {
      await _storage.saveProfile(updated);
      _profile = updated;
      return true;
    } on AppFailure catch (e) {
      _error = e;
      return false;
    } catch (_) {
      _error = const StorageFailure();
      return false;
    } finally {
      _isSaving = false;
      _safeNotify();
    }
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
