class SensorSnapshot {
  const SensorSnapshot({
    this.rawAccelX = 0,
    this.rawAccelY = 0,
    this.rawAccelZ = 9.8,
    this.tiltX = 0,
    this.tiltY = 0,
    this.gyroX = 0,
    this.gyroY = 0,
    this.gyroZ = 0,
    this.gyroMagnitude = 0,
    this.magX = 0,
    this.magY = 0,
    this.magZ = 0,
    this.magneticAngleRad = 0,
    this.magneticHeadingDeg = 0,
    this.magneticStrength = 0,
    this.hasAccelerometer = false,
    this.hasGyroscope = false,
    this.hasMagnetometer = false,
  });

  final double rawAccelX;
  final double rawAccelY;
  final double rawAccelZ;

  /// Inclinacion calibrada y filtrada en rango [-1.0, 1.0].
  /// +X mueve a la derecha, +Y mueve hacia abajo en pantalla.
  final double tiltX;
  final double tiltY;

  final double gyroX;
  final double gyroY;
  final double gyroZ;

  /// Velocidad angular total en rad/s (para detectar el Pulso EMP).
  final double gyroMagnitude;

  final double magX;
  final double magY;
  final double magZ;

  /// Angulo relativo calibrado del magnetometro en radianes (-pi a pi).
  final double magneticAngleRad;

  /// Rumbo relativo en grados [0, 360).
  final double magneticHeadingDeg;

  /// Intensidad del campo magnetico en microteslas (uT).
  final double magneticStrength;

  final bool hasAccelerometer;
  final bool hasGyroscope;
  final bool hasMagnetometer;

  SensorSnapshot copyWith({
    double? rawAccelX,
    double? rawAccelY,
    double? rawAccelZ,
    double? tiltX,
    double? tiltY,
    double? gyroX,
    double? gyroY,
    double? gyroZ,
    double? gyroMagnitude,
    double? magX,
    double? magY,
    double? magZ,
    double? magneticAngleRad,
    double? magneticHeadingDeg,
    double? magneticStrength,
    bool? hasAccelerometer,
    bool? hasGyroscope,
    bool? hasMagnetometer,
  }) {
    return SensorSnapshot(
      rawAccelX: rawAccelX ?? this.rawAccelX,
      rawAccelY: rawAccelY ?? this.rawAccelY,
      rawAccelZ: rawAccelZ ?? this.rawAccelZ,
      tiltX: tiltX ?? this.tiltX,
      tiltY: tiltY ?? this.tiltY,
      gyroX: gyroX ?? this.gyroX,
      gyroY: gyroY ?? this.gyroY,
      gyroZ: gyroZ ?? this.gyroZ,
      gyroMagnitude: gyroMagnitude ?? this.gyroMagnitude,
      magX: magX ?? this.magX,
      magY: magY ?? this.magY,
      magZ: magZ ?? this.magZ,
      magneticAngleRad: magneticAngleRad ?? this.magneticAngleRad,
      magneticHeadingDeg: magneticHeadingDeg ?? this.magneticHeadingDeg,
      magneticStrength: magneticStrength ?? this.magneticStrength,
      hasAccelerometer: hasAccelerometer ?? this.hasAccelerometer,
      hasGyroscope: hasGyroscope ?? this.hasGyroscope,
      hasMagnetometer: hasMagnetometer ?? this.hasMagnetometer,
    );
  }
}
