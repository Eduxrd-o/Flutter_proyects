# Rolodex

Aplicación de gestión y visualización de contactos inspirada en el diseño nativo de **iOS (Cupertino)**, con soporte para listas/grupos de contactos y diseño adaptativo entre pantallas de escritorio y dispositivos móviles.

---

## Propósito y funcionalidades

- **Diseño adaptativo (`LayoutBuilder`):**
  - **Escritorio / Tablet (`> 600 px`):** Vista dividida (*master-detail*) con barra lateral de grupos y detalle de contactos lado a lado.
  - **Móvil (`<= 600 px`):** Navegación por pila con `CupertinoPageRoute` desde las listas hacia los contactos.
- **Agrupación e índice alfabético:** Organiza los contactos en grupos (*Todos en iPhone*, *Amigos*, *Trabajo*) y los ordena automáticamente por apellido y nombre utilizando `SplayTreeMap`.
- **Componentes nativos Cupertino:** Incorpora `CupertinoSliverNavigationBar.search`, `CupertinoSearchTextField`, `CupertinoListSection.insetGrouped` y reactividad mediante `ValueListenableBuilder`.

---

## Estructura del proyecto

```text
rolodex/
├── lib/
│   ├── data/
│   │   ├── contact.dart          # Modelo Contact y colección de contactos de ejemplo
│   │   └── contact_group.dart    # Modelo ContactGroup, ordenamiento alfabético y notifier
│   ├── screens/
│   │   ├── adaptive_layout.dart  # Disposición responsiva (escritorio vs móvil)
│   │   ├── contact_groups.dart   # Lista y barra lateral de grupos de contactos
│   │   └── contacts.dart         # Vista detallada con barra de búsqueda y secciones A-Z
│   └── main.dart                 # Punto de entrada CupertinoApp y tema claro/oscuro
└── pubspec.yaml
```

---

## Tecnologías utilizadas

- **Flutter** & **Dart** (`^3.14.0`)
- **`cupertino_ui`** (`^1.1.8`) & **`cupertino_icons`** (`^2.0.0`)
- **`material_ui`** (`^1.1.0`)
- Conceptos: Diseño adaptativo (`LayoutBuilder`), `CustomScrollView` con *Slivers*, `ValueListenableBuilder` y `SplayTreeMap`.

---

## Guía de ejecución

```bash
cd rolodex
flutter pub get
flutter run
```

---

## Capturas de pantalla

| Escritorio — Todos | Escritorio — Amigos |
| :---: | :---: |
| ![Rolodex escritorio todos](../capturas/05_rolodex_escritorio_all.png) | ![Rolodex escritorio amigos](../capturas/06_rolodex_escritorio_friends.png) |

| Móvil — Grupos | Móvil — Contactos |
| :---: | :---: |
| ![Rolodex móvil grupos](../capturas/07_rolodex_movil_grupos.png) | ![Rolodex móvil contactos](../capturas/08_rolodex_movil_contactos.png) |
