import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/models/sensitivity_profile.dart';

class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phone,
  });

  final String id;
  final String name;
  final String relationship;
  final String phone;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relationship': relationship,
        'phone': phone,
      };

  factory EmergencyContact.fromJson(Map<Object?, Object?> rawJson) {
    final json = Map<String, dynamic>.from(rawJson);
    return EmergencyContact(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      relationship: (json['relationship'] as String?) ?? 'Contacto',
      phone: (json['phone'] as String?) ?? '',
    );
  }
}

class EmergencyProfile {
  const EmergencyProfile({
    this.fullName = '',
    this.bloodType = 'No especificado',
    this.allergies = '',
    this.medicalNotes = '',
    this.countdownSeconds = 15,
    this.contacts = const [],
    this.preferredSensitivity = SensitivityProfile.car,
  });

  final String fullName;
  final String bloodType;
  final String allergies;
  final String medicalNotes;
  final int countdownSeconds;
  final List<EmergencyContact> contacts;
  final SensitivityProfile preferredSensitivity;

  bool get hasContacts => contacts.isNotEmpty;
  EmergencyContact? get primaryContact =>
      contacts.isNotEmpty ? contacts.first : null;

  EmergencyProfile copyWith({
    String? fullName,
    String? bloodType,
    String? allergies,
    String? medicalNotes,
    int? countdownSeconds,
    List<EmergencyContact>? contacts,
    SensitivityProfile? preferredSensitivity,
  }) {
    return EmergencyProfile(
      fullName: fullName ?? this.fullName,
      bloodType: bloodType ?? this.bloodType,
      allergies: allergies ?? this.allergies,
      medicalNotes: medicalNotes ?? this.medicalNotes,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      contacts: contacts != null
          ? List<EmergencyContact>.unmodifiable(contacts)
          : this.contacts,
      preferredSensitivity: preferredSensitivity ?? this.preferredSensitivity,
    );
  }

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'bloodType': bloodType,
        'allergies': allergies,
        'medicalNotes': medicalNotes,
        'countdownSeconds': countdownSeconds,
        'contacts': contacts.map((c) => c.toJson()).toList(),
        'preferredSensitivity': preferredSensitivity.id,
      };

  factory EmergencyProfile.fromJson(Map<Object?, Object?> rawJson) {
    final json = Map<String, dynamic>.from(rawJson);
    final rawContacts = json['contacts'];
    final parsedContacts = <EmergencyContact>[];
    if (rawContacts is List) {
      for (final item in rawContacts) {
        if (item is Map) {
          parsedContacts.add(EmergencyContact.fromJson(item));
        }
      }
    }
    final rawCountdown = (json['countdownSeconds'] as num?)?.toInt() ?? 15;
    final rawSensitivity = json['preferredSensitivity'] as String?;
    final sensitivity = rawSensitivity == null
        ? SensitivityProfile.car
        : SensitivityProfile.values.firstWhere(
            (p) => p.id == rawSensitivity,
            orElse: () => SensitivityProfile.car,
          );
    final rawBloodType = (json['bloodType'] as String?)?.trim() ?? '';
    final bloodType = Validators.validBloodTypes.contains(rawBloodType)
        ? rawBloodType
        : 'No especificado';
    return EmergencyProfile(
      fullName: (json['fullName'] as String?) ?? '',
      bloodType: bloodType,
      allergies: (json['allergies'] as String?) ?? '',
      medicalNotes: (json['medicalNotes'] as String?) ?? '',
      countdownSeconds: rawCountdown.clamp(10, 30),
      contacts: List<EmergencyContact>.unmodifiable(parsedContacts),
      preferredSensitivity: sensitivity,
    );
  }
}
