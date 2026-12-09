/// Lógica del juego y modelos de datos para Birdle en español,
/// un juego de adivinanza de palabras de cinco letras similar a Wordle.
library;

import 'dart:collection';
import 'dart:math';

/// Resultado de evaluar una [Letter] de un intento contra la palabra secreta.
enum HitType {
  /// La letra aún no ha sido evaluada.
  none,

  /// La letra coincide en la misma posición con la palabra secreta.
  hit,

  /// La letra está en la palabra secreta, pero en otra posición.
  partial,

  /// La letra no aparece en la palabra secreta.
  miss,
}

/// Un carácter emparejado con su [HitType] frente a la palabra secreta.
typedef Letter = ({String char, HitType type});

/// Normaliza una cadena a minúsculas y elimina tildes manteniendo la ñ.
String normalizeSpanish(String input) {
  const replacements = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
  };
  final lower = input.trim().toLowerCase();
  final buffer = StringBuffer();
  for (final codeUnit in lower.runes) {
    final ch = String.fromCharCode(codeUnit);
    buffer.write(replacements[ch] ?? ch);
  }
  return buffer.toString();
}

/// Expresión regular para validar cualquier palabra de 5 letras en español.
final RegExp _spanishFiveLetterWord = RegExp(r'^[a-zñ]{5}$');

/// Diccionario de palabras de 5 letras en español usadas como palabras secretas.
const List<String> legalWords = [
  'local',
  'mundo',
  'juego',
  'cielo',
  'playa',
  'libro',
  'perro',
  'nubes',
  'fuego',
  'tigre',
  'silla',
  'plaza',
  'verde',
  'carta',
  'piano',
  'campo',
  'barco',
  'torre',
  'llave',
  'reloj',
  'papel',
  'dulce',
  'monte',
  'salud',
  'sueno',
  'clase',
  'grupo',
  'valor',
  'canto',
  'brisa',
  'flota',
  'grano',
  'hojas',
  'islas',
  'luces',
  'marco',
  'norte',
  'orden',
  'padre',
  'queso',
  'radio',
  'sabor',
  'tarde',
  'union',
  'viaje',
  'zorro',
  'arbol',
  'movil',
  'clave',
  'ritmo',
  'brazo',
  'color',
  'diosa',
  'enero',
  'fruta',
  'gente',
  'hielo',
  'ideas',
  'joven',
  'lagos',
  'madre',
  'nieve',
  'oeste',
  'punto',
  'reina',
  'selva',
  'techo',
  'vuelo',
];

/// Palabras adicionales aceptadas (además de cualquier palabra válida de 5 letras).
const List<String> legalGuesses = [
  'casas',
  'gatos',
  'autos',
  'avion',
  'mesas',
  'aguas',
  'aires',
  'horas',
  'dias',
  'noche',
  'pista',
  'forma',
  'letra',
  'texto',
  'datos',
  'redes',
  'cable',
  'motor',
  'notas',
  'obras',
];

/// Todas las palabras registradas en el diccionario base.
const List<String> allLegalGuesses = [...legalWords, ...legalGuesses];

/// Máquina de estados para una partida de Birdle.
class Game {
  Game({this.maxGuesses = 5, this.seed}) {
    resetGame();
  }

  /// Número máximo de intentos permitidos.
  final int maxGuesses;

  /// Semilla opcional para pruebas deterministas.
  final int? seed;

  late Word _wordToGuess;
  late List<Word> _guesses;

  /// Lista de intentos del tablero (siempre de longitud [maxGuesses]).
  List<Word> get guesses => _guesses;

  /// La palabra secreta actual en texto plano.
  String get hiddenWord => _wordToGuess.map((l) => l.char).join();

  /// Último intento enviado.
  Word get previousGuess {
    final index = activeIndex;
    if (index == -1) return _guesses.last;
    if (index == 0) return Word.empty();
    return _guesses[index - 1];
  }

  /// Índice de la siguiente fila libre o `-1` si se llenó el tablero.
  int get activeIndex => _guesses.indexWhere((word) => word.isEmpty);

  /// Intentos restantes.
  int get guessesRemaining {
    if (activeIndex == -1) return 0;
    return maxGuesses - activeIndex;
  }

  /// Si el último intento coincidió exactamente con la palabra secreta.
  bool get didWin {
    if (_guesses.first.isEmpty) return false;
    for (final letter in previousGuess) {
      if (letter.type != HitType.hit) return false;
    }
    return true;
  }

  /// Si se agotaron los intentos sin ganar.
  bool get didLose => guessesRemaining == 0 && !didWin;

  /// Si la partida terminó (ganada o perdida).
  bool get isGameOver => didWin || didLose;

  /// Inicia una nueva ronda con una nueva palabra secreta.
  void resetGame() {
    _wordToGuess = _generateInitialWord(seed);
    _guesses = List<Word>.filled(maxGuesses, Word.empty());
  }

  /// Evalúa [guess], guarda el resultado en [guesses] y lo retorna.
  Word guess(String guess) {
    final normalized = normalizeSpanish(guess);
    final result = matchGuessOnly(normalized);
    addGuessToList(result);
    return result;
  }

  /// Verifica si [guess] es una palabra válida de 5 letras en español.
  bool isLegalGuess(String guess) {
    final normalized = normalizeSpanish(guess);
    return _spanishFiveLetterWord.hasMatch(normalized);
  }

  /// Evalúa [guess] contra la palabra secreta sin avanzar el estado.
  Word matchGuessOnly(String guess) =>
      Word.fromString(normalizeSpanish(guess)).evaluateGuess(_wordToGuess);

  /// Almacena [guess] en la siguiente posición libre.
  void addGuessToList(Word guess) {
    final guessIndex = activeIndex;
    if (guessIndex == -1) {
      throw StateError('No quedan intentos disponibles.');
    }
    _guesses[guessIndex] = guess;
  }

  static Word _generateInitialWord(int? seed) =>
      seed == null ? Word.random() : Word.fromSeed(seed);
}

/// Palabra de cinco letras conformada por [Letter] con su [HitType].
class Word with IterableMixin<Letter> {
  Word(this._letters);

  factory Word.empty() =>
      Word(List<Letter>.filled(5, (char: '', type: HitType.none)));

  factory Word.fromString(String guess) {
    final normalized = normalizeSpanish(guess);
    if (normalized.length != 5) {
      throw ArgumentError.value(
        guess,
        'guess',
        'La palabra debe tener exactamente 5 letras.',
      );
    }
    return Word([
      for (final char in normalized.split('')) (char: char, type: HitType.none),
    ]);
  }

  factory Word.random() {
    final random = Random();
    final word = legalWords[random.nextInt(legalWords.length)];
    return Word.fromString(word);
  }

  factory Word.fromSeed(int seed) {
    final random = Random(seed);
    final word = legalWords[random.nextInt(legalWords.length)];
    return Word.fromString(word);
  }

  final List<Letter> _letters;

  @override
  Iterator<Letter> get iterator => _letters.iterator;

  @override
  bool get isEmpty => _letters.every((letter) => letter.char.isEmpty);

  @override
  bool get isNotEmpty => !isEmpty;

  Letter operator [](int index) => _letters[index];

  bool get isLegalGuess {
    final text = _letters.map((l) => l.char).join();
    return _spanishFiveLetterWord.hasMatch(text);
  }

  /// Evalúa cada letra frente a [hiddenWord] respetando multiplicidades.
  Word evaluateGuess(Word hiddenWord) {
    final result = List<Letter>.from(_letters);
    final unmatchedHiddenLetterCounts = <String, int>{};

    for (var i = 0; i < length; i++) {
      final guessChar = this[i].char;
      final hiddenChar = hiddenWord[i].char;
      if (guessChar == hiddenChar) {
        result[i] = (char: guessChar, type: HitType.hit);
      } else {
        final unmatchedCount = unmatchedHiddenLetterCounts[hiddenChar] ?? 0;
        unmatchedHiddenLetterCounts[hiddenChar] = unmatchedCount + 1;
      }
    }

    for (var i = 0; i < length; i++) {
      if (result[i].type == HitType.hit) continue;

      final guessChar = this[i].char;
      final unmatchedCount = unmatchedHiddenLetterCounts[guessChar] ?? 0;
      final isPartial = unmatchedCount > 0;
      if (isPartial) {
        unmatchedHiddenLetterCounts[guessChar] = unmatchedCount - 1;
      }

      result[i] = (
        char: guessChar,
        type: isPartial ? HitType.partial : HitType.miss,
      );
    }

    return Word(result);
  }
}
