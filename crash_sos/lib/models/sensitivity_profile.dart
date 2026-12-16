/// Perfiles de sensibilidad configurables según el contexto de movilidad.
enum SensitivityProfile {
  personalFall(
    id: 'personal_fall',
    label: 'Caída personal',
    description:
        'Alta sensibilidad para caminatas, adultos mayores o trabajo solo.',
    gThreshold: 2.2,
    gyroThresholdRadPerSec: 3.2,
  ),
  bikeMoto(
    id: 'bike_moto',
    label: 'Bici / Moto',
    description:
        'Equilibrado para filtrar vibración del asfalto y detectar caídas.',
    gThreshold: 2.8,
    gyroThresholdRadPerSec: 4.0,
  ),
  car(
    id: 'car',
    label: 'Automóvil',
    description: 'Umbral alto orientado a colisiones vehiculares fuertes.',
    gThreshold: 3.5,
    gyroThresholdRadPerSec: 4.5,
  );

  const SensitivityProfile({
    required this.id,
    required this.label,
    required this.description,
    required this.gThreshold,
    required this.gyroThresholdRadPerSec,
  });

  final String id;
  final String label;
  final String description;
  final double gThreshold;
  final double gyroThresholdRadPerSec;

  static SensitivityProfile fromId(String? id) {
    return SensitivityProfile.values.firstWhere(
      (p) => p.id == id,
      orElse: () => SensitivityProfile.bikeMoto,
    );
  }
}
