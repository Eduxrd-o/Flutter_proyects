# Wikipedia Reader (Español)

Aplicación móvil y multiplataforma en **Flutter y Dart** que consulta y presenta artículos aleatorios de **Wikipedia en español** mediante su API REST oficial.

---

## Propósito y funcionalidades

- **Consumo de API REST:** Obtiene resúmenes aleatorios desde `https://es.wikipedia.org/api/rest_v1/page/random/summary` con decodificación UTF-8.
- **Arquitectura MVVM ligera:** Separa el acceso a datos (`ArticleModel`), el estado y lógica de carga (`ArticleViewModel` con `ChangeNotifier`) y la vista reactiva (`ArticleView` con `ListenableBuilder`).
- **Manejo de estados con Dart 3:** Utiliza *pattern matching* sobre tuplas `(isLoading, summary, error)` para renderizar indicador de carga, errores o el artículo completo con imagen, título, descripción y extracto.

---

## Estructura del proyecto

```text
wikipedia_reader/
├── lib/
│   ├── main.dart     # ArticleModel, ArticleViewModel y vistas del lector
│   └── summary.dart  # Modelos JSON (Summary, TitlesSet, ImageFile) con pattern matching
└── pubspec.yaml
```

---

## Tecnologías utilizadas

- **Flutter** & **Dart** (`^3.14.0`)
- **`http`** (`^1.6.0`) — Peticiones HTTP a la API REST de Wikipedia
- **`material_ui`** (`^1.1.0`)
- Conceptos: Patrón MVVM, `ChangeNotifier`, `ListenableBuilder`, deserialización JSON con patrones de Dart 3.

---

## Guía de ejecución

```bash
cd wikipedia_reader
flutter pub get
flutter run
```

---

## Capturas de pantalla

| Artículo aleatorio 1 | Artículo aleatorio 2 |
| :---: | :---: |
| ![Wikipedia artículo 1](../capturas/03_wikipedia_articulo_1.png) | ![Wikipedia artículo 2](../capturas/04_wikipedia_articulo_2.png) |
