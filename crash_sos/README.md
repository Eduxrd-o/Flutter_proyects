# Crash SOS || `SEMANA 11 - CLASE 21 (10|12|2026)`

Aplicación móvil multi-sensor en **Flutter y Dart** para detectar impactos, colisiones y caídas severas mediante acelerómetro, giroscopio y GPS. Incluye verificación post-impacto, cuenta regresiva con alarma nativa, ficha médica ICE y búsqueda de centros de salud con **OpenStreetMap**.

### Entregables del Proyecto

| Entregable | Estado / Enlace |
| --- | --- |
| **APK Release (Android)** | [`app-release.apk`](./app-release.apk) (51.1 MB) · [GitHub Release (`crash-sos-v1.0.0`)](https://github.com/Eduxrd-o/Flutter_proyects/releases/tag/crash-sos-v1.0.0) |
| **Video Demostrativo (3–5 min)** | Pendiente de enlace YouTube (3–5 min) |
| **Repositorio Compartido** | [`Eduxrd-o/Flutter_proyects` (`crash_sos/`)](https://github.com/Eduxrd-o/Flutter_proyects) — acceso a `jzaldumbide@gmail.com` |
| **Integración en Monorepo** | [`NW08/Apps_GR1` (`src/Semana_11/Clase_21/`)](https://github.com/NW08/Apps_GR1) (`git subtree` en `src/Semana_11/Clase_20/FT_projects/crash_sos/`) |

---

## 1. Integrantes y Distribución del Trabajo

- **Ganchala Eduardo** ([@Eduxrd-o](https://github.com/Eduxrd-o)) · **Ortiz Josué** ([@NW08](https://github.com/NW08))
- **Docente:** `jzaldumbide@gmail.com` · *Escuela Politécnica Nacional · Desarrollo de Aplicaciones Móviles · 2026B*

| Integrante | Aporte concreto (funcionalidad, decisión y pruebas) | Evidencia (archivos / commits) |
| --- | --- | --- |
| **Ganchala Eduardo** (`@Eduxrd-o`) | Diseño inicial, dependencias y permisos Android; capas `core/`, `models/`, servicios base (sensores, GPS, OSM, almacenamiento seguro), controladores, motor `CrashDetectionEngine` v1, UI Material 3 (4 pestañas + modal SOS) y pruebas iniciales. | `pubspec.yaml`, `lib/core/`, `lib/models/`, `lib/services/`, `lib/controllers/`, `lib/ui/`, `test/` · Commits (`ft_projects/main`): `e151892`, `fd795ad`, `6222788`, `b393e49`, `ea8ab19`, `e21486f` |
| **Ortiz Josué** (`@NW08`) | Integración `git subtree`; `MethodChannel` nativo en `MainActivity.kt` (alarma `STREAM_ALARM`, vibración SOS, `FLAG_KEEP_SCREEN_ON`); guardrail anti-911 y simulacro (`EmergencyDispatchGuard`); formato SMS `%20` y parseo de teléfonos OSM; hardening Android (`ec.edu.epn.crash_sos`, `allowBackup="false"`, `usesCleartextTraffic="false"`, `minSdk >= 23`); motor v2 (pre-buffer 1,5 s, reponderación sin giroscopio, `scoreBreakdown`, `staticPersonalTap`); watchdog 3 s, estabilidad de controladores, Tarjeta ICE, Copiar SOS y layout 360 dp; UTF-8, HTTP 429, caché 60 s e historial cifrado; fixes tras pruebas en Xiaomi Redmi Note 12 (carga y diálogo GPS en escudo, espejo `overpass.private.coffee` + fallback Nominatim Search, contraste/tipografía); ampliación a 121 pruebas, 8 evidencias, APK release y README. | `MainActivity.kt`, `AndroidManifest.xml`, `build.gradle.kts`, `lib/domain/*`, `lib/services/*`, `lib/controllers/*`, `lib/ui/screens/*`, `lib/core/theme/app_theme.dart`, `test/` (15 archivos, 121 tests), `docs/evidencias/` (8 capturas), `app-release.apk`, `README.md` · Commits: `4ae3783`, `11afe21`, `93349a2`, `f23bc33`, `a598e76`, `e787de3`, `7ba5280`, `685e967`, `0636cdd`, `7dc2f35`, `a52b2f3`, `aa5f76d`, `c1c195a`, `5da506c`, `b667149`, `281f0d7`, `7fda06b`, `4105705`, `ef3beca` |

---

## 2. Problema y Análisis

- **Usuarios objetivo:** motociclistas, ciclistas, conductores sin sistema eCall, peatones/adultos mayores con riesgo de caídas y usuarios de Android de gama baja o media (incluso sin giroscopio).
- **Necesidad y solución actual:** tras un accidente o caída severa, la víctima puede quedar incapacitada para desbloquear el teléfono o dictar su ubicación; hoy la respuesta depende de una llamada manual al `911` o de terceros que desconocen su tipo de sangre, alergias y contactos ICE.

### Comparativa con Alternativas Reales

| Criterio | Apple Crash Detection | Google Personal Safety | Life360 / OBD-II | **Crash SOS** |
| --- | --- | --- | --- | --- |
| **Hardware** | Solo iPhone 14+ / Apple Watch recientes. | Principalmente Google Pixel y regiones limitadas. | Plan de pago o hardware OBD-II adicional. | **Android estándar (`minSdk 23+`)**, incluso sin giroscopio. |
| **Costo / APIs** | Ecosistema cerrado costoso. | Servicios propietarios de Google. | Suscripción mensual y servidores propios. | **Gratuito**: sensores locales + **OpenStreetMap**. |
| **Falsos positivos** | Modelo propietario caja negra. | Modelo propietario caja negra. | Desaceleración/GPS con alertas tardías. | **Motor determinista (0–100)** + verificación post-impacto. |
| **Privacidad** | Sincronización en iCloud. | Cuenta Google en nube. | Rastreo continuo en terceros. | **Local y cifrado** (Keystore) sin backup en nube. |
| **Modo pruebas** | No disponible. | No disponible. | Sin modo laboratorio. | **Simulacro con guardrail anti-911** y desglose de score. |

**Justificación:** construir **Crash SOS** con lógica local, APIs abiertas y almacenamiento cifrado ofrece detección temprana de impactos y asistencia ICE en equipos Android convencionales, con criterios verificables y pruebas seguras.

---

## 3. Objetivos

- **Objetivo general:** diseñar, implementar y validar una app multi-sensor en Flutter que detecte impactos o caídas severas en tiempo real, filtre falsos positivos y asista el envío de alertas SOS geolocalizadas con ficha ICE y centros de salud cercanos.
- **Objetivos específicos:**
  1. Implementar un motor multi-sensor determinista (`CrashDetectionEngine`) con 3 perfiles persistentes, verificación post-impacto, degradación sin giroscopio y score explicable (`0–100`).
  2. Proveer cuenta regresiva SOS configurable (10–60 s) con alerta nativa, Tarjeta ICE, copia del mensaje y guardrail anti-911 (`EmergencyDispatchGuard`).
  3. Integrar GPS y APIs abiertas de OpenStreetMap con respaldo ante fallos de red/servidor, manteniendo operación degradada sin internet.
  4. Cifrar localmente perfil e historial (hasta 50 eventos) y validar la app con `0` issues en `flutter analyze` y `121/121` pruebas automatizadas.

---

## 4. Propuesta de Valor e Innovación

**Crash SOS** lleva detección multi-sensor explicable y ficha médica ICE a teléfonos Android estándar sin pagos ni dependencia de la nube, integrando alerta nativa y búsqueda de hospitales con degradación controlada.

| Pregunta guía | Respuesta |
| --- | --- |
| **1. ¿Qué problema resuelve que no resuelvan soluciones genéricas?** | Acerca la detección de impactos y ficha ICE a equipos Android comunes (incluso sin giroscopio) sin suscripciones, e incorpora simulacros con guardrail anti-911. |
| **2. ¿Qué decisión técnica o funcional la hace diferente/innovadora?** | Su motor determinista v2: pre-buffer de caída/postura (1,5 s), ventana post-impacto (2,5 s), filtro `staticPersonalTap`, reponderación sin giroscopio y desglose `CrashScoreBreakdown`. |
| **3. ¿Cómo mejora la experiencia, seguridad o eficiencia del usuario?** | Prellena el mensaje SOS listo para SMS/WhatsApp/portapapeles, muestra cancelación inmediata sin scroll para falsos positivos y expone la Tarjeta ICE para socorristas. |
| **4. ¿Qué pasaría si fallan los sensores, el GPS o la red?** | Sin giroscopio repondera pesos; sin acelerómetro en 3 s (`watchdog`) avisa y mantiene SOS manual; sin GPS usa caché tibia (≤ 2 min) o alerta sin coordenadas; sin red/429 recurre a caché 60 s, espejo Overpass, fallback Nominatim Search o coordenadas puras. |

---

## 5. Funcionalidades Principales

La interfaz Material 3 se divide en `HomeShell` (4 pestañas) más un overlay de emergencia (**5 pantallas**):

| Pantalla | Archivo | Alcance implementado |
| --- | --- | --- |
| **1. Monitor** | `lib/ui/screens/monitor_screen.dart` | Escudo en vivo con `GForceGauge` (G, pico, `rad/s`, `km/h`), 3 perfiles (`Caída personal` 2,2 G, `Bici / Moto` 2,8 G, `Automóvil` 3,5 G), aviso GPS, tarjeta preventiva (*¿Estás bien?*) ante impactos moderados, **SOS Manual** y simulador seguro. |
| **2. Cuenta Regresiva SOS** | `lib/ui/screens/sos_countdown_screen.dart` | Overlay bloqueado (`PopScope(canPop: false)`), contador (10–60 s, defecto 15 s), `SeverityBadge`, banner de simulacro, alarma + vibración SOS + `FLAG_KEEP_SCREEN_ON`, botón *ESTOY BIEN — CANCELAR ALERTA*, **Tarjeta Médica ICE**, **Copiar mensaje SOS** y despacho asistido (**SMS**, **WhatsApp**, **Llamada**). |
| **3. Centros Cercanos** | `lib/ui/screens/nearby_hospitals_screen.dart` | Hospitales, clínicas y consultorios en 5 km (GPS + OSM), dirección actual, filtros (`Todos`, `Hospital`, `Clínica`, `Consultorio`), badge 24h, botones **Llamar** y **Cómo llegar**, y estados de error/permiso con acceso a Ajustes. |
| **4. Historial** | `lib/ui/screens/history_screen.dart` | Registro cifrado local (máx. 50 incidentes) con fecha, severidad, score `0–100`, pico G, estado (enviado, simulacro, cancelado, falso positivo o moderado), motivo, ubicación y borrado confirmado. |
| **5. Perfil y Contactos** | `lib/ui/screens/profile_screen.dart` | Formulario cifrado con datos ICE (nombre, tipo de sangre, alergias, notas), duración de cuenta regresiva (10–60 s) y hasta **3 contactos SOS** validados con contacto principal. |

---

## 6. Arquitectura de la Solución

Arquitectura por capas: presentación (`ui/`), estado reactivo (`controllers/` con `Provider`), dominio puro (`domain/`), servicios (`services/`) y puente nativo Android (`MainActivity.kt`).

```mermaid
flowchart TD
    subgraph UI["Capa de Presentacion (Material 3)"]
        SHELL["HomeShell (Navegacion y Overlay SOS)"]
        MON["MonitorScreen"]
        SOS["SosCountdownScreen (ICE + Despacho)"]
        HOSP["NearbyHospitalsScreen"]
        HIST["HistoryScreen"]
        PROF["ProfileScreen"]
    end
    subgraph CTRL["Estado (Provider / ChangeNotifier)"]
        MC["MonitorController"]
        NHC["NearbyHealthController"]
        HC["HistoryController"]
        PC["ProfileController"]
    end
    subgraph DOM["Dominio (Logica Pura)"]
        ENG["CrashDetectionEngine v2 (Pre-buffer + Score 0-100)"]
        GUARD["EmergencyDispatchGuard (Anti-911 y Simulacro)"]
        MSG["SosMessageBuilder"]
    end
    subgraph SRV["Servicios"]
        SENS["DeviceSensorService (20 Hz + Watchdog 3 s)"]
        LOC["DeviceLocationService (GPS + Velocidad)"]
        GEO["NominatimGeocodingService (UTF-8 + Cache 60 s)"]
        OVP["OverpassNearbyHealthService (Mirror + Fallback Nominatim)"]
        DISP["UrlLauncherSosDispatchService (SMS / WA / Dial)"]
        ALRT["DeviceAlertFeedbackService"]
        SEC["FlutterSecureProfileStorage (Keystore)"]
        SHIST["SecureHistoryStorage (Keystore)"]
    end
    subgraph PLAT["Hardware Android y APIs Externas"]
        NATIVE["MainActivity.kt (MethodChannel: Alarma + Vibracion + KeepScreenOn)"]
        HW["Acelerometro, Giroscopio y GPS"]
        OSM["OpenStreetMap (Nominatim y Overpass)"]
        EXT["Apps Externas (SMS, WhatsApp, Marcador, Mapas)"]
    end
    SHELL --> MON
    SHELL --> SOS
    SHELL --> HOSP
    SHELL --> HIST
    SHELL --> PROF
    MON --> MC
    SOS --> MC
    SOS --> PC
    HOSP --> NHC
    HIST --> HC
    PROF --> PC
    MC --> ENG
    MC --> GUARD
    MC --> MSG
    MC --> SENS
    MC --> LOC
    MC --> GEO
    MC --> OVP
    MC --> DISP
    MC --> ALRT
    MC --> HC
    MC --> PC
    NHC --> LOC
    NHC --> GEO
    NHC --> OVP
    HC --> SHIST
    PC --> SEC
    SENS --> HW
    LOC --> HW
    GEO --> OSM
    OVP --> OSM
    DISP --> EXT
    ALRT --> NATIVE
```

### Flujo de Datos

1. **Adquisición:** al activar el escudo, `MonitorController` verifica GPS y suscribe `DeviceSensorService` (~20 Hz) y velocidad GPS (`DeviceLocationService`).
2. **Pre-buffer y disparo:** `CrashDetectionEngine` conserva 1,5 s previos (caída libre `< 0,45 G` y postura); si `gForce >= profile.gThreshold`, entra en `verifyingPostImpact`.
3. **Verificación (2,5 s):** descarta 500 ms de rebote y evalúa inmovilidad, velocidad angular (o reponderación sin giroscopio), cambio de postura y frenado GPS.
4. **Clasificación (`CrashAssessment`):** `< 40` o falso positivo se guarda en historial; `40–69` muestra confirmación preventiva; `>= 70` o SOS manual abre `SosCountdownScreen`, activa alerta nativa y consulta dirección/hospital en paralelo.
5. **Despacho protegido:** `EmergencyDispatchGuard` valida el envío (dry-run en simulacros; solo `ACTION_DIAL` hacia `911/112/123/999` en eventos reales) antes de invocar `UrlLauncherSosDispatchService`.

### Estructura Real de Carpetas

```text
crash_sos/
├── android/app/
│   ├── build.gradle.kts                      # minSdk >= 23, id ec.edu.epn.crash_sos
│   └── src/main/
│       ├── AndroidManifest.xml               # Permisos mínimos, allowBackup=false, queries
│       └── kotlin/ec/edu/epn/crash_sos/
│           └── MainActivity.kt               # MethodChannel alarma, vibración y wake
├── lib/
│   ├── main.dart                             # Arranque y árbol de Providers
│   ├── controllers/
│   │   ├── history_controller.dart
│   │   ├── monitor_controller.dart           # Sensores, GPS y estado SOS
│   │   ├── nearby_health_controller.dart
│   │   └── profile_controller.dart
│   ├── core/
│   │   ├── config/app_config.dart            # Endpoints OSM vía dart-define
│   │   ├── errors/app_failure.dart
│   │   ├── theme/app_theme.dart
│   │   └── utils/
│   │       ├── geo_utils.dart                # Distancia Haversine
│   │       └── validators.dart
│   ├── domain/
│   │   ├── crash_detection_engine.dart       # Motor multi-sensor v2
│   │   ├── emergency_dispatch_guard.dart     # Guardrail anti-911 y simulacro
│   │   └── sos_message_builder.dart
│   ├── models/
│   │   ├── crash_assessment.dart
│   │   ├── emergency_profile.dart
│   │   ├── health_facility.dart
│   │   ├── incident_record.dart
│   │   ├── location_snapshot.dart
│   │   ├── sensitivity_profile.dart
│   │   └── sensor_sample.dart
│   ├── services/
│   │   ├── alert_feedback_service.dart       # Puente Flutter hacia MethodChannel
│   │   ├── geocoding_api_service.dart        # Nominatim reverse + caché 60 s
│   │   ├── history_storage_service.dart      # Historial cifrado en Keystore
│   │   ├── location_service.dart             # GPS, permisos y velocidad
│   │   ├── nearby_health_api_service.dart    # Overpass + mirror + fallback Nominatim
│   │   ├── secure_storage_service.dart       # Perfil ICE cifrado
│   │   ├── sensor_service.dart               # Streams 20 Hz + watchdog 3 s
│   │   └── sos_dispatch_service.dart         # SMS (%20), WhatsApp y marcador
│   └── ui/
│       ├── screens/
│       │   ├── history_screen.dart
│       │   ├── home_shell.dart
│       │   ├── monitor_screen.dart
│       │   ├── nearby_hospitals_screen.dart
│       │   ├── profile_screen.dart
│       │   └── sos_countdown_screen.dart
│       └── widgets/
│           ├── g_force_gauge.dart
│           ├── severity_badge.dart
│           └── state_feedback_view.dart
├── test/                                     # 15 archivos, 121 pruebas
│   ├── widget_test.dart
│   ├── controllers/
│   │   ├── controllers_hardening_test.dart
│   │   ├── history_controller_test.dart
│   │   ├── monitor_controller_flows_test.dart
│   │   ├── monitor_controller_stability_test.dart
│   │   ├── nearby_health_controller_test.dart
│   │   └── profile_controller_test.dart
│   ├── domain/
│   │   ├── crash_detection_engine_test.dart
│   │   ├── emergency_dispatch_guard_test.dart
│   │   └── geo_utils_and_validators_test.dart
│   ├── services/
│   │   ├── alert_feedback_service_test.dart
│   │   ├── api_services_test.dart
│   │   ├── sensor_service_watchdog_test.dart
│   │   └── sos_dispatch_service_test.dart
│   └── ui/
│       └── crash_sos_flows_and_layout_test.dart
├── pubspec.yaml
└── README.md
```

---

## 7. Tecnologías, Sensores y APIs Integradas

### Dependencias (`pubspec.yaml`)

| Paquete | Versión | Uso |
| --- | --- | --- |
| `flutter` / `material_ui` | SDK `>=3.47.0` / `^1.1.0` | UI Material 3. |
| `provider` | `^6.1.2` | Inyección y estado (`ChangeNotifier`). |
| `sensors_plus` / `geolocator` | `^6.1.1` / `^13.0.2` | Acelerómetro, giroscopio (~20 Hz) y GPS/velocidad. |
| `http` / `url_launcher` | `^1.2.2` / `^6.3.1` | APIs OSM e intents (`sms:`, `wa.me`, `tel:`, mapas). |
| `flutter_secure_storage` | `^9.2.4` | Cifrado local con `EncryptedSharedPreferences`. |
| `shared_preferences` / `intl` | `^2.3.5` / `^0.20.2` | Fallback de pruebas y fechas (`dd/MM/yyyy HH:mm`). |
| `cupertino_icons` / `flutter_lints` | `^1.0.8` / `^6.0.0` | Íconos y lints estáticos. |

### Sensores, Canal Nativo y APIs OSM

| Componente | Configuración / Endpoints | Manejo de fallos y caché |
| --- | --- | --- |
| **Acelerómetro** | Muestreo `50 ms` (~20 Hz), fuerza G, pre-buffer caída libre (`< 0,45 G`) y postura. | Watchdog `3 s` y control de `onDone`/`onError` sin bloquear SOS manual. |
| **Giroscopio** | Muestreo `50 ms` (~20 Hz), velocidad angular (`rad/s`). | `gyroscopeAvailability`: repondera pesos automáticamente si falta el sensor. |
| **GPS (`Geolocator`)** | Pre-chequeo al activar escudo, velocidad (`km/h`) y caché tibia (≤ 2 min). | Timeout `8 s`, acceso a Ajustes si hay denegación permanente y alerta sin coordenadas. |
| **`MethodChannel`** | `crash_sos/alert_feedback` en `MainActivity.kt` (`ToneGenerator` en `STREAM_ALARM`, `VibrationEffect` SOS, `FLAG_KEEP_SCREEN_ON`). | Absorbe `MissingPluginException` en entornos sin implementación nativa. |
| **Nominatim Reverse** | `https://nominatim.openstreetmap.org/reverse?format=jsonv2` | `User-Agent` propio, `Accept-Language: es`, timeout `12 s`, UTF-8 (`utf8.decode`), HTTP 429 y caché TTL `60 s` (50 entradas). |
| **Overpass + Nominatim Search** | Primario: `https://overpass-api.de/api/interpreter` · Espejo: `https://overpass.private.coffee/api/interpreter` · Fallback: `https://nominatim.openstreetmap.org/search` | Radio 5 km (`hospital\|clinic\|doctors`), failover automático al espejo y fallback Nominatim Search, distinción `ServiceUnavailableFailure` vs. `NetworkFailure`, UTF-8, Haversine (top 15) y caché TTL `60 s`. |

### Seguridad y Permisos Android

- **Identidad y compilación:** `applicationId` / `namespace` `ec.edu.epn.crash_sos`, `minSdk >= 23`, Java/Kotlin 17.
- **`AndroidManifest.xml`:** `allowBackup="false"`, `usesCleartextTraffic="false"`, permisos mínimos (`INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `VIBRATE`), `<uses-feature ... android:required="false" />` y `<queries>` para `smsto`, `sms`, `tel` y `https`.
- **Cifrado y configuración:** perfil ICE e historial cifrados con `EncryptedSharedPreferences` (Android Keystore); endpoints y `OSM_USER_AGENT` parametrizables mediante `--dart-define` sin secretos en el repositorio.

---

## 8. Instalación, Ejecución y Generación de APK

- **Prerrequisitos:** Flutter `>= 3.47.0` (Dart `^3.14.0`), Android SDK (`minSdk 23+`, JDK 17, `adb`) y dispositivo Android 6.0+ con depuración USB.

1. **Clonar e instalar dependencias:**

```bash
git clone https://github.com/Eduxrd-o/Flutter_proyects.git
cd Flutter_proyects/crash_sos
flutter pub get
```

> **Nota (monorepo):** Si ya clonaste el repositorio general de la materia (`Apps_GR1`), la aplicación se encuentra en `src/Semana_11/Clase_20/FT_projects/crash_sos`: ejecuta `cd src/Semana_11/Clase_20/FT_projects/crash_sos` y luego `flutter pub get`.

2. **Ejecutar en dispositivo físico** (opcionalmente sobreescribiendo `OSM_USER_AGENT`):

```bash
flutter devices
flutter run
flutter run --dart-define=OSM_USER_AGENT="CrashSOS-EPN/1.0 (contacto@ejemplo.edu.ec)"
```

3. **Generar e instalar APK Release:**

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

APK compilado (`51.1 MB`) disponible en [`app-release.apk`](./app-release.apk) y [GitHub Release (`crash-sos-v1.0.0`)](https://github.com/Eduxrd-o/Flutter_proyects/releases/tag/crash-sos-v1.0.0) (`adb install -r app-release.apk`).

4. **Verificar análisis estático y pruebas:**

```bash
flutter analyze   # 0 issues (No issues found!)
flutter test      # 121/121 passing
```

---

## 9. Evidencias en Dispositivo Físico

Las **8 capturas reales** se tomaron en **Xiaomi Redmi Note 12 (4G, modelo `23021RAAEG`, Android 15)** con datos ficticios; la **#8** muestra el diálogo de permisos de ubicación en tiempo de ejecución.

| Evidencia | Evidencia |
| :---: | :---: |
| ![Monitor con escudo activo](docs/evidencias/01_monitor_escudo.jpg) | ![Cuenta regresiva SOS](docs/evidencias/02_simulacro_cuenta_regresiva.jpg) |
| **1.** Monitor con escudo activo (`docs/evidencias/01_monitor_escudo.jpg`) | **2.** Cuenta regresiva SOS e ICE (`docs/evidencias/02_simulacro_cuenta_regresiva.jpg`) |
| ![Despacho SOS y copiar](docs/evidencias/03_despacho_sos_copiar.jpg) | ![Hospitales cercanos](docs/evidencias/04_hospitales_cercanos.jpg) |
| **3.** Despacho SOS y Copiar (`docs/evidencias/03_despacho_sos_copiar.jpg`) | **4.** Centros cercanos OSM (`docs/evidencias/04_hospitales_cercanos.jpg`) |
| ![Historial cifrado](docs/evidencias/05_historial_cifrado.jpg) | ![Perfil médico y contactos](docs/evidencias/06_perfil_medico_contactos.jpg) |
| **5.** Historial cifrado (`docs/evidencias/05_historial_cifrado.jpg`) | **6.** Perfil médico y contactos (`docs/evidencias/06_perfil_medico_contactos.jpg`) |
| ![Error red y permisos](docs/evidencias/07_error_permisos_red.jpg) | ![Permisos de ubicación](docs/evidencias/08_permisos_ubicacion.jpg) |
| **7.** Error controlado red/permisos (`docs/evidencias/07_error_permisos_red.jpg`) | **8.** Permisos de ubicación en ejecución (`docs/evidencias/08_permisos_ubicacion.jpg`) |

---

## 10. Experimentación y Pruebas

- **Dispositivo físico:** Xiaomi Redmi Note 12 (4G, `23021RAAEG`, Android 15).
- **Suite automatizada:** `15` archivos, **`121/121` pasando** y **`0` issues** en `flutter analyze`:
  - **Dominio (35):** `crash_detection_engine_test.dart` (11), `emergency_dispatch_guard_test.dart` (7), `geo_utils_and_validators_test.dart` (17).
  - **Servicios (29):** `alert_feedback_service_test.dart` (2), `api_services_test.dart` (14), `sensor_service_watchdog_test.dart` (4), `sos_dispatch_service_test.dart` (9).
  - **Controladores (36):** `controllers_hardening_test.dart` (7), `history_controller_test.dart` (6), `monitor_controller_flows_test.dart` (5), `monitor_controller_stability_test.dart` (9), `nearby_health_controller_test.dart` (4), `profile_controller_test.dart` (5).
  - **UI y Layout 360 dp (21):** `widget_test.dart` (6), `crash_sos_flows_and_layout_test.dart` (15) — flujos SOS/simulacro, aviso GPS y `360x640` sin overflows.

### Plan de 5 Pruebas en Dispositivo Físico (3 Normales + 2 de Error)

Todas aprobadas (**5/5**) en Redmi Note 12 tras `7fda06b` y `ef3beca`.

| ID | Tipo | Escenario | Entradas | Esperado | Observado (Redmi Note 12 · Android 15) | Estado y correcciones |
| --- | --- | --- | --- | --- | --- | --- |
| **P01** | Normal | **Impacto crítico + cancelación** | *Bici / Moto*, escudo activo; caída controlada sobre cama y cancelación. | Dispara alarma/vibración y cuenta regresiva; cancelar detiene todo sin envíos. | Alarma, vibración y cuenta regresiva disparadas; cancelación sin llamadas ni SMS. | **Aprobada.** `PopScope(canPop: false)`, `FLAG_KEEP_SCREEN_ON`, botón sin scroll. |
| **P02** | Normal | **Impacto moderado** | *Bici / Moto*, escudo activo; golpe leve bajo umbral crítico. | No abre cuenta regresiva; muestra confirmación preventiva. | Mostró *"Impacto moderado detectado"* (*"¿Estás bien?"*) sin lanzar SOS. | **Aprobada.** Cubierta en pruebas de motor y controlador. |
| **P03** | Normal | **Centros cercanos (GPS + OSM)** | Internet y GPS activos; pestaña **Hospitales** (5 km). | Lista centros por distancia con UTF-8 y filtros. | Tras migrar espejo a `overpass.private.coffee` y agregar fallback Nominatim Search (`7fda06b`/`ef3beca`), cargó correctamente. | **Aprobada.** `ServiceUnavailableFailure` vs. `NetworkFailure`, caché 60 s, `api_services_test.dart`. |
| **P04** | Error | **GPS desactivado** | Ubicación apagada al abrir Hospitales y alternar escudo en Monitor. | Sin congelamientos; informa estado GPS, permite abrir Ajustes y mantiene sensores/SOS manual. | Con APK `ef3beca`, Hospitales pidió GPS y el escudo mostró carga + diálogo emergente GPS (Ajustes o solo sensores). | **Aprobada.** Timeouts al cancelar streams, indicador de carga y diálogo GPS (`7fda06b`/`ef3beca`). |
| **P05** | Error | **Modo avión / sin red** | Modo avión al consultar dirección/hospitales y disparar flujo SOS. | No se bloquea; informa indisponibilidad remota y mantiene SOS y copiado. | Sin dirección ni hospitales remotos, pero permitió activar y lanzar el flujo SOS sin bloqueos. | **Aprobada.** Caché 60 s, watchdog 3 s y degradación sin giroscopio. |

*Ajuste visual (`7fda06b`):* se mejoró el contraste en **Historial** y la tipografía base en `AppTheme` tras revisión directa en el Redmi Note 12 (validado en tests `360x640`).

---

## 11. Decisiones Técnicas

### 1. Motor determinista multi-sensor v2 con reponderación sin giroscopio
- **Alternativas:** (a) umbral simple de fuerza G; (b) modelo TensorFlow Lite; (c) motor determinista multi-fase con pesos adaptativos.
- **Elección:** `CrashDetectionEngine` v2 con pre-buffer (1,5 s), ventana post-impacto (2,5 s), `CrashScoreBreakdown` y reponderación sin giroscopio.
- **Justificación:** un umbral simple genera falsos positivos y TFLite requiere datasets reales etiquetados perdiendo explicabilidad; el motor determinista es auditable, reproducible en tests y funciona en gama baja.
- **Consecuencias:** requiere calibrar empíricamente los 3 perfiles (`2,2 G` / `2,8 G` / `3,5 G`), dejando margen para un clasificador ligero a futuro.

### 2. `MethodChannel` nativo en Kotlin para alarma, vibración y pantalla encendida
- **Alternativas:** (a) `SystemSound` / `HapticFeedback` de Flutter; (b) múltiples plugins de terceros; (c) `MethodChannel` nativo mínimo.
- **Elección:** `crash_sos/alert_feedback` en `MainActivity.kt` con `ToneGenerator(STREAM_ALARM)`, `VibrationEffect` SOS y `FLAG_KEEP_SCREEN_ON`.
- **Justificación:** `SystemSound` depende del volumen multimedia y suele ser inaudible; `STREAM_ALARM` asegura audibilidad real en <150 líneas de Kotlin sin dependencias externas.
- **Consecuencias:** cubre Android (en tests absorbe `MissingPluginException`), pero requerirá puente en Swift para iOS.

### 3. Despacho SOS asistido + guardrail anti-911 (`EmergencyDispatchGuard`)
- **Alternativas:** (a) permisos `SEND_SMS` y `CALL_PHONE` con marcado automático al `911`; (b) intents asistidos regulados por un guardrail de dominio.
- **Elección:** `url_launcher` con `EmergencyDispatchGuard` (dry-run en simulacros; solo `ACTION_DIAL` para `911/112/123/999` en eventos reales).
- **Justificación:** previene llamadas accidentales a emergencias durante pruebas o falsos positivos y respeta políticas de permisos restringidos en Android.
- **Consecuencias:** exige un toque final del usuario/socorrista para confirmar el envío, mitigado con la Tarjeta ICE visible en pantalla.

### 4. OpenStreetMap con failover/caché + cifrado local
- **Alternativas:** (a) Google Maps Platform + Firebase; (b) OpenStreetMap (Nominatim + Overpass con espejo/fallback y caché 60 s) + almacenamiento local cifrado.
- **Elección:** APIs abiertas OSM vía `--dart-define` y `EncryptedSharedPreferences` (Keystore) con `allowBackup="false"`.
- **Justificación:** elimina costos y llaves privadas en el repo, mantiene los datos médicos fuera de terceros y evita extracciones por ADB backup.
- **Consecuencias:** OSM aplica límites `HTTP 429` y latencia variable, mitigados con caché 60 s, espejo `overpass.private.coffee`, fallback Nominatim Search y respaldo a coordenadas GPS.

---

## 12. Uso Responsable de IA

Se emplearon asistentes de IA para revisión arquitectónica, casos borde y redacción de pruebas; toda sugerencia se contrastó con documentación oficial y se validó con `flutter analyze` y `flutter test`.

| Consulta o problema | Evaluación | Decisión | Validación |
| --- | --- | --- | --- |
| **1. Alarma sonora en cuenta regresiva SOS** | Sugirió `SystemSound.play(SystemSoundType.alert)`, pero en Android depende del canal del sistema y suele resultar inaudible. | **Descartada.** Reemplazada por `MethodChannel` en Kotlin (`STREAM_ALARM`, vibración SOS y `FLAG_KEEP_SCREEN_ON`). | `alert_feedback_service_test.dart` y revisión de `MainActivity.kt` (`f23bc33`). |
| **2. Falsos positivos en mesa y equipos sin giroscopio** | Una fórmula lineal con peso fijo para giroscopio impedía score crítico sin ese sensor y disparaba alertas al apoyar el equipo. | **Modificada.** Se agregó pre-buffer 1,5 s, regla `staticPersonalTap` y reponderación con `gyroscopeAvailable == false`. | 11 escenarios en `crash_detection_engine_test.dart` (`0636cdd`). |
| **3. URI SMS y múltiples teléfonos en OSM** | `Uri(scheme: 'sms', queryParameters: ...)` codificaba espacios como `+` y varios nodos OSM concatenaban números (`;`, `/`) rompiendo `tel:`. | **Modificada.** Se usó `body=${Uri.encodeComponent(message)}` (`%20`) y `extractPrimaryPhone` para normalizar el primer teléfono válido. | 9 pruebas en `sos_dispatch_service_test.dart` (`e787de3`). |
| **4. Llamada automática al `911` en `0 s`** | Propuso `ACTION_CALL` (`CALL_PHONE`) automático al `911`, con riesgo operativo grave en pruebas y falsos positivos. | **Descartada.** Se impuso `ACTION_DIAL` y `EmergencyDispatchGuard` bloqueando envíos en simulacro y SMS/WA al `911/112/123/999`. | 7 pruebas en `emergency_dispatch_guard_test.dart` y flujos (`a598e76`). |

---

## 13. Reflexión, Limitaciones y Mejoras Futuras

### Dificultades Encontradas
- **Concurrencia en `MonitorController`:** coordinar streams de sensores, GPS, temporizador y red sin *race conditions* ni `notifyListeners()` tras `dispose()` exigió IDs de sesión y timeouts defensivos al cancelar.
- **Datos heterogéneos en OSM:** tildes rotas sin `utf8.decode`, múltiples teléfonos por nodo y respuestas `HTTP 429` o caídas intermitentes en Overpass.
- **Pantallas compactas (`360 dp`):** texto escalado en tarjetas/encabezados requirió `Wrap`, `Flexible`, `FittedBox` y `TextOverflow.ellipsis` para evitar *overflows*.

### Limitaciones Actuales
- **Primer plano:** el monitoreo opera con la app activa (sin *Foreground Service* con pantalla bloqueada).
- **Despacho asistido:** SMS, WhatsApp y llamada requieren confirmación final en el sistema operativo.
- **Sin conexión:** sin red no se resuelven direcciones ni nuevos centros (se conservan coordenadas GPS, caché 60 s y Tarjeta ICE).
- **Firma release:** usa firma de depuración temporal para entrega académica; producción requiere keystore dedicado.

### Alternativas Descartadas
- **`SEND_SMS` / `CALL_PHONE` automáticos:** riesgo de llamadas falsas al `911` y restricciones de permisos Android.
- **Backend en la nube para ficha médica:** exposición innecesaria de datos personales y dependencia de servidor.
- **Google Places API:** costo y gestión de llaves privadas en un repositorio académico.

### Mejoras Futuras
1. Implementar **Android Foreground Service** para monitorear con pantalla bloqueada.
2. Añadir mapa interactivo con caché offline de tiles y centros habituales.
3. Recolectar trazas anónimas para calibrar umbrales y evaluar un clasificador híbrido ligero.
4. Configurar firma release con keystore por variables de entorno y CI hacia GitHub Releases.

### Aprendizajes Clave para la Evaluación (16 de diciembre)
- Diseñar primero un **dominio puro y determinista** (`CrashDetectionEngine`, `EmergencyDispatchGuard`, `SosMessageBuilder`) agiliza las pruebas sin depender de hardware.
- Prever **modos de fallo reales** (sin giroscopio, GPS apagado, permisos denegados, HTTP 429, sin red, `360 dp`) evita bloqueos en uso real.
- Combinar **suite automatizada (`121/121`)** con **pruebas en dispositivo físico** detectó fallos invisibles en emulador (bloqueo del escudo sin GPS, disponibilidad de Overpass y contraste).
