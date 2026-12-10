# Namer App (Generador de Nombres)

Aplicación en **Flutter y Dart** que genera combinaciones aleatorias de sustantivos y adjetivos en español, permite marcarlas como favoritas y ofrece una interfaz adaptable a distintos tamaños de pantalla.

---

## Propósito y funcionalidades

- **Generación aleatoria en español:** Modelo personalizado `ParDePalabras` que combina listas de sustantivos y adjetivos en español.
- **Gestión de estado con `Provider`:** Centraliza el par actual y la lista de favoritos en `MyAppState` (`ChangeNotifier`), propagando cambios reactivamente a `GeneratorPage` y `FavoritesPage`.
- **Navegación responsiva:** Utiliza `LayoutBuilder` junto con `NavigationRail` para expandir automáticamente las etiquetas en pantallas anchas (`>= 600 px`) y compactarlas en pantallas móviles.

---

## Estructura del proyecto

```text
namer_app/
├── lib/
│   └── main.dart    # ParDePalabras, MyAppState (Provider), GeneratorPage, BigCard y FavoritesPage
└── pubspec.yaml
```

---

## Tecnologías utilizadas

- **Flutter** & **Dart** (`^3.14.0`)
- **`provider`** (`^6.1.5+1`) — Manejo de estado reactivo
- **`material_ui`** (`^1.1.0`)
- **`english_words`** (`^4.0.0`)
- Conceptos: `ChangeNotifierProvider`, `context.watch`, `NavigationRail`, `LayoutBuilder` y tematización con `ColorScheme.fromSeed`.

---

## Guía de ejecución

```bash
cd namer_app
flutter pub get
flutter run
```

---

## Capturas de pantalla

| Inicio | Favoritos | Vista móvil responsiva |
| :---: | :---: | :---: |
| ![Namer inicio](../capturas/09_namer_home.png) | ![Namer favoritos](../capturas/10_namer_favorites.png) | ![Namer móvil](../capturas/11_namer_movil_responsivo.png) |
