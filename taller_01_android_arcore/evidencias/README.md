# Guía de Evidencias — Taller 01: Android Nativo y ARCore

Guarda tus capturas de pantalla en las subcarpetas correspondientes usando los nombres sugeridos para que se muestren automáticamente en el `README.md` principal.

## 1. `entorno/` — Configuración del entorno (Fase 1 — 25 pts)

- `01_sdk_manager_platforms.png` — SDK Manager en Android Studio mostrando **Android SDK Platform** instalados (`API 34–37`).
- `02_sdk_manager_tools.png` — Pestaña **SDK Tools** mostrando Build Tools, Platform Tools (ADB) y Emulator.
- `03_project_structure_jdk_gradle.png` — Ventana *Project Structure / Gradle Settings* mostrando JDK y Gradle compatibles.
- `04_adb_dispositivo_detectado.png` — Terminal o *Device Manager* de Android Studio mostrando el teléfono físico detectado por depuración USB (`adb devices -l`) y la verificación de **Google Play Services for AR**.

## 2. `app_nativa/` — Primera aplicación nativa Kotlin + Compose (Fase 2 — 25 pts)

- `01_pantalla_principal.png` — Pantalla principal mostrando tu nombre (**Eduardo Ganchala**), la imagen/insignia, el campo de texto y los botones.
- `02_accion_visible.png` — Pantalla principal después de ingresar texto y presionar **"Ejecutar acción"**, mostrando la tarjeta de resultado y el historial.
- `03_segunda_pantalla_detalle.png` — Segunda pantalla alcanzada por navegación mostrando los datos transferidos y la información del dispositivo Android nativo.

## 3. `arcore/` — Realidad Aumentada Hello AR personalizado (Fase 3 — 40 pts)

- `01_deteccion_planos.png` — Aplicación ejecutándose con permiso de cámara concedido y puntos/malla de detección de superficie en el entorno real.
- `02_objeto_3d_anclado.png` — Modelo 3D anclado sobre la superficie detectada mostrando el HUD en español con tu nombre y el contador de objetos (`Objetos 3D anclados: X / 20`).
- `03_personalizacion_color.png` — Demostración de la personalización visual: cambio de color/tinte del modelo 3D y uso de los botones **"Cambiar color"** y **"Limpiar"**.

> **Nota sobre incompatibilidad ARCore:** Si tu teléfono no admite Google Play Services for AR, guarda en `arcore/` la captura del mensaje de diagnóstico del dispositivo y la captura de compilación exitosa (`BUILD SUCCESSFUL`) de `hello_ar_kotlin`, tal como indica la rúbrica del taller.
