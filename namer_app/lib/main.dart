import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(const MyApp());
}

/// Modelo que representa un par aleatorio de palabras en español.
class ParDePalabras {
  const ParDePalabras(this.first, this.second);

  final String first;
  final String second;

  static final _random = Random();

  static const List<String> _sustantivos = [
    'nube',
    'rayo',
    'sol',
    'luna',
    'pulso',
    'faro',
    'brisa',
    'dato',
    'onda',
    'astro',
    'eco',
    'flujo',
    'llama',
    'aura',
    'clave',
    'mente',
    'ritmo',
    'ruta',
    'cumbre',
    'chispa',
    'estrella',
    'viento',
    'bosque',
    'mar',
    'prisma',
  ];

  static const List<String> _adjetivos = [
    'azul',
    'veloz',
    'vivo',
    'claro',
    'libre',
    'nuevo',
    'fuerte',
    'puro',
    'agil',
    'dulce',
    'alto',
    'firme',
    'real',
    'sabio',
    'verde',
    'noble',
    'suave',
    'fresco',
    'calido',
    'audaz',
    'solar',
    'eterno',
    'magno',
    'sutil',
    'bravo',
  ];

  factory ParDePalabras.random() {
    final primera = _sustantivos[_random.nextInt(_sustantivos.length)];
    final segunda = _adjetivos[_random.nextInt(_adjetivos.length)];
    return ParDePalabras(primera, segunda);
  }

  String get asLowerCase => '$first$second'.toLowerCase();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ParDePalabras &&
          first == other.first &&
          second == other.second;

  @override
  int get hashCode => Object.hash(first, second);
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MyAppState(),
      child: MaterialApp(
        title: 'Generador de Nombres',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        ),
        home: const MyHomePage(),
      ),
    );
  }
}

class MyAppState extends ChangeNotifier {
  var current = ParDePalabras.random();

  void getNext() {
    current = ParDePalabras.random();
    notifyListeners();
  }

  var favorites = <ParDePalabras>[];

  void toggleFavorite() {
    if (favorites.contains(current)) {
      favorites.remove(current);
    } else {
      favorites.add(current);
    }
    notifyListeners();
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  var selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    Widget page;
    switch (selectedIndex) {
      case 0:
        page = const GeneratorPage();
      case 1:
        page = const FavoritesPage();
      default:
        throw UnimplementedError('No hay vista para el índice $selectedIndex');
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Scaffold(
          body: Row(
            children: [
              SafeArea(
                child: NavigationRail(
                  extended: constraints.maxWidth >= 600,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.home),
                      label: Text('Inicio'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.favorite),
                      label: Text('Favoritos'),
                    ),
                  ],
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (value) {
                    setState(() {
                      selectedIndex = value;
                    });
                  },
                ),
              ),
              Expanded(
                child: Container(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: page,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class GeneratorPage extends StatelessWidget {
  const GeneratorPage({super.key});

  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();
    var pair = appState.current;

    IconData icon;
    if (appState.favorites.contains(pair)) {
      icon = Icons.favorite;
    } else {
      icon = Icons.favorite_border;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BigCard(pair: pair),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  appState.toggleFavorite();
                },
                icon: Icon(icon),
                label: const Text('Me gusta'),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  appState.getNext();
                },
                child: const Text('Siguiente'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BigCard extends StatelessWidget {
  const BigCard({super.key, required this.pair});

  final ParDePalabras pair;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.displayMedium!.copyWith(
      color: theme.colorScheme.onPrimary,
    );

    return Card(
      color: theme.colorScheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          pair.asLowerCase,
          style: style,
          semanticsLabel: '${pair.first} ${pair.second}',
        ),
      ),
    );
  }
}

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();

    if (appState.favorites.isEmpty) {
      return const Center(
        child: Text('Aún no tienes favoritos.'),
      );
    }

    final total = appState.favorites.length;
    final etiqueta = total == 1
        ? 'Tienes 1 favorito:'
        : 'Tienes $total favoritos:';

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(etiqueta),
        ),
        for (var pair in appState.favorites)
          ListTile(
            leading: const Icon(Icons.favorite),
            title: Text(pair.asLowerCase),
          ),
      ],
    );
  }
}
