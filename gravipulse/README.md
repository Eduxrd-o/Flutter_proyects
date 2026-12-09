# Steel Ball Run — Videojuego Móvil Multi-Sensor (Flutter & Dart)

Videojuego arcade/puzzle de física gravitacional desarrollado en **Flutter y Dart**, inspirado en *JoJo's Bizarre Adventure: Steel Ball Run*, que integra tres sensores físicos reales del dispositivo móvil (**Acelerómetro**, **Giroscopio** y **Magnetómetro**) como mecánicas centrales de control y progresión.

---

## 1. Descripción y Objetivo del Videojuego

En **Steel Ball Run**, el jugador controla la **Steel Ball** de Gyro Zeppeli a lo largo de **6 etapas progresivas** de la carrera transcontinental —desde la *Playa de San Diego* hasta la *Meta en Manhattan*— además de un modo de supervivencia procedural (**Rotación Infinita**).

### Objetivo
Recolectar todas las **Estrellas de Spin** y **Reliquias del Cadáver Santo** de cada etapa para abrir el **Portal de Meta** y cruzarlo antes de que se agote el temporizador o se pierdan las **3 vidas**.

### Mecánicas, Reglas y Progresión
- **Sistema de vidas e invulnerabilidad breve:** Cada partida inicia con 3 vidas. Los láseres temporizados, Stands enemigos y vórtices gravitacionales restan 1 vida y otorgan `1.65 s` de invulnerabilidad tras el impacto.
- **Superficies físicas diferenciadas:** Zonas de **nieve/hielo** (*Montañas Rocosas*, baja fricción y menor agarre) y zonas de **arena/fango** (*Desierto de Arizona*, alta resistencia y velocidad reducida).
- **Barreras dimensionales destructibles:** Muros bloqueadores que solo pueden romperse desatando el **Golden Spin** con el giroscopio.
- **Grietas Dimensionales D4C:** Portales pareados que teletransportan la Steel Ball entre cámaras separadas de la arena conservando su inercia.
- **Puntuación, combos y calificación:** Recolecciones consecutivas en menos de `4.5 s` acumulan multiplicador de combo; al completar cada etapa se otorgan **1 a 3 estrellas** según vidas conservadas y tiempo restante, guardando el progreso localmente con `shared_preferences`.
- **Modo Rotación Infinita:** Generador procedural de tramos con dificultad creciente (más núcleos, mayor velocidad de Stands, menor tiempo límite y aparición de reliquias ocultas).

---

## 2. Sensores Utilizados y Funcionamiento

La aplicación utiliza el paquete [`sensors_plus`](https://pub.dev/packages/sensors_plus) muestreando los sensores a frecuencia de videojuego (`SensorInterval.gameInterval` ≈ 50 Hz) mediante la clase [`SensorService`](lib/services/sensor_service.dart).

> **Decisión técnica sobre el sensor de proximidad:** En muchos dispositivos Android actuales el sensor de proximidad es virtual/ultrasónico y presenta latencia o lecturas poco confiables para gestos rápidos. Por ello el diseño se centró en los tres sensores inerciales y magnéticos de mayor precisión en hardware real.

| Sensor | Función en el juego | Procesamiento técnico implementado |
| :--- | :--- | :--- |
| **Acelerómetro** (`accelerometerEventStream`) | Control principal de movimiento y aceleración de la **Steel Ball**. | Filtro pasa-bajos exponencial (`α = 0.22`) para eliminar temblores; **calibración de punto cero** para jugar en cualquier ángulo; sensibilidad ajustable (`0.6x – 1.8x`). |
| **Giroscopio** (`gyroscopeEventStream`) | Dispara el **Golden Spin** (rompe barreras, aturde Stands enemigos por `3.5 s` e impulsa fuera de vórtices) y genera paralaje 3D en el fondo estelar. | Cálculo de magnitud de velocidad angular `‖ω‖ = √(gx² + gy² + gz²)`. Se activa al superar `4.2 rad/s` con *cooldown* de `1.1 s` para evitar disparos accidentales. |
| **Magnetómetro** (`magnetometerEventStream`) | Controla el **Radar del Cadáver Santo**: un cono direccional (`±42°`) que materializa **Reliquias ocultas** (`x2` puntos) y otorga bonus (`x1.5`) al alinearse con objetivos. | Estimación de rumbo `atan2(my, mx)` suavizada interpolando `sin(θ)` y `cos(θ)` (`α = 0.16`) para evitar saltos al cruzar `±180°`, más calibración relativa al rumbo inicial. |

Adicionalmente, el juego incluye un **Laboratorio de Spin y Sensores** en vivo ([`sensor_lab_screen.dart`](lib/screens/sensor_lab_screen.dart)) donde se pueden inspeccionar en tiempo real las lecturas `X, Y, Z`, probar el umbral del giroscopio, observar la brújula magnética, ajustar la sensibilidad y recalibrar el punto cero.

---

## 3. Arquitectura de la Solución

El proyecto sigue una **arquitectura modular por capas**, separando el procesamiento de sensores, la simulación física pura, las reglas del juego, los datos de niveles y la capa visual:

```mermaid
flowchart TD
    HW["Sensores Android<br/>(Acelerómetro, Giroscopio, Magnetómetro)"] --> SS["SensorService<br/>(Filtros, calibración y eventos)"]
    SS --> GS["GameScreen<br/>(Ticker 60 FPS + HUD + Háptica)"]
    PS["ProgressService<br/>(shared_preferences)"] <--> GS
    LC["LevelCatalog<br/>(6 Etapas + Rotación Infinita)"] --> GC["GameController<br/>(Reglas, Spin, Radar, Obstáculos)"]
    SS --> GC
    GC <--> PE["PhysicsEngine<br/>(Física 2D con sub-stepping 1/120 s)"]
    GC --> AP["ArenaPainter<br/>(CustomPainter 60 FPS)"]
    GS --> AP
```

### Estructura de carpetas (`gravipulse/`)

```text
gravipulse/
├── android/                        # Configuración nativa (orientación vertical y FLAG_KEEP_SCREEN_ON)
├── docs/
│   └── screenshots/                # Capturas de pantalla de la aplicación en dispositivo físico
├── lib/
│   ├── engine/
│   │   ├── game_controller.dart    # Reglas, puntuación, Golden Spin, radar magnético y obstáculos
│   │   └── physics_engine.dart     # Motor físico 2D determinista, fricción, gravedad y colisiones
│   ├── levels/
│   │   └── level_catalog.dart      # 6 etapas Steel Ball Run + generador de Rotación Infinita
│   ├── models/
│   │   ├── game_models.dart        # Entidades del mapa y coordenadas normalizadas (1.0 x 1.4)
│   │   ├── runtime_entities.dart   # Drones/Stands en ejecución, partículas, ondas Spin y eventos
│   │   ├── sensor_snapshot.dart    # Estado inmutable de los 3 sensores
│   │   └── vec2.dart               # Operaciones vectoriales 2D
│   ├── screens/
│   │   ├── game_screen.dart        # Pantalla de juego (Ticker, HUD, brújula, barra de Spin y modales)
│   │   ├── home_screen.dart        # Menú principal con emblema Steel Ball y estadísticas
│   │   ├── level_select_screen.dart# Selector de las 6 etapas con candado y estrellas
│   │   └── sensor_lab_screen.dart  # Monitor en vivo y calibración de sensores
│   ├── services/
│   │   ├── progress_service.dart   # Persistencia local de progreso, estrellas y récords
│   │   └── sensor_service.dart     # Integración de sensors_plus con filtros y calibración
│   ├── theme/
│   │   └── app_theme.dart          # Paleta y tema Material 3 Western-Bizarre
│   ├── widgets/
│   │   └── arena_painter.dart      # Renderizado 2D de la Steel Ball giratoria, espiral Spin y mapa
│   └── main.dart                   # Punto de entrada y bloqueo de orientación vertical
└── test/                           # Pruebas unitarias y de widgets
```

### Decisiones técnicas destacadas
- **Coordenadas lógicas independientes de resolución (`1.0 × 1.4`):** Toda la física y los niveles operan en un espacio normalizado, manteniendo comportamiento idéntico en cualquier tamaño de pantalla Android.
- **Sub-stepping físico (`1/120 s`):** Divide cada frame en subpasos pequeños para evitar que la Steel Ball atraviese muros delgados ante caídas de FPS.
- **Experiencia en dispositivo real:** Orientación fija vertical (`portraitUp`) y `FLAG_KEEP_SCREEN_ON` en `MainActivity.kt` para evitar que la pantalla gire o se apague mientras el jugador inclina el teléfono sin tocarla.

---

## 4. Instrucciones de Instalación y Ejecución

### Requisitos previos
- **Flutter SDK** (`>= 3.47.0` / **Dart** `^3.14.0`).
- **Android SDK** y un **dispositivo móvil Android físico** con *Depuración USB* o *Depuración inalámbrica* habilitada (recomendado para probar los 3 sensores reales).

### Ejecución en modo desarrollo
```powershell
# 1. Clonar el repositorio y entrar al proyecto
git clone https://github.com/Eduxrd-o/Flutter_proyects.git
cd Flutter_proyects/gravipulse

# 2. Instalar dependencias
flutter pub get

# 3. Verificar análisis estático y pruebas
flutter analyze
flutter test

# 4. Ejecutar en el dispositivo Android conectado (USB o Wi-Fi)
flutter devices
flutter run
```

### Compilación e instalación de la APK (Release)
```powershell
# Generar la APK optimizada de producción
flutter build apk --release
```
La APK generada se guarda en:
`build/app/outputs/flutter-apk/app-release.apk`

Para instalarla directamente en el celular conectado mediante `adb`:
```powershell
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
También puedes copiar el archivo `app-release.apk` al teléfono e instalarlo manualmente habilitando *Instalar aplicaciones de orígenes desconocidos*.

---

## 5. Capturas de Pantalla

> Guarda las capturas tomadas desde tu dispositivo físico dentro de `gravipulse/docs/screenshots/` con los nombres indicados abajo para que se visualicen automáticamente en GitHub.

| Menú Principal | Selector de Etapas | Laboratorio de Sensores |
| :---: | :---: | :---: |
| ![Menú Principal](docs/screenshots/01_menu_principal.png) | ![Selector de Etapas](docs/screenshots/02_etapas.png) | ![Laboratorio de Sensores](docs/screenshots/03_laboratorio_sensores.png) |

| Gameplay y Golden Spin | Radar del Cadáver Santo (Magnetómetro) | Etapa Completada |
| :---: | :---: | :---: |
| ![Gameplay Golden Spin](docs/screenshots/04_gameplay_spin.png) | ![Radar Magnético](docs/screenshots/05_radar_magnetico.png) | ![Etapa Completada](docs/screenshots/06_victoria.png) |
