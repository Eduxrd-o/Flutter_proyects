# Taller 01: Android Nativo y Realidad Aumentada (ARCore)

**Institución:** Escuela Politécnica Nacional (EPN)  
**Asignatura:** Desarrollo de Aplicaciones Móviles  
**Estudiante:** Eduardo Ganchala  
**Modalidad:** Individual — Android Nativo (Kotlin + Jetpack Compose + ARCore)

---

## 1. Estructura del Repositorio

```text
taller_01_android_arcore/
├── app_nativa_compose/          # Fase 2: Primera aplicación nativa en Kotlin + Jetpack Compose
├── hello_ar_kotlin/             # Fase 3: Ejemplo oficial ARCore Hello AR adaptado y personalizado
├── apks/
│   ├── app_nativa_compose-debug.apk
│   └── hello_ar_kotlin-debug.apk
├── evidencias/
│   ├── README.md                # Guía de capturas requeridas
│   ├── entorno/                 # Capturas de SDK Manager, Gradle/JDK y dispositivo ADB
│   ├── app_nativa/              # Capturas de ambas pantallas y acción visible
│   └── arcore/                  # Capturas de detección de planos y personalización 3D
└── README.md
```

---

## 2. Entorno de Desarrollo y Dependencias

| Componente | Versión utilizada |
| :--- | :--- |
| **Sistema Operativo** | Windows (PowerShell) |
| **Android Studio** | `2026.2.1` (JBR `25.0.3`) |
| **JDK (`JAVA_HOME`)** | JDK `25.0.4.1` |
| **Gradle Wrapper** | `9.5.0` |
| **Android Gradle Plugin (AGP)** | `9.3.1` |
| **Kotlin** | `2.4.20` (integrado en AGP 9 + Compose Compiler Plugin) |
| **Android SDK Platforms** | API `34`, `35`, `36`, `36.1`, `37.0` |
| **Build Tools** | `34.0.0`, `35.0.0`, `36.0.0` |
| **Jetpack Compose BOM** | `2026.09.00` (Compose `1.12.1`, Material 3) |
| **Navigation Compose** | `2.9.0` |
| **ARCore SDK** | `com.google.ar:core:1.58.0` |
| **Cargador OBJ (Hello AR)** | `de.javagl:obj:0.4.0` |

---

## 3. Aplicaciones Desarrolladas

### Fase 2 — `app_nativa_compose` (Kotlin + Jetpack Compose)

Aplicación Android nativa creada desde cero con la arquitectura de **Empty Activity (Jetpack Compose)** y **Material 3**:
- **Identificación e imagen:** Tarjeta de perfil con el nombre del estudiante (**Eduardo Ganchala**), institución y una insignia vectorial personalizada (`ic_student_badge.xml`).
- **Interacción visible:** Campo de texto (`OutlinedTextField`) y botón **"Ejecutar acción"** que muestra con animación una tarjeta de resultado, contador acumulado, marca de hora e historial reciente (más botón para limpiar).
- **Navegación a segunda pantalla:** Implementada con `NavHost` (`Navigation Compose`) pasando el mensaje ingresado y el contador de interacciones hacia `DetailScreen`, que además muestra datos nativos del dispositivo (`Build.MANUFACTURER`, `Build.MODEL`, versión de Android y nivel API) y un botón de retorno.
- **Pruebas unitarias:** Incluye `GreetingFormatterTest` ejecutada con `./gradlew testDebugUnitTest`.

### Fase 3 — `hello_ar_kotlin` (ARCore Hello AR personalizado)

Basada en `samples/hello_ar_kotlin` del repositorio oficial [`google-ar/arcore-android-sdk`](https://github.com/google-ar/arcore-android-sdk), adaptada a Gradle `9.5.0` / AGP `9.3.1` y personalizada con:
1. **HUD superior en español:** Tarjeta semitransparente con el título `"Taller 01 ARCore — Eduardo Ganchala"`, contador dinámico (`Objetos 3D anclados: X / 20`) e indicador visual del color 3D activo.
2. **Mensajes de estado y errores en español:** Traducción de instrucciones de escaneo de superficies, toque sobre planos, diálogos de profundidad/ubicación instantánea y alertas de ARCore.
3. **Personalización en tiempo real del modelo 3D:**
   - Nuevo uniforme `u_ColorTint` en el shader PBR (`app/src/main/assets/shaders/environmental_hdr.frag`) y escala personalizada (`1.15x`) en `HelloArRenderer.kt`.
   - Botón **"Cambiar color"** que alterna en tiempo real entre 4 tintes personalizados (**Azul EPN**, **Dorado EPN**, **Verde Esmeralda** y **Rojo Coral**).
   - Botón **"Limpiar"** que libera (`detach()`) todas las anclas activas desde el hilo OpenGL de forma segura y reinicia el contador.

---

## 4. Instrucciones de Compilación y Ejecución

### Requisitos previos
1. Tener instalado **Android Studio** y el **Android SDK**.
2. Configurar el archivo `local.properties` en cada proyecto (o definir `ANDROID_HOME`):
   ```properties
   sdk.dir=C\:\\Users\\<TU_USUARIO>\\AppData\\Local\\Android\\Sdk
   ```
3. Conectar un teléfono Android físico con **Depuración por USB** activada y **Google Play Services for AR** instalado/actualizado desde Google Play Store.

### Opción A — Ejecutar desde Android Studio
1. Abrir `app_nativa_compose/` o `hello_ar_kotlin/` como proyecto independiente en Android Studio.
2. Esperar a que finalice **Gradle Sync**.
3. Seleccionar el dispositivo Android físico conectado y presionar **Run (`Shift + F10`)**.

### Opción B — Compilar e instalar por línea de comandos (PowerShell)

1. **Verificar teléfono conectado y soporte de ARCore (usando ADB del Android SDK):**
   ```powershell
   $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
   & $adb devices -l
   & $adb shell pm list packages com.google.ar.core
   ```

2. **Compilar y probar `app_nativa_compose`:**
   ```powershell
   cd app_nativa_compose
   .\gradlew.bat assembleDebug testDebugUnitTest
   & $adb install -r .\app\build\outputs\apk\debug\app-debug.apk
   ```

3. **Compilar e instalar `hello_ar_kotlin`:**
   ```powershell
   cd ..\hello_ar_kotlin
   .\gradlew.bat assembleDebug
   & $adb install -r .\app\build\outputs\apk\debug\app-debug.apk
   ```

4. **O instalar directamente los APKs precompilados en `apks/`:**
   ```powershell
   & $adb install -r .\apks\app_nativa_compose-debug.apk
   & $adb install -r .\apks\hello_ar_kotlin-debug.apk
   ```

---

## 5. Dificultades Encontradas y Soluciones

1. **Incompatibilidad de `compileSdk` con Compose BOM `2026.09.00`:**
   - *Problema:* Al compilar `app_nativa_compose` con `compileSdk = 36`, la tarea `:app:checkDebugAarMetadata` falló porque las bibliotecas de Jetpack Compose `1.12.1` exigen `compileSdk >= 37`.
   - *Solución:* Se actualizó `compileSdk = 37` en `app/build.gradle.kts` (manteniendo `minSdk = 24` y `targetSdk = 36`), logrando una compilación limpia sin advertencias.
2. **Migración de `hello_ar_kotlin` a AGP `9.3.1` y Gradle `9.5.0` con JDK 25:**
   - *Problema:* El proyecto base incluía `android.enableJetifier=true` en `gradle.properties`, el atributo `package="..."` obsoleto en `AndroidManifest.xml`, la sintaxis antigua `rootProject.buildDir` en `build.gradle` y dependencias manuales `kotlin-stdlib` que chocaban con el compilador Kotlin integrado en AGP `9.3.1` (error de versión de metadatos `2.4.0` vs `2.2.0`).
   - *Solución:* Se eliminó Jetifier, el atributo `package` del manifiesto (conservando `namespace` en `app/build.gradle`) y las líneas manuales de `kotlin-stdlib` (dejando que AGP 9 gestione la versión compatible), actualizando el wrapper a Gradle `9.5.0`, AGP `9.3.1` y `tasks.register('clean', Delete)`.
3. **Conflicto de `adb` en el `PATH` y ausencia de `ANDROID_HOME`:**
   - *Problema:* En el equipo, el comando global `adb` resolvía a la copia empaquetada con `scrcpy` en lugar de `platform-tools`, y `ANDROID_HOME` no estaba definido como variable de entorno.
   - *Solución:* Se configuró explícitamente `sdk.dir` en `local.properties` para ambos proyectos y se documentó el uso directo de `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`.
4. **Sincronización segura entre el hilo UI y el hilo OpenGL en ARCore:**
   - *Problema:* Llamar a `anchor.detach()` o modificar `wrappedAnchors` directamente desde el `OnClickListener` del botón "Limpiar" puede causar condiciones de carrera con `onDrawFrame`.
   - *Solución:* Se utilizó una bandera `@Volatile` (`clearAnchorsRequested`) procesada dentro del hilo de renderizado (`onDrawFrame`), actualizando el HUD de vuelta en `runOnUiThread`.

---

## 6. Evidencias y Video Demostrativo

### Video demostrativo (máx. 2 minutos)
- **Enlace al video:** `[PENDIENTE: pega aquí el enlace de YouTube / Drive / Loom del video de <= 2 min]`

### Capturas de pantalla
Consulta [evidencias/README.md](./evidencias/README.md) para el detalle de cada captura.

#### Fase 1 — Configuración del entorno (`evidencias/entorno/`)

- **SDK Platforms (`API 34–37.0`):**  
  ![SDK Platforms](./evidencias/entorno/01_sdk_manager_platforms.png)
- **SDK Tools (Build Tools, Platform Tools / ADB, Emulator):**  
  ![SDK Tools](./evidencias/entorno/02_sdk_manager_tools.png)
- **JDK, Gradle Wrapper y versiones del proyecto:**  
  ![JDK y Gradle](./evidencias/entorno/03_project_structure_jdk_gradle.png)
- **Dispositivo físico detectado por ADB y soporte ARCore:**  
  ![Dispositivo ADB y ARCore](./evidencias/entorno/04_adb_dispositivo_detectado.png)

#### Fase 2 — App Nativa Kotlin + Jetpack Compose (`evidencias/app_nativa/`)

| Pantalla principal | Acción visible ejecutada | Segunda pantalla (Detalle) |
| :---: | :---: | :---: |
| ![Pantalla principal](./evidencias/app_nativa/01_pantalla_principal.png) | ![Acción visible](./evidencias/app_nativa/02_accion_visible.png) | ![Segunda pantalla](./evidencias/app_nativa/03_segunda_pantalla_detalle.png) |

#### Fase 3 — ARCore Hello AR personalizado (`evidencias/arcore/`)

| Detección de planos | Objeto 3D anclado + HUD | Personalización de color 3D |
| :---: | :---: | :---: |
| ![Detección de planos](./evidencias/arcore/01_deteccion_planos.png) | ![Objeto 3D anclado](./evidencias/arcore/02_objeto_3d_anclado.png) | ![Personalización de color](./evidencias/arcore/03_personalizacion_color.png) |

---

## 7. Preguntas de Reflexión

1. **¿Qué diferencias encontró entre el desarrollo nativo y Flutter e Ionic?**  
   El desarrollo nativo en Android con Kotlin y Jetpack Compose compila directamente contra las APIs oficiales del sistema y ofrece acceso inmediato y sin puentes (*bridges* ni *plugins* intermedios) a capacidades de bajo nivel como OpenGL ES, Camera2 y ARCore, a cambio de mantener una base de código específica para Android. Flutter renderiza su propia interfaz multiplataforma mediante un motor gráfico (Impeller/Skia) logrando alto rendimiento y un solo código para Android/iOS, mientras que Ionic encapsula tecnologías web (HTML/CSS/JS) dentro de un WebView con plugins nativos (Capacitor), lo que acelera el desarrollo web-móvil pero añade una capa adicional frente a gráficos 3D o AR en tiempo real.

2. **¿Qué función cumplen Gradle y Android SDK?**  
   **Gradle** (junto con el Android Gradle Plugin) automatiza la construcción del proyecto: resuelve y descarga dependencias, compila código Kotlin/Java, procesa recursos XML/Compose, ejecuta pruebas unitarias y empaqueta/firma el archivo APK o AAB final. El **Android SDK** provee las bibliotecas de plataforma (`android.jar` por nivel de API), las herramientas de compilación (`Build Tools` como `aapt2`, `d8`, `zipalign`), la depuración y comunicación con dispositivos (`Platform Tools` / `ADB`) y el emulador.

3. **¿Qué sensores utiliza una aplicación de realidad aumentada?**  
   Principalmente la **cámara RGB** (para capturar fotogramas y extraer puntos característicos visuales) y la **IMU** (*Inertial Measurement Unit*), compuesta por el **acelerómetro** (aceleración lineal y gravedad) y el **giroscopio** (velocidad angular/rotación). Opcionalmente, en dispositivos compatibles, también emplea sensores de **profundidad (ToF / LiDAR / Depth API)**, **magnetómetro** (brújula) y **GPS** para experiencias geoespaciales.

4. **¿Qué función cumple ARCore?**  
   **ARCore** es el SDK de Google que integra la visión por computador y la fusión de sensores (VIO — *Visual-Inertial Odometry*) para que el teléfono entienda su entorno físico en tiempo real. Sus funciones principales son: **seguimiento de movimiento** (estimación de la pose 6DoF de la cámara), **comprensión del entorno** (detección de planos horizontales/verticales y nube de puntos), **anclaje espacial** (mantener objetos 3D fijos en el mundo real), **estimación de iluminación** (Environmental HDR) y **oclusión por profundidad** (Depth API).

5. **¿Qué aplicación empresarial podría desarrollar utilizando realidad aumentada?**  
   Un **asistente AR de mantenimiento e inspección industrial en campo**: al apuntar el teléfono hacia un tablero eléctrico, bomba o maquinaria, la aplicación detecta las superficies y ancla sobre el equipo instrucciones paso a paso, indicadores visuales de válvulas o componentes críticos, checklists interactivos y alertas de seguridad en tiempo real, reduciendo errores operativos y tiempos de capacitación del personal técnico.

---

## 8. Publicación en GitHub

```powershell
cd C:\Users\VICTUS\Desktop\Flutter\taller_01_android_arcore
git add .
git commit -m "Taller 01: App nativa Kotlin/Compose + ARCore Hello AR personalizado"
git remote add origin https://github.com/Eduxrd-o/taller-01-android-arcore.git
git push -u origin main
```
