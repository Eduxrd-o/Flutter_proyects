# Proyectos de Flutter — Desarrollo de Aplicaciones Móviles

Repositorio de prácticas y proyectos desarrollados en **Flutter y Dart** para la materia de **Desarrollo de Aplicaciones Móviles** de la **Escuela Politécnica Nacional**.

Cada carpeta corresponde a un proyecto independiente con su propio `README.md` donde se detalla su propósito, estructura, tecnologías utilizadas, capturas de pantalla y guía de ejecución.

---

## Proyectos

| #   | Proyecto                                         | Descripción                                                                          | Novedad                                                |
| --- | ------------------------------------------------ | ------------------------------------------------------------------------------------ | ------------------------------------------------------ |
| 7   | [`Taller 01: Android Nativo y ARCore`](./taller_01_android_arcore/) | App nativa en Kotlin + Jetpack Compose y experiencia ARCore Hello AR personalizada con HUD en español y tinte 3D. | Kotlin, Jetpack Compose, Navigation, ARCore, OpenGL ES |
| 6   | [`Crash SOS`](./crash_sos/)                      | Aplicativo móvil multi-sensor de detección de impactos, cuenta regresiva SOS, ficha ICE y hospitales OSM. | sensors_plus, geolocator, MethodChannel, OSM, Keystore |
| 5   | [`GraviPulse`](./gravipulse/)   | Videojuego móvil multi-sensor de física 2D con 6 etapas y modo Rotación Infinita.    | sensors_plus, CustomPainter, Física 2D, SharedPrefs    |
| 4   | [`Namer App`](./namer_app/)                      | Generador de combinaciones de palabras en español con lista de favoritos adaptable.  | Provider, ChangeNotifier, NavigationRail               |
| 3   | [`Rolodex`](./rolodex/)                          | Agenda de contactos estilo iOS con grupos, índice alfabético y vista responsiva.     | Cupertino UI, LayoutBuilder, Slivers                   |
| 2   | [`Wikipedia Reader`](./wikipedia_reader/)        | Lector de artículos aleatorios de Wikipedia en español consumiendo su API REST.      | HTTP, REST API, MVVM, ListenableBuilder                |
| 1   | [`Birdle`](./birdle/)                            | Juego de adivinanza de palabras de 5 letras en español (estilo Wordle).              | Flutter, Dart, material_ui, AnimatedContainer          |

---

## Ejecución rápida

Para ejecutar cualquiera de los proyectos localmente:

```bash
cd <carpeta_del_proyecto>
flutter pub get
flutter run
```

> **Nota (monorepo):** Si ya clonaste el repositorio general de la materia (`Apps_GR1`), esta colección se encuentra en `src/Semana_11/Clase_20/FT_projects`: ejecuta `cd src/Semana_11/Clase_20/FT_projects/<carpeta_del_proyecto>`, luego `flutter pub get` y `flutter run`.

---

## Autores

Desarrollado por:

- **Eduardo Ganchala** ([@Eduxrd-o](https://github.com/Eduxrd-o)) · EPN · Periodo 2026B
- **Josué Ortiz** ([@NW08](https://github.com/NW08)) · Colaborador en `crash_sos` · EPN · Periodo 2026B
