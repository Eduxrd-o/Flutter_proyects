import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../levels/level_catalog.dart';

/// Gestiona la persistencia local de niveles desbloqueados, estrellas y records.
class ProgressService extends ChangeNotifier {
  static const String _keyUnlockedLevel = 'gp_unlocked_level';
  static const String _keyEndlessScore = 'gp_endless_best_score';
  static const String _keyEndlessWave = 'gp_endless_best_wave';
  static const String _keySensitivity = 'gp_sensor_sensitivity';

  int _highestUnlockedLevel = 1;
  int get highestUnlockedLevel => _highestUnlockedLevel;

  int _endlessBestScore = 0;
  int get endlessBestScore => _endlessBestScore;

  int _endlessBestWave = 0;
  int get endlessBestWave => _endlessBestWave;

  double _savedSensitivity = 1.0;
  double get savedSensitivity => _savedSensitivity;

  final Map<int, int> _starsByLevel = <int, int>{};
  final Map<int, int> _bestScoreByLevel = <int, int>{};

  int starsForLevel(int levelId) => _starsByLevel[levelId] ?? 0;
  int bestScoreForLevel(int levelId) => _bestScoreByLevel[levelId] ?? 0;

  int get totalStars =>
      _starsByLevel.values.fold<int>(0, (sum, value) => sum + value);

  int get maxPossibleStars => LevelCatalog.campaignLevels.length * 3;

  bool isLevelUnlocked(int levelId) => levelId <= _highestUnlockedLevel;

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      _highestUnlockedLevel = prefs.getInt(_keyUnlockedLevel) ?? 1;
      _endlessBestScore = prefs.getInt(_keyEndlessScore) ?? 0;
      _endlessBestWave = prefs.getInt(_keyEndlessWave) ?? 0;
      _savedSensitivity = (prefs.getDouble(_keySensitivity) ?? 1.0).clamp(
        0.6,
        1.8,
      );

      _starsByLevel.clear();
      _bestScoreByLevel.clear();
      for (final level in LevelCatalog.campaignLevels) {
        _starsByLevel[level.id] = prefs.getInt('gp_stars_${level.id}') ?? 0;
        _bestScoreByLevel[level.id] = prefs.getInt('gp_score_${level.id}') ?? 0;
      }
      notifyListeners();
    } catch (_) {
      // Mantiene valores por defecto si el plugin no esta disponible en pruebas.
    }
  }

  Future<void> recordLevelWin({
    required int levelId,
    required int score,
    required int stars,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int maxLevel = LevelCatalog.campaignLevels.length;

    if (levelId >= _highestUnlockedLevel && levelId < maxLevel) {
      _highestUnlockedLevel = levelId + 1;
      await prefs.setInt(_keyUnlockedLevel, _highestUnlockedLevel);
    }

    final int prevStars = starsForLevel(levelId);
    if (stars > prevStars) {
      _starsByLevel[levelId] = stars;
      await prefs.setInt('gp_stars_$levelId', stars);
    }

    final int prevScore = bestScoreForLevel(levelId);
    if (score > prevScore) {
      _bestScoreByLevel[levelId] = score;
      await prefs.setInt('gp_score_$levelId', score);
    }

    notifyListeners();
  }

  Future<void> recordEndlessResult({
    required int score,
    required int wave,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (score > _endlessBestScore) {
      _endlessBestScore = score;
      await prefs.setInt(_keyEndlessScore, score);
    }
    if (wave > _endlessBestWave) {
      _endlessBestWave = wave;
      await prefs.setInt(_keyEndlessWave, wave);
    }
    notifyListeners();
  }

  Future<void> saveSensitivity(double value) async {
    _savedSensitivity = value.clamp(0.6, 1.8);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keySensitivity, _savedSensitivity);
    notifyListeners();
  }

  Future<void> resetProgress() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUnlockedLevel);
    await prefs.remove(_keyEndlessScore);
    await prefs.remove(_keyEndlessWave);
    for (final level in LevelCatalog.campaignLevels) {
      await prefs.remove('gp_stars_${level.id}');
      await prefs.remove('gp_score_${level.id}');
    }
    _highestUnlockedLevel = 1;
    _endlessBestScore = 0;
    _endlessBestWave = 0;
    _starsByLevel.clear();
    _bestScoreByLevel.clear();
    notifyListeners();
  }
}
