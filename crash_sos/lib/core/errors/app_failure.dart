/// Jerarquía de errores de dominio/aplicación para mostrar mensajes claros
/// y accionables al usuario sin filtrar detalles internos ni excepciones crudas.
sealed class AppFailure implements Exception {
  const AppFailure(this.message, {this.canRetry = true});

  final String message;
  final bool canRetry;

  @override
  String toString() => message;
}

class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'No se pudo conectar con el servicio externo. Verifica tu conexión a internet e intenta nuevamente.',
  ]);
}

class TimeoutFailure extends NetworkFailure {
  const TimeoutFailure([
    super.message = 'El servicio tardó demasiado en responder. Intenta nuevamente en unos segundos.',
  ]);
}

class ServiceUnavailableFailure extends NetworkFailure {
  const ServiceUnavailableFailure([
    super.message =
        'El servicio público de OpenStreetMap está temporalmente ocupado. Intenta nuevamente en unos segundos.',
  ]);
}

class PermissionDeniedFailure extends AppFailure {
  const PermissionDeniedFailure([
    super.message = 'Se requiere permiso de ubicación para obtener tus coordenadas y buscar hospitales cercanos.',
  ]);
}

class PermissionPermanentlyDeniedFailure extends AppFailure {
  const PermissionPermanentlyDeniedFailure([
    super.message = 'El permiso de ubicación fue denegado permanentemente. Habilítalo desde los ajustes del sistema.',
  ]) : super(canRetry: false);
}

class LocationDisabledFailure extends AppFailure {
  const LocationDisabledFailure([
    super.message = 'El servicio GPS del dispositivo está desactivado. Actívalo para continuar.',
  ]);
}

class SensorUnavailableFailure extends AppFailure {
  const SensorUnavailableFailure([
    super.message = 'Uno o más sensores de movimiento no están disponibles en este dispositivo. Puedes usar el botón SOS manual o el simulador.',
  ]) : super(canRetry: false);
}

class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message) : super(canRetry: false);
}

class StorageFailure extends AppFailure {
  const StorageFailure([
    super.message =
        'No se pudieron guardar los datos localmente de forma segura.',
  ]);
}

class DispatchFailure extends AppFailure {
  const DispatchFailure([
    super.message = 'No se encontró una aplicación compatible en el dispositivo para completar esta acción.',
  ]) : super(canRetry: false);
}
