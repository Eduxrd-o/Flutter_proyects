/// Validadores puros para formularios de perfil médico y contactos SOS.
class Validators {
  const Validators._();

  static final RegExp _phoneRegex = RegExp(r'^\+?[0-9\s\-\(\)]{7,18}$');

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

  static String? validateName(String? value, {String field = 'El nombre'}) {
    final cleaned = value?.trim() ?? '';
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
    if (!_phoneRegex.hasMatch(cleaned)) {
      return 'Ingresa un teléfono válido (7 a 15 dígitos, opcional prefijo +).';
    }
    final digitsOnly = normalizePhone(cleaned).replaceAll('+', '');
    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      return 'El teléfono debe contener entre 7 y 15 dígitos.';
    }
    return null;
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
