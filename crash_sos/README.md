# Crash SOS || `SEMANA 11 - CLASE 21 (10|12|2026)`

> **Crash SOS** es una aplicación móvil multi-sensor en **Flutter y Dart** orientada a la detección temprana de impactos, colisiones de tránsito y caídas severas mediante **acelerómetro**, **giroscopio** y **GPS**, integrando una ventana de verificación post-impacto anti-falsos positivos, cuenta regresiva con alarma nativa y asistencia SOS con geolocalización, ficha médica ICE y búsqueda de centros de salud cercanos vía **OpenStreetMap**.

### Entregables del Proyecto

| Entregable | Estado / Enlace |
| --- | --- |
| **APK Release (Android)** | [`app-release.apk`](./app-release.apk) (51.1 MB) · [GitHub Releases](https://github.com/Eduxrd-o/Flutter_proyects/releases) |
| **Video Demostrativo (3–5 min)** | Pendiente de enlace YouTube (3–5 min) |
| **Repositorio Compartido (código fuente)** | [`Eduxrd-o/Flutter_proyects` (`crash_sos/`)](https://github.com/Eduxrd-o/Flutter_proyects) — acceso docente habilitado para `jzaldumbide@gmail.com` |
| **Integración en Monorepo** | [`NW08/Apps_GR1` (`src/Semana_11/Clase_21/`)](https://github.com/NW08/Apps_GR1) (sincronizado vía `git subtree` en `src/Semana_11/Clase_20/FT_projects/crash_sos/`) |

---

## 1. Integrantes y Distribución del Trabajo

- **Ganchala Eduardo** ([@Eduxrd-o](https://github.com/Eduxrd-o))
- **Ortiz Josué** ([@NW08](https://github.com/NW08))
- **Docente / Evaluador con acceso al repositorio:** `jzaldumbide@gmail.com`

*Escuela Politécnica Nacional · Desarrollo de Aplicaciones Móviles · Periodo 2026B*

### Tabla de Aportes y Evidencia Verificable

| Integrante | Aporte concreto (funcionalidad, decisión y pruebas) | Evidencia (archivos / commits) |
| --- | --- | --- |
| **Ganchala Eduardo** (`@Eduxrd-o`) | Planteamiento inicial del proyecto, configuración base de dependencias y permisos Android (`sensors_plus`, `geolocator`, `http`, `url_launcher`, `flutter_secure_storage`, `provider`), creación de la capa `core/`, modelos de datos, versión base del motor multi-sensor `CrashDetectionEngine`, servicios iniciales de sensores/GPS/APIs OSM/almacenamiento seguro, controladores de estado (`MonitorController`, `NearbyHealthController`, `HistoryController`, `ProfileController`), interfaz Material 3 con 4 pantallas + modal de cuenta regresiva SOS y suite base de pruebas unitarias y de widgets. | `pubspec.yaml`, `lib/core/`, `lib/models/`, `lib/services/`, `lib/controllers/`, `lib/ui/`, `test/` · Commits en `ft_projects/main`: `e151892`, `fd795ad`, `6222788`, `b393e49`, `ea8ab19`, `e21486f` |
| **Ortiz Josué** (`@NW08`) | Integración y sincronización `git subtree` con el monorepo; implementación nativa en Kotlin (`MainActivity.kt`) del `MethodChannel` `crash_sos/alert_feedback` para alarma audible (`STREAM_ALARM`), vibración patrón SOS y `FLAG_KEEP_SCREEN_ON`; guardrail de dominio anti-911 y modo simulacro seguro (`EmergencyDispatchGuard`); ajustes de formato y parseo en `SosDispatchService` (encoding `%20` en SMS y parseo de múltiples teléfonos OSM); configuración de seguridad Android (`ec.edu.epn.crash_sos`, `allowBackup="false"`, `usesCleartextTraffic="false"`, `minSdk >= 23`); eliminación de race conditions y fugas de estado en `MonitorController`; evolución del motor multi-sensor v2 (pre-buffer 1,5 s de caída/postura, reponderación sin giroscopio, `scoreBreakdown` explicable y filtro `staticPersonalTap`); watchdog de sensores 3 s, pre-chequeo GPS y velocidad en vivo; Tarjeta Médica ICE, botón Copiar SOS y corrección de overflows 360 dp; decodificación UTF-8 explícita, manejo HTTP 429, caché TTL 60 s y cifrado del historial (`SecureHistoryStorage`); QA y compilación de APK release; correcciones derivadas de validación física en Xiaomi Redmi Note 12 (escudo sin congelamiento con indicador de carga y aviso emergente GPS, migración del mirror Overpass a `overpass.private.coffee` + fallback automático vía Nominatim Search con diferenciación de `ServiceUnavailableFailure`, y mejoras de contraste/tipografía en Historial y UI general); ampliación de pruebas unitarias y de widgets hasta 121 pruebas, registro de 8 evidencias físicas, APK final y documentación según rúbrica. | `android/app/src/main/kotlin/ec/edu/epn/crash_sos/MainActivity.kt`, `android/app/src/main/AndroidManifest.xml`, `android/app/build.gradle.kts`, `lib/domain/crash_detection_engine.dart`, `lib/domain/emergency_dispatch_guard.dart`, `lib/services/*`, `lib/controllers/*`, `lib/ui/screens/*`, `lib/core/theme/app_theme.dart`, `test/` (15 archivos, 121 pruebas), `docs/evidencias/` (8 capturas), `app-release.apk`, `README.md` · Commits: `4ae3783`, `11afe21`, `93349a2`, `f23bc33`, `a598e76`, `e787de3`, `7ba5280`, `685e967`, `0636cdd`, `7dc2f35`, `a52b2f3`, `aa5f76d`, `c1c195a`, `5da506c`, `b667149`, `281f0d7` (QA + APK release), `7fda06b` (fixes físicos escudo/hospitales/contraste), `4105705` (8 evidencias físicas), `ef3beca` (APK final) |

---

## 2. Problema y Análisis

### Usuarios Objetivo

- **Motociclistas y ciclistas urbanos** expuestos a caídas o colisiones sin sistemas eCall vehiculares.
- **Conductores de automóviles convencionales** (sin hardware de emergencia integrado).
- **Peatones, adultos mayores o trabajadores en solitario** propensos a caídas severas donde cada minuto sin asistencia incrementa el riesgo clínico.
- **Usuarios de teléfonos Android de gama baja y media** (incluso dispositivos sin giroscopio físico) que no tienen acceso a detección nativa de choques.

### Necesidad Real y Situación Actual

Tras un accidente de tránsito o una caída severa, la víctima puede quedar herida, inconsciente o desorientada e incapacitada para desbloquear el teléfono, buscar un contacto y dictar su ubicación exacta. En la práctica cotidiana, la respuesta depende casi por completo de:
1. Que el propio afectado logre realizar una llamada manual al `911` o a un familiar.
2. Que terceros presentes en la escena asistan sin conocer alergias, tipo de sangre ni contactos de emergencia (ICE) de la víctima.

### Comparativa con Alternativas Reales

| Criterio | Apple Crash Detection (iOS) | Google Personal Safety (Pixel) | Life360 / Dispositivos OBD-II | **Crash SOS (Nuestra Solución)** |
| --- | --- | --- | --- | --- |
| **Compatibilidad de hardware** | Solo iPhone 14+ y Apple Watch recientes (gama alta). | Principalmente gama Google Pixel y regiones habilitadas. | Requiere plan de pago o hardware OBD-II vehicular adicional. | **Android estándar (`minSdk 23+`)**, con degradación adaptativa incluso **sin giroscopio**. |
| **Costo y dependencia de APIs propietarias** | Ecosistema cerrado de alto costo. | Ecosistema propietario limitado por país/idioma. | Suscripción mensual + servidores propietarios. | **Gratuito y abierto**: sensores locales + **OpenStreetMap** (Nominatim y Overpass). |
| **Control de falsos positivos** | Modelo propietario caja negra. | Modelo propietario caja negra. | Detección basada solo en desaceleración/GPS con alertas tardías. | **Motor determinista explicable (0–100)** con ventana post-impacto de 2,5 s, pre-buffer y cuenta regresiva cancelable. |
| **Privacidad de datos médicos y ubicación** | Sincronización en nube iCloud. | Sincronización en cuenta Google. | Rastreo continuo en nube de terceros. | **100 % local y cifrado** (`EncryptedSharedPreferences` / Android Keystore) con `allowBackup="false"`. |
| **Uso académico / pruebas seguras** | No permite simulacros controlados ni inspección de score. | No permite simulacros ni desglose de factores. | Sin modo laboratorio seguro. | **Simulador con guardrail anti-911** (dry-run seguro) y desglose completo de puntuación. |

### Justificación

Implementar **Crash SOS** en Flutter con lógica de detección local, APIs abiertas sin costo y almacenamiento cifrado permite disponer de detección temprana de impactos en teléfonos Android convencionales, con criterios de evaluación explícitos y un modo de pruebas controlado.

---

## 3. Objetivos

### Objetivo General

Diseñar, implementar y validar una aplicación móvil multi-sensor en Flutter capaz de detectar impactos o caídas severas en tiempo real, filtrar falsos positivos mediante análisis post-impacto y asistir el despacho de alertas SOS geolocalizadas con información médica ICE y centros de salud cercanos.

### Objetivos Específicos Medibles

1. **Detección multi-sensor explicable y adaptable:** Implementar un motor determinista (`CrashDetectionEngine`) que procese acelerómetro y giroscopio a ~20 Hz (50 ms) con 3 perfiles de sensibilidad persistentes (`Caída personal`, `Bici / Moto`, `Automóvil`), ventana post-impacto de 2,5 s, pre-buffer de 1,5 s y reponderación automática cuando no existe giroscopio, generando una puntuación explicable de `0` a `100`.
2. **Respuesta de emergencia segura y anti-falsos positivos:** Proveer una pantalla de cuenta regresiva configurable (10–60 s) con alarma audible en canal `STREAM_ALARM`, vibración patrón SOS, pantalla encendida (`FLAG_KEEP_SCREEN_ON`), Tarjeta Médica ICE, copia de mensaje SOS y un guardrail de dominio (`EmergencyDispatchGuard`) que impida despachos reales al `911/112/123/999` en simulacros.
3. **Contextualización geográfica con APIs abiertas y respaldo ante fallos:** Integrar GPS (`geolocator`) junto con **Nominatim** (geocodificación inversa y respaldo de búsqueda) y **Overpass API** (hospitales, clínicas y consultorios en radio de 5 km con conmutación automática al servidor espejo `overpass.private.coffee`, respaldo automático vía Nominatim Search, decodificación UTF-8, manejo HTTP 429 y caché TTL 60 s), operando con coordenadas GPS si no hay conexión a internet.
4. **Privacidad local y calidad verificable:** Cifrar tanto el perfil médico/contactos como el historial de incidentes (máximo 50 registros) mediante Android Keystore (`EncryptedSharedPreferences`), deshabilitar respaldos en nube (`allowBackup="false"`) y validar la aplicación con `0` advertencias en `flutter analyze` y `121/121` pruebas automatizadas pasando.

---

## 4. Propuesta de Valor e Innovación

**Crash SOS** habilita detección de impactos y asistencia de emergencia en teléfonos Android convencionales sin suscripciones ni dependencia de servicios en la nube: combina sensores inerciales y velocidad GPS en un motor determinista explicable, utiliza una pantalla de confirmación con alerta nativa (audio en `STREAM_ALARM`, vibración patrón SOS y pantalla encendida) y reúne el mensaje SOS estructurado, la ficha médica ICE para socorristas y los centros de salud cercanos.

### Respuesta Explícita a las 4 Preguntas Guía

| Pregunta guía | Respuesta de Crash SOS |
| --- | --- |
| **1. ¿Qué problema resuelve que no resuelvan soluciones genéricas?** | Lleva detección multi-sensor de impactos y asistencia médica ICE a dispositivos Android convencionales (incluso sin giroscopio físico) sin suscripciones ni dependencia de teléfonos de gama alta, además de incluir un modo simulacro con guardrail anti-911 para pruebas seguras. |
| **2. ¿Qué decisión técnica o funcional la hace diferente/innovadora?** | Su **motor determinista multi-sensor v2** con pre-buffer de caída libre y cambio de orientación (1,5 s), ventana de verificación post-impacto (2,5 s), reponderación automática sin giroscopio, filtro contra golpes estáticos sobre escritorio (`staticPersonalTap`) y desglose visible (`CrashScoreBreakdown`) que explica exactamente por qué se clasificó cada evento. |
| **3. ¿Cómo mejora la experiencia, seguridad o eficiencia del usuario?** | Reduce el tiempo de reacción al prellenar el mensaje SOS (ubicación, enlace a mapa, hospital más cercano y ficha médica) listo para SMS/WhatsApp/portapapeles; ofrece un botón verde visible sin scroll (*ESTOY BIEN — CANCELAR ALERTA*) para frenar falsos positivos; y mantiene los datos médicos cifrados localmente y visibles en la Tarjeta ICE durante la alerta. |
| **4. ¿Qué pasaría si fallan los sensores, el GPS o la red?** | La app aplica degradación controlada en cada capa: si falla el giroscopio repondera hacia acelerómetro/postura; si el acelerómetro no responde en 3 s (`watchdog`) avisa y mantiene operativo el **SOS manual**; si falla el GPS usa última ubicación tibia (≤ 2 min) o alerta sin coordenadas; y si falla la red o hay HTTP 429 en OSM usa caché 60 s, servidor espejo Overpass o coordenadas puras sin bloquear el despacho SOS. |

---

## 5. Funcionalidades Principales

La interfaz Material 3 está organizada en `HomeShell` con 4 pestañas principales y una pantalla superpuesta a pantalla completa para emergencias activas (**5 pantallas** en total):

| Pantalla | Archivo | Funcionalidades reales implementadas |
| --- | --- | --- |
| **1. Monitor de Impactos** | `lib/ui/screens/monitor_screen.dart` | Escudo de monitoreo en tiempo real con indicador visual (`GForceGauge`) de fuerza G actual, pico de sesión, velocidad angular (rad/s) y velocidad GPS en vivo (km/h); selector de **3 perfiles de sensibilidad persistentes** (`Caída personal` 2,2 G / 3,2 rad/s, `Bici / Moto` 2,8 G / 4,0 rad/s, `Automóvil` 3,5 G / 4,5 rad/s); alerta de pre-chequeo GPS y degradación sin giroscopio; tarjeta interactiva para impactos moderados (*¿Estás bien?*); **Botón SOS Manual** inmediato; y panel de laboratorio para simular impacto crítico o falso positivo en modo seguro. |
| **2. Cuenta Regresiva y Despacho SOS** | `lib/ui/screens/sos_countdown_screen.dart` | Overlay a pantalla completa (`PopScope(canPop: false)`) con contador circular (10–60 s, defecto 15 s), insignia de severidad/score (`SeverityBadge`), banner visible de **MODO SIMULACRO SEGURO** en pruebas, alarma audible en `STREAM_ALARM` + vibración patrón SOS + `FLAG_KEEP_SCREEN_ON`, botón destacado *ESTOY BIEN — CANCELAR ALERTA*, **Tarjeta Médica ICE** compacta para socorristas (nombre, tipo de sangre, alergias, notas), contexto en vivo (dirección Nominatim, coordenadas GPS y hospital más cercano), vista previa del mensaje SOS + botón **Copiar mensaje SOS**, y acciones de despacho asistido (**SMS**, **WhatsApp** y **Llamada asistida** protegidas por `EmergencyDispatchGuard`). |
| **3. Centros de Emergencia Cercanos** | `lib/ui/screens/nearby_hospitals_screen.dart` | Consulta de hospitales, clínicas y consultorios en un radio de **5 km** usando GPS + **OpenStreetMap Overpass** (con servidor espejo y caché 60 s); encabezado con dirección resuelta por Nominatim; chips de filtro (`Todos`, `Hospital`, `Clínica`, `Consultorio`); indicador de atención 24h; acciones directas de **Llamar** (con extracción del primer teléfono válido de OSM) y **Cómo llegar** (ruta en mapas externos); y estados claros de carga, vacío, error de red o permiso bloqueado con acceso a Ajustes. |
| **4. Historial de Incidentes** | `lib/ui/screens/history_screen.dart` | Bitácora persistente y **cifrada localmente** (hasta 50 eventos) mostrando fecha/hora, severidad, score `0–100`, pico de fuerza G, estado del incidente (enviado, simulacro seguro, cancelado por el usuario, falso positivo filtrado o advertencia moderada), motivo explicativo del motor, dirección/coordenadas y opción de limpieza con diálogo de confirmación. |
| **5. Perfil Médico y Contactos SOS** | `lib/ui/screens/profile_screen.dart` | Formulario validado y cifrado en Android Keystore para nombre completo, tipo de sangre, alergias, notas médicas y tiempo de cuenta regresiva (10–60 s); gestión de hasta **3 contactos de emergencia** con nombre, teléfono validado/normalizado, relación y selección de contacto principal; aviso sobre privacidad y almacenamiento local cifrado. |

---

## 6. Arquitectura de la Solución

La aplicación implementa una arquitectura por capas con separación estricta entre presentación (`ui/`), gestión de estado reactivo (`controllers/` con `Provider`), reglas de negocio puras (`domain/`), acceso a hardware/APIs/almacenamiento (`services/`) y puente nativo Android (`MainActivity.kt`).

### Diagrama de Arquitectura y Flujo de Datos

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

    subgraph CTRL["Capa de Estado (Provider / ChangeNotifier)"]
        MC["MonitorController"]
        NHC["NearbyHealthController"]
        HC["HistoryController"]
        PC["ProfileController"]
    end

    subgraph DOM["Capa de Dominio (Logica Pura)"]
        ENG["CrashDetectionEngine v2 (Pre-buffer + Score 0-100)"]
        GUARD["EmergencyDispatchGuard (Anti-911 y Simulacro)"]
        MSG["SosMessageBuilder"]
    end

    subgraph SRV["Capa de Servicios"]
        SENS["DeviceSensorService (20 Hz + Watchdog 3 s)"]
        LOC["DeviceLocationService (GPS + Velocidad)"]
        GEO["NominatimGeocodingService (UTF-8 + Cache 60 s)"]
        OVP["OverpassNearbyHealthService (Mirror + Fallback Nominatim + Cache 60 s)"]
        DISP["UrlLauncherSosDispatchService (SMS / WA / Dial)"]
        ALRT["DeviceAlertFeedbackService"]
        SEC["FlutterSecureProfileStorage (Keystore)"]
        SHIST["SecureHistoryStorage (Keystore)"]
    end

    subgraph PLAT["Hardware Android y APIs Externas"]
        NATIVE["MainActivity.kt (MethodChannel: ToneGenerator + Vibrator + KeepScreenOn)"]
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

### Flujo de Datos Paso a Paso

1. **Adquisición continua:** Al activar el escudo en `MonitorScreen`, `MonitorController` realiza un pre-chequeo de GPS y se suscribe a `DeviceSensorService` (~20 Hz) y al stream de velocidad GPS (`DeviceLocationService`).
2. **Pre-buffer y detección:** Cada `SensorSample` entra en `CrashDetectionEngine`. En fase de monitoreo se guarda un buffer circular de 1,5 s (para detectar caída libre `< 0,45 G` y orientación previa). Cuando `gForce >= profile.gThreshold`, el motor pasa a `verifyingPostImpact`.
3. **Verificación post-impacto (2,5 s):** Se descartan los primeros 500 ms de rebote (`shockSettleDuration`) y se analizan inmovilidad post-impacto, velocidad angular (o reponderación si no hay giroscopio), cambio de postura en grados, frenado súbito GPS y movimiento normal continuo.
4. **Clasificación explicable:** El motor emite un `CrashAssessment` con `severityScore` (`0–100`) y `CrashScoreBreakdown`:
   - `low` (`< 40` o falso positivo filtrado): se registra silenciosamente en historial y muestra feedback discreto.
   - `moderate` (`40–69`): despliega tarjeta interactiva *¿Estás bien?* en `MonitorScreen` con opción de escalar a SOS.
   - `critical` (`>= 70`) o **SOS Manual**: abre `SosCountdownScreen`, activa alarma nativa + vibración + `FLAG_KEEP_SCREEN_ON`, enriquece ubicación/hospital cercano en paralelo y guarda el resultado en `SecureHistoryStorage`.
5. **Despacho protegido:** Al vencer la cuenta regresiva o pulsar un canal, `EmergencyDispatchGuard` autoriza o bloquea el envío (siempre dry-run en simulaciones; en emergencia real hacia `911/112/123/999` solo permite `ACTION_DIAL`) y `UrlLauncherSosDispatchService` abre la app externa con el mensaje generado por `SosMessageBuilder`.

### Estructura Real de Carpetas

```text
crash_sos/
├── android/
│   └── app/
│       ├── build.gradle.kts
│       └── src/main/
│           ├── AndroidManifest.xml
│           └── kotlin/ec/edu/epn/crash_sos/
│               └── MainActivity.kt
├── lib/
│   ├── main.dart
│   ├── controllers/
│   │   ├── history_controller.dart
│   │   ├── monitor_controller.dart
│   │   ├── nearby_health_controller.dart
│   │   └── profile_controller.dart
│   ├── core/
│   │   ├── config/app_config.dart
│   │   ├── errors/app_failure.dart
│   │   ├── theme/app_theme.dart
│   │   └── utils/
│   │       ├── geo_utils.dart
│   │       └── validators.dart
│   ├── domain/
│   │   ├── crash_detection_engine.dart
│   │   ├── emergency_dispatch_guard.dart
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
│   │   ├── alert_feedback_service.dart
│   │   ├── geocoding_api_service.dart
│   │   ├── history_storage_service.dart
│   │   ├── location_service.dart
│   │   ├── nearby_health_api_service.dart
│   │   ├── secure_storage_service.dart
│   │   ├── sensor_service.dart
│   │   └── sos_dispatch_service.dart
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
├── test/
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

### Dependencias Principales (`pubspec.yaml`)

| Paquete | Versión | Uso en Crash SOS |
| --- | --- | --- |
| `flutter` / `material_ui` | SDK `>=3.47.0` / `^1.1.0` | Framework UI multiplataforma y componentes Material 3. |
| `provider` | `^6.1.2` | Inyección de dependencias y estado reactivo con `ChangeNotifier` y `context.select`. |
| `sensors_plus` | `^6.1.1` | Streams del acelerómetro y giroscopio físico a 20 Hz (`samplingPeriod: 50 ms`). |
| `geolocator` | `^13.0.2` | Permisos de ubicación, coordenadas GPS de alta precisión, última posición conocida y velocidad en vivo. |
| `http` | `^1.2.2` | Cliente HTTP para consultas a OpenStreetMap Nominatim y Overpass API. |
| `url_launcher` | `^6.3.1` | Apertura asistida de SMS (`sms:`), WhatsApp (`https://wa.me/`), marcador telefónico (`tel:`) y mapas. |
| `flutter_secure_storage` | `^9.2.4` | Cifrado local con `EncryptedSharedPreferences` / Android Keystore para ficha médica, contactos e historial. |
| `shared_preferences` | `^2.3.5` | Soporte de almacenamiento ligero para pruebas/fallback compatible. |
| `intl` | `^0.20.2` | Formateo de fechas y horas en el historial de incidentes (`dd/MM/yyyy HH:mm`). |
| `cupertino_icons` / `flutter_lints` | `^1.0.8` / `^6.0.0` | Iconografía y análisis estático en desarrollo. |

### Sensores y Procesamiento en Tiempo Real

| Sensor / Fuente | Configuración y Procesamiento | Manejo de fallos |
| --- | --- | --- |
| **Acelerómetro** | Muestreo `50 ms` (~20 Hz), cálculo de magnitud en `G`, pre-buffer de 1,5 s para caída libre (`< 0,45 G`) y vector de gravedad previo/posterior (cambio angular de postura). | **Watchdog de 3 s** para la primera lectura y detección de cierre inesperado del stream (`onDone`/`onError`) con aviso claro sin bloquear el SOS manual. |
| **Giroscopio** | Muestreo `50 ms` (~20 Hz), magnitud de velocidad angular (`rad/s`) combinada con picos de aceleración y estabilidad post-impacto. | **Fallback reactivo** (`ValueListenable<bool> gyroscopeAvailability`): si el equipo no posee giroscopio, `CrashDetectionEngine` redistribuye los pesos hacia impacto, inmovilidad, cambio de postura y frenado GPS. |
| **GPS (`Geolocator`)** | Pre-chequeo de servicio y permisos al activar el escudo, velocidad en vivo (`m/s` → `km/h`) para detección de frenado súbito y caché tibia de ubicación (≤ 2 min) para acelerar el contexto SOS. | Timeout de 8 s, manejo diferenciado de permiso denegado vs. denegado permanentemente (botón a Ajustes del sistema) y degradación a alerta sin ubicación si el GPS falla. |

### APIs Abiertas de OpenStreetMap (Sin API Keys Propietarias)

| API | Endpoint configurado (`AppConfig`) | Manejo de errores y caché |
| --- | --- | --- |
| **Nominatim (Geocodificación Inversa)** | `https://nominatim.openstreetmap.org/reverse?format=jsonv2` | Cabecera `User-Agent` personalizada y `Accept-Language: es`, timeout `12 s`, decodificación **UTF-8 explícita** (`utf8.decode(response.bodyBytes)`), manejo de límite `HTTP 429` y **caché en memoria TTL 60 s** (hasta 50 entradas). |
| **Overpass API + Respaldo Nominatim Search (Centros de Salud 5 km)** | Primario: `https://overpass-api.de/api/interpreter` · Espejo: `https://overpass.private.coffee/api/interpreter` · Respaldo: `https://nominatim.openstreetmap.org/search` | Consulta `nwr["amenity"~"^(hospital\|clinic\|doctors)$"](around:5000,...)`, **failover automático al servidor espejo `overpass.private.coffee`** y **respaldo automático vía Nominatim Search** ante error/timeout/429, diferenciación entre `ServiceUnavailableFailure` y `NetworkFailure`, decodificación UTF-8 explícita, deduplicación por nombre/zona, orden por distancia Haversine (top 15) y **caché TTL 60 s** (hasta 30 entradas). |

### Seguridad, Permisos y Configuración Android

| Componente | Implementación verificada |
| --- | --- |
| **Identificador y SDK** | `applicationId = "ec.edu.epn.crash_sos"`, `namespace = "ec.edu.epn.crash_sos"`, `minSdk = maxOf(flutter.minSdkVersion, 23)`, Java/Kotlin 17. |
| **Configuración de `AndroidManifest.xml`** | `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `android:label="Crash SOS"`, permisos mínimos necesarios (`INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `VIBRATE`), `<uses-feature ... android:required="false" />` para acelerómetro/giroscopio/GPS y bloque `<queries>` explícito para `smsto`, `sms`, `tel` y `https`. |
| **Cifrado de datos sensibles** | `FlutterSecureProfileStorage` y `SecureHistoryStorage` utilizan `FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true))` respaldado por **Android Keystore**. |
| **Configuración sin secretos** | `AppConfig` permite sobreescribir `OSM_USER_AGENT`, `NOMINATIM_BASE_URL`, `OVERPASS_PRIMARY_URL` y `OVERPASS_MIRROR_URL` vía `--dart-define`, sin credenciales ni tokens en el repositorio. |

---

## 8. Instalación, Ejecución y Generación de APK

### Prerrequisitos

| Herramienta | Versión / Requisito |
| --- | --- |
| [Flutter SDK](https://docs.flutter.dev/get-started/install) | `>= 3.47.0` (según `pubspec.lock`) |
| [Dart SDK](https://dart.dev/get-dart) | `^3.14.0` (incluido con Flutter) |
| [Android Studio / Android SDK](https://developer.android.com/studio) | Android SDK con `minSdk 23+`, JDK 17 y `adb` en `PATH` |
| Dispositivo Android físico | Android 6.0+ con depuración USB habilitada (recomendado para sensores físicos y vibración/alarma) |

### Pasos desde el Repositorio Compartido

1. **Clonar el repositorio e ingresar al proyecto**

```bash
git clone https://github.com/Eduxrd-o/Flutter_proyects.git
cd Flutter_proyects/crash_sos
flutter pub get
```

> **Nota (monorepo):** Si ya clonaste el repositorio general de la materia (`Apps_GR1`), la aplicación se encuentra en `src/Semana_11/Clase_20/FT_projects/crash_sos`: ejecuta `cd src/Semana_11/Clase_20/FT_projects/crash_sos` y luego `flutter pub get`.

2. **Ejecutar en dispositivo Android físico**

```bash
flutter devices
flutter run
```

*(Opcionalmente puedes sobreescribir el `User-Agent` o endpoints OSM en tiempo de compilación sin editar código:)*

```bash
flutter run --dart-define=OSM_USER_AGENT="CrashSOS-EPN/1.0 (contacto@ejemplo.edu.ec)"
```

3. **Generar el APK de Release e instalar vía ADB**

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

> **APK compilado disponible:** El APK de release (`51.1 MB`) ya se encuentra disponible directamente en [`app-release.apk`](./app-release.apk) y en [GitHub Releases](https://github.com/Eduxrd-o/Flutter_proyects/releases), además de la ruta generada localmente `build/app/outputs/flutter-apk/app-release.apk`. Puede instalarse directamente con `adb install -r app-release.apk`.

4. **Verificar análisis estático y pruebas automatizadas**

```bash
# Análisis estático (resultado actual: No issues found! — 0 issues)
flutter analyze

# Suite completa de pruebas unitarias y de widgets (resultado actual: 121/121 passing)
flutter test
```

---

## 9. Evidencias en Dispositivo Físico

Las siguientes **8 capturas reales** fueron tomadas directamente en el dispositivo físico de validación **Xiaomi Redmi Note 12 (4G, modelo `23021RAAEG`) — Android 15**, empleando datos ficticios de prueba para proteger la privacidad. La captura **#8** corresponde específicamente a la solicitud en tiempo de ejecución de permisos de ubicación del sistema operativo Android.

| 1. Monitor con escudo activo y sensores en vivo | 2. Cuenta regresiva SOS y Tarjeta Médica ICE |
| :---: | :---: |
| ![Monitor con escudo activo](docs/evidencias/01_monitor_escudo.jpg) | ![Cuenta regresiva SOS](docs/evidencias/02_simulacro_cuenta_regresiva.jpg) |
| `docs/evidencias/01_monitor_escudo.jpg` | `docs/evidencias/02_simulacro_cuenta_regresiva.jpg` |

| 3. Despacho SOS, guardrail y botón Copiar | 4. Centros de emergencia cercanos (OSM) |
| :---: | :---: |
| ![Despacho SOS y copiar mensaje](docs/evidencias/03_despacho_sos_copiar.jpg) | ![Hospitales cercanos](docs/evidencias/04_hospitales_cercanos.jpg) |
| `docs/evidencias/03_despacho_sos_copiar.jpg` | `docs/evidencias/04_hospitales_cercanos.jpg` |

| 5. Historial de incidentes cifrado | 6. Perfil médico ICE y contactos SOS |
| :---: | :---: |
| ![Historial de incidentes cifrado](docs/evidencias/05_historial_cifrado.jpg) | ![Perfil médico y contactos SOS](docs/evidencias/06_perfil_medico_contactos.jpg) |
| `docs/evidencias/05_historial_cifrado.jpg` | `docs/evidencias/06_perfil_medico_contactos.jpg` |

| 7. Error controlado de red / permisos | 8. Solicitud en tiempo de ejecución de permisos de ubicación |
| :---: | :---: |
| ![Error controlado de red y permisos](docs/evidencias/07_error_permisos_red.jpg) | ![Solicitud de permisos de ubicación en tiempo de ejecución](docs/evidencias/08_permisos_ubicacion.jpg) |
| `docs/evidencias/07_error_permisos_red.jpg` | `docs/evidencias/08_permisos_ubicacion.jpg` |

---

## 10. Experimentación y Pruebas

### Entorno de Prueba Físico

- **Dispositivo:** Xiaomi Redmi Note 12 (versión 4G, modelo `23021RAAEG`)
- **Sistema operativo:** Android 15
- **Alcance de validación:** Sensores físicos (acelerómetro/giroscopio), alarma/vibración nativa (`MethodChannel`), ubicación GPS, consultas OpenStreetMap, modo avión y revisión visual de legibilidad.

### Resumen de la Suite Automatizada

El proyecto cuenta con **15 archivos de pruebas** y **121 pruebas automatizadas pasando (`121/121`)** junto con **`0` problemas en `flutter analyze`**:

- **Dominio (35 pruebas):** `crash_detection_engine_test.dart` (11), `emergency_dispatch_guard_test.dart` (7), `geo_utils_and_validators_test.dart` (17).
- **Servicios (29 pruebas):** `alert_feedback_service_test.dart` (2), `api_services_test.dart` (14), `sensor_service_watchdog_test.dart` (4), `sos_dispatch_service_test.dart` (9).
- **Controladores (36 pruebas):** `controllers_hardening_test.dart` (7), `history_controller_test.dart` (6), `monitor_controller_flows_test.dart` (5), `monitor_controller_stability_test.dart` (9), `nearby_health_controller_test.dart` (4), `profile_controller_test.dart` (5).
- **UI y Layout 360 dp (21 pruebas):** `widget_test.dart` (6) y `crash_sos_flows_and_layout_test.dart` (15), incluyendo pruebas de flujo SOS completo, modo simulacro, manejo de errores, aviso emergente de GPS y ausencia de desbordamientos en pantallas compactas de `360x640` con texto escalado.

### Plan y Registro de las 5 Pruebas Obligatorias (3 Normales + 2 de Error)

Resultado consolidado: **5/5 pruebas aprobadas en dispositivo físico** (**Xiaomi Redmi Note 12 4G, modelo `23021RAAEG`, Android 15**).

| ID | Tipo | Escenario | Entradas / Condiciones | Resultado esperado | Resultado observado (Redmi Note 12 · Android 15) | Estado y correcciones aplicadas |
| --- | --- | --- | --- | --- | --- | --- |
| **P01** | Normal | **Detección de impacto crítico + cancelación a tiempo** | Perfil *Bici / Moto*, escudo activo; caída controlada desde altura sobre superficie acolchada (cama) y cancelación posterior por el usuario. | Se disparan la alarma audible/vibración nativa y la pantalla de cuenta regresiva SOS; al pulsar *ESTOY BIEN — CANCELAR ALERTA* se detiene la alerta y se cancela el envío sin llamadas ni SMS reales. | Se dispararon correctamente la alarma audible/vibración y la pantalla de cuenta regresiva SOS; el usuario pudo cancelar el envío sin incidentes. | **Aprobada en dispositivo físico.** Complementada previamente con `PopScope(canPop: false)`, `FLAG_KEEP_SCREEN_ON` y botón de cancelación visible sin scroll. |
| **P02** | Normal | **Impacto moderado sin disparo crítico** | Perfil *Bici / Moto*, escudo activo; golpe leve sobre el dispositivo sin alcanzar severidad crítica. | El motor no debe abrir la cuenta regresiva SOS; debe clasificar el evento como moderado y solicitar confirmación preventiva en pantalla. | No se disparó la cuenta regresiva SOS; se mostró correctamente la tarjeta *"Impacto moderado detectado"* solicitando confirmación *"¿Estás bien?"*. | **Aprobada en dispositivo físico.** Validado también en `crash_detection_engine_test.dart` y `monitor_controller_flows_test.dart`. |
| **P03** | Normal | **Centros de salud cercanos con GPS + OpenStreetMap** | Conexión a internet estable y ubicación/GPS activa; consulta en la pestaña **Hospitales** para listar centros en radio de 5 km. | Overpass y Nominatim devuelven centros de salud cercanos ordenados por distancia con decodificación UTF-8 y filtros operativos. | Tras migrar el mirror a `overpass.private.coffee` y añadir respaldo automático vía Nominatim Search (`7fda06b` / `ef3beca`), los centros de salud cercanos cargaron correctamente en el Redmi Note 12 con internet y ubicación activos. | **Aprobada en dispositivo físico.** Respaldada por diferenciación entre `ServiceUnavailableFailure` y `NetworkFailure`, caché TTL 60 s y `api_services_test.dart`. |
| **P04** | Error | **Ubicación / GPS desactivada** | Ubicación del dispositivo desactivada al intentar consultar hospitales cercanos y al activar/alternar el escudo en el Monitor. | La app no se congela ni se cierra; informa claramente el estado del GPS, permite abrir Ajustes de ubicación y mantiene operable el monitoreo por sensores y el SOS manual. | Con el nuevo APK (`ef3beca`), la búsqueda de hospitales solicitó activar la ubicación y, al alternar el escudo en el Monitor, el botón mostró su indicador de carga y desplegó el diálogo emergente de ubicación desactivada (permitiendo ir a ajustes o continuar solo con sensores). | **Aprobada en dispositivo físico.** Incorporó timeouts defensivos en cancelación de streams, indicador de carga y diálogo emergente GPS (`7fda06b` / `ef3beca`), validado en pruebas de UI y controladores. |
| **P05** | Error | **Modo avión / sin conexión a internet** | Dispositivo en modo avión durante la consulta de dirección/hospitales y la activación/disparo del flujo SOS. | Sin red, la app continúa operando sin bloquearse, informa la indisponibilidad de datos remotos y mantiene operativo el flujo SOS y el copiado del mensaje. | En modo avión no se pudo resolver dirección ni hospitales remotos, pero la aplicación no se bloqueó y permitió activar y lanzar el flujo SOS. | **Aprobada en dispositivo físico.** Respaldada además por caché TTL 60 s, watchdog de sensores de 3 s y reponderación sin giroscopio. |

> **Mejora visual adicional tras revisión física (`7fda06b`):** A partir de la inspección directa en pantalla del Xiaomi Redmi Note 12, se reforzó el contraste de tarjetas, insignias y etiquetas en la pantalla de **Historial** y se incrementó el tamaño tipográfico general en `AppTheme` para mejorar la legibilidad en condiciones de emergencia y exteriores (verificado en pruebas de layout `360x640` sin desbordamientos).

---

## 11. Decisiones Técnicas

### Decisión 1: Motor determinista multi-sensor v2 con pre-buffer y reponderación sin giroscopio

- **Alternativas:** (a) Umbral simple únicamente sobre el módulo del acelerómetro (`gForce > X`); (b) Modelo de Machine Learning entrenado con TensorFlow Lite; (c) Motor determinista multi-fase con pre-buffer, ventana post-impacto y reponderación adaptativa.
- **Elección:** Motor determinista multi-sensor v2 (`CrashDetectionEngine`) con pre-buffer de 1,5 s, ventana post-impacto de 2,5 s, desglose `CrashScoreBreakdown` (`0–100`) y pesos adaptativos cuando no existe giroscopio.
- **Justificación:** Un umbral simple produce excesivos falsos positivos al soltar el teléfono o pasar un bache; un modelo TFLite requeriría datasets reales etiquetados de choques por vehículo y dificultaría explicar por qué disparó una alerta. El motor determinista es auditable, 100 % reproducible en pruebas unitarias y funciona incluso en celulares económicos sin giroscopio.
- **Consecuencias:** Exige ajustar empíricamente los umbrales de los 3 perfiles (`2,2 G`, `2,8 G`, `3,5 G`) en pruebas de campo y deja margen futuro para complementar con un clasificador ML si se recolecta un dataset propio.

### Decisión 2: `MethodChannel` nativo en Kotlin para alarma audible, vibración SOS y pantalla encendida

- **Alternativas:** (a) Usar `SystemSound.play(SystemSoundType.alert)` y `HapticFeedback.heavyImpact()` de Flutter; (b) Agregar múltiples plugins de terceros para audio, vibración y wakelock; (c) Implementar un `MethodChannel` nativo mínimo (`crash_sos/alert_feedback`) en `MainActivity.kt`.
- **Elección:** `MethodChannel` nativo (`crash_sos/alert_feedback`) usando `ToneGenerator` sobre `AudioManager.STREAM_ALARM`, `VibrationEffect.createWaveform` con patrón SOS y `WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON`.
- **Justificación:** `SystemSoundType.alert` resulta inaudible o inexistente en numerosos fabricantes Android y depende del volumen multimedia/notificaciones; `STREAM_ALARM` asegura audibilidad real en emergencia con menos de 150 líneas de Kotlin, sin dependencias nativas externas propensas a romper Gradle.
- **Consecuencias:** La implementación nativa actual cubre Android (`MainActivity.kt`); en otras plataformas (Web/pruebas unitarias) `DeviceAlertFeedbackService` absorbe `MissingPluginException` de forma segura, pero requeriría un canal equivalente en Swift si en el futuro se compila para iOS.

### Decisión 3: Despacho SOS asistido + guardrail de dominio anti-911 (`EmergencyDispatchGuard`)

- **Alternativas:** (a) Solicitar permisos peligrosos `SEND_SMS` y `CALL_PHONE` para enviar SMS y llamar al `911` automáticamente sin intervención; (b) Delegar a intents asistidos del sistema (`sms:`, `https://wa.me/`, `tel:` / `ACTION_DIAL`) gobernados por un guardrail de dominio explícito.
- **Elección:** Despacho asistido mediante `url_launcher` combinado con `EmergencyDispatchGuard` que bloquea todo despacho externo real en simulaciones (dry-run) y restringe los números de emergencia (`911/112/123/999`) exclusivamente a marcación asistida (`ACTION_DIAL`) en eventos reales.
- **Justificación:** Evita llamadas accidentales a líneas públicas de emergencia durante el desarrollo, pruebas de laboratorio o falsos positivos; además cumple políticas de privacidad y permisos de Google Play que restringen `SEND_SMS`/`CALL_PHONE` a apps predeterminadas de telefonía.
- **Consecuencias:** En una emergencia real donde la víctima esté completamente inconsciente, el envío del mensaje o la confirmación de llamada requiere un toque final en el sistema operativo (mitigado parcialmente por la Tarjeta Médica ICE visible en pantalla para socorristas).

### Decisión 4: APIs abiertas de OpenStreetMap (con failover y caché) + almacenamiento cifrado local

- **Alternativas:** (a) Google Maps Platform (Places + Geocoding) y respaldo en Firebase/nube; (b) APIs abiertas de OpenStreetMap (**Nominatim** + **Overpass** con servidor espejo y caché 60 s) y almacenamiento local cifrado (`EncryptedSharedPreferences`) con `allowBackup="false"`.
- **Elección:** OpenStreetMap sin claves propietarias + `FlutterSecureProfileStorage` y `SecureHistoryStorage` respaldados por Android Keystore, más configuración sobreescribible vía `--dart-define`.
- **Justificación:** Elimina facturación y exposición de API keys en el repositorio académico, evita enviar historiales médicos y coordenadas personales a servidores de terceros y protege los datos en reposo frente a extracciones por ADB backup.
- **Consecuencias:** Nominatim y Overpass aplican límites de tasa (`HTTP 429`) y latencia variable; por ello se incorporó caché en memoria de 60 s, timeout de 12 s, servidor espejo (`overpass.private.coffee`), respaldo automático vía Nominatim Search y uso de coordenadas GPS puras ante falta de red.

---

## 12. Uso Responsable de IA

Durante el desarrollo se utilizaron asistentes de IA generativa como apoyo para análisis arquitectónico, revisión de casos borde, revisión de seguridad y redacción de pruebas automatizadas. Toda sugerencia fue auditada manualmente contra la documentación oficial de Flutter/Android y validada mediante compilación, análisis estático (`flutter analyze`) y pruebas unitarias/de widgets (`flutter test`).

| Consulta o problema | Evaluación | Decisión | Validación |
| --- | --- | --- | --- |
| **1. Cómo emitir alarma sonora durante la cuenta regresiva SOS en Flutter** | La propuesta inicial sugería `SystemSound.play(SystemSoundType.alert)` para evitar código nativo. Al revisar el comportamiento en Android, el sonido depende del canal del sistema y suele ser inaudible o nulo en varios dispositivos. | **Descartada.** Se reemplazó por un `MethodChannel` nativo en Kotlin (`MainActivity.kt`) con `ToneGenerator(AudioManager.STREAM_ALARM, 100)`, vibración patrón SOS y `FLAG_KEEP_SCREEN_ON`. | Verificado con `alert_feedback_service_test.dart` y revisión directa de `MainActivity.kt` (commit `f23bc33`). |
| **2. Reducir falsos positivos por golpes en escritorio y soportar teléfonos sin giroscopio** | Una fórmula lineal fija con peso constante para el giroscopio penalizaba a celulares sin giroscopio (nunca alcanzaban severidad crítica) y elevaba falsos positivos al apoyar fuerte el teléfono sobre una mesa. | **Modificada.** Se rediseñó el algoritmo incorporando pre-buffer de 1,5 s (caída libre y ángulo de postura), regla `staticPersonalTap` y reponderación adaptativa cuando `gyroscopeAvailable == false`. | Verificado con 11 escenarios deterministas en `crash_detection_engine_test.dart` (commit `0636cdd`). |
| **3. Formateo del URI SMS y lectura de teléfonos en nodos de OpenStreetMap** | El borrador con `Uri(scheme: 'sms', queryParameters: {'body': ...})` codificaba los espacios como `+` en varios clientes SMS Android, y muchos nodos OSM traen varios números concatenados (`+593 2 222-2222; +593 2 333-3333`) que rompían `tel:`. | **Modificada.** Se cambió el URI SMS a `query: 'body=${Uri.encodeComponent(message)}'` (`%20`) y se implementó `extractPrimaryPhone` para dividir por `[;,/|]` y normalizar el primer teléfono válido. | Verificado con 9 pruebas unitarias en `sos_dispatch_service_test.dart` (commit `e787de3`). |
| **4. Envío automático directo de llamada al 911 al llegar el contador a `0 s`** | Una sugerencia planteaba usar `ACTION_CALL` con permiso `CALL_PHONE` para marcar automáticamente al `911`. En pruebas académicas y ante falsos positivos esto supone un riesgo legal y operativo grave. | **Descartada.** Se impuso `ACTION_DIAL` (marcador asistido) y el guardrail `EmergencyDispatchGuard`, bloqueando totalmente despachos reales en modo simulacro y bloqueando SMS/WhatsApp hacia `911/112/123/999`. | Verificado con 7 pruebas en `emergency_dispatch_guard_test.dart` y flujos en `monitor_controller_flows_test.dart` (commit `a598e76`). |

---

## 13. Reflexión, Limitaciones y Mejoras Futuras

### Dificultades Encontradas

- **Concurrencia y ciclo de vida en `MonitorController`:** Coordinar streams de acelerómetro/giroscopio, stream de velocidad GPS, temporizador de cuenta regresiva y enriquecimiento asíncrono de red sin *race conditions* ni llamadas a `notifyListeners()` tras `dispose()` requirió identificadores de sesión (`_monitorSessionId`, `_alertSessionId`) y limpieza estricta de suscripciones.
- **Inconsistencia de datos abiertos en OSM:** Nombres con tildes/eñes mal decodificados si no se usa `utf8.decode(response.bodyBytes)`, múltiples teléfonos en una sola etiqueta y picos de latencia/`HTTP 429` en Overpass.
- **Adaptación a pantallas compactas:** En dispositivos estrechos (`360 dp`) con escalado de fuente, varias tarjetas y encabezados de la cuenta regresiva y alertas moderadas requerían `Wrap`, `Flexible`, `FittedBox` y `TextOverflow.ellipsis` para evitar *overflows*.

### Limitaciones Actuales

- **Monitoreo en primer plano:** El escudo de sensores opera mientras la aplicación permanece activa en pantalla (`FLAG_KEEP_SCREEN_ON` durante alertas), sin un *Foreground Service* nativo persistente con pantalla bloqueada.
- **Confirmación manual en el despacho:** Por seguridad y políticas de Android, SMS, WhatsApp y llamada utilizan intents asistidos del sistema operativo (no envío silencioso en segundo plano).
- **Dependencia de red para dirección y hospitales:** Sin internet no es posible resolver direcciones Nominatim ni consultar nuevos centros en Overpass (aunque la app conserva coordenadas GPS puras, caché reciente de 60 s y ficha médica ICE).
- **Firma de compilación:** El bloque `release` de `build.gradle.kts` utiliza temporalmente firma de depuración para facilitar compilación e instalación académica; para publicación en tienda requiere keystore de producción dedicado.

### Alternativas Descartadas

- **Envío/llamada silenciosa (`SEND_SMS` / `CALL_PHONE`):** Descartado por riesgo de llamadas falsas al `911` y restricciones de permisos sensibles en Android.
- **Backend propio en la nube para ficha médica:** Descartado para evitar exponer datos personales/médicos sensibles y permitir operación autónoma sin cuenta ni servidor.
- **Dependencia de Google Places API:** Descartada para mantener el proyecto reproducible sin tarjetas de crédito ni llaves privadas.

### Mejoras Futuras

1. Implementar un **Android Foreground Service** con notificación persistente para mantener la detección activa con pantalla apagada.
2. Integrar un mapa interactivo con caché offline de tiles y hospitales frecuentes en la zona del usuario.
3. Recolectar trazas anónimas controladas (frenados, baches, caídas en bicicleta) para calibrar perfiles y evaluar un clasificador híbrido ligero.
4. Configurar firma release con keystore gestionado por variables de entorno y pipeline CI para generar el APK en GitHub Releases.

### Aprendizajes Clave para la Evaluación (16 de diciembre)

- Diseñar **primero el dominio puro y determinista** (`CrashDetectionEngine`, `EmergencyDispatchGuard`, `SosMessageBuilder`) permite probar casos críticos y errores con rapidez sin depender de hardware en cada iteración.
- Contemplar desde el inicio los **modos de fallo reales** (sin giroscopio, GPS apagado, permisos denegados, HTTP 429, sin red, teléfonos mal formateados y pantallas de 360 dp) evita bloqueos y errores no controlados durante el uso real.
- Combinar la **suite automatizada (121/121)** con **validación en dispositivo físico real** permitió detectar y corregir problemas que no aparecen en emuladores (congelamiento al alternar el escudo sin GPS, disponibilidad de Overpass y contraste en pantalla).
