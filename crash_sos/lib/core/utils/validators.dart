/// Validadores puros para formularios de perfil médico y contactos SOS.
class Validators {
  const Validators._();

  static final RegExp _phoneAllowedCharsRegex =
      RegExp(r'^\+?[0-9 \-\.\(\)]+$');

  static const int maxPhoneFormattedLength = 32;
  static const int maxRelationshipLength = 40;
  static const int maxAllergiesLength = 140;
  static const int maxMedicalNotesLength = 180;

  static const List<String> validBloodTypes = [
    'No especificado',
    'O+',
    'O-',
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
  ];

  /// Elimina saltos de línea y colapsa espacios repetidos en una sola línea.
  static String sanitizeSingleLine(String value) {
    return value
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String? validateName(String? value, {String field = 'El nombre'}) {
    final raw = value ?? '';
    if (raw.contains('\n') || raw.contains('\r')) {
      return '$field debe escribirse en una sola línea.';
    }
    final cleaned = raw.trim();
    if (cleaned.isEmpty) {
      return '$field es obligatorio.';
    }
    if (cleaned.length < 2) {
      return '$field debe tener al menos 2 caracteres.';
    }
    if (cleaned.length > 60) {
      return '$field no puede superar 60 caracteres.';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final cleaned = value?.trim() ?? '';
    if (cleaned.isEmpty) {
      return 'El número de teléfono es obligatorio.';
    }
    if (cleaned.length > maxPhoneFormattedLength) {
      return 'El teléfono no puede superar $maxPhoneFormattedLength caracteres.';
    }
    if (!_phoneAllowedCharsRegex.hasMatch(cleaned) ||
        !_hasBalancedParentheses(cleaned)) {
      return 'Ingresa un teléfono válido (7 a 15 dígitos, opcional prefijo +).';
    }
    final digitsOnly = normalizePhone(cleaned).replaceAll('+', '');
    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      return 'Ingresa un teléfono válido (7 a 15 dígitos, opcional prefijo +).';
    }
    return null;
  }

  static String? validateBloodType(String? value) {
    final cleaned = value?.trim() ?? '';
    if (!validBloodTypes.contains(cleaned)) {
      return 'Selecciona un tipo de sangre válido.';
    }
    return null;
  }

  static String? validateRelationship(String? value) {
    final raw = value ?? '';
    if (raw.contains('\n') || raw.contains('\r')) {
      return 'El parentesco debe escribirse en una sola línea.';
    }
    final cleaned = raw.trim();
    if (cleaned.length > maxRelationshipLength) {
      return 'El parentesco no puede superar $maxRelationshipLength caracteres.';
    }
    return null;
  }

  static String? validateOptionalMedicalText(
    String? value, {
    required int maxLength,
    required String fieldLabel,
  }) {
    final cleaned = value?.trim() ?? '';
    if (cleaned.length > maxLength) {
      return '$fieldLabel no puede superar $maxLength caracteres.';
    }
    return null;
  }

  static bool _hasBalancedParentheses(String value) {
    var depth = 0;
    for (var i = 0; i < value.length; i++) {
      final unit = value.codeUnitAt(i);
      if (unit == 0x28) {
        depth++;
        if (depth > 1) return false;
      } else if (unit == 0x29) {
        depth--;
        if (depth < 0) return false;
      }
    }
    return depth == 0;
  }

  static String normalizePhone(String raw) {
    final trimmed = raw.trim();
    final hasPlus = trimmed.startsWith('+');
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    return hasPlus ? '+$digits' : digits;
  }

  /// Enmascara un número telefónico para evitar exposición de PII en logs/UI.
  static String maskPhone(String phone) {
    final normalized = normalizePhone(phone);
    if (normalized.length <= 4) return '****';
    final visible = normalized.substring(normalized.length - 4);
    return '${'*' * (normalized.length - 4)}$visible';
  }
}
