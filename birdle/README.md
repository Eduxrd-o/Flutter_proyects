# Birdle (Español)

Juego de adivinanza de palabras de cinco letras en español (estilo Wordle) desarrollado con **Flutter y Dart**.

---

## Propósito y funcionalidades

- **Diccionario en español:** Incluye palabras secretas de 5 letras en español, con normalización automática de tildes (`á, é, í, ó, ú, ü`) y soporte para la letra `ñ`.
- **Retroalimentación visual animada:** Cada casilla cambia de color mediante `AnimatedContainer` según la coincidencia:
  - **Verde (`hit`):** letra correcta en la posición correcta.
  - **Amarillo (`partial`):** letra presente en la palabra secreta, en otra posición.
  - **Gris (`miss`):** letra ausente en la palabra secreta.
- **Validación y reinicio:** Valida intentos con expresiones regulares (`^[a-zñ]{5}$`), muestra avisos con `SnackBar` y permite iniciar una nueva partida al finalizar.

---

## Estructura del proyecto

```text
birdle/
├── lib/
│   ├── game.dart    # Reglas del juego, diccionario en español y evaluación de intentos
│   └── main.dart    # Interfaz gráfica (GamePage, GuessInput y Tile animado)
└── pubspec.yaml
```

---

## Tecnologías utilizadas

- **Flutter** & **Dart** (`^3.14.0`)
- **`material_ui`** (`^1.1.0`)
- Widgets y conceptos: `StatefulWidget`, `AnimatedContainer`, `TextEditingController`, `FocusNode`, *records* (`typedef Letter`) y *switch expressions*.

---

## Guía de ejecución

```bash
cd birdle
flutter pub get
flutter run
```

---

## Capturas de pantalla

| Pantalla inicial | Partida en curso |
| :---: | :---: |
| ![Birdle inicial](../capturas/01_birdle_inicial.png) | ![Birdle jugando](../capturas/02_birdle_jugando.png) |
