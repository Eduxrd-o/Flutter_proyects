import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/game_controller.dart';
import '../levels/level_catalog.dart';
import '../models/game_models.dart';
import '../models/runtime_entities.dart';
import '../services/progress_service.dart';
import '../services/sensor_service.dart';
import '../theme/app_theme.dart';
import '../widgets/arena_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.initialLevel,
    required this.sensorService,
    required this.progressService,
  });

  final LevelDefinition initialLevel;
  final SensorService sensorService;
  final ProgressService progressService;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final GameController _controller;
  late final Ticker _ticker;
  StreamSubscription<void>? _empSub;
  Duration _lastTick = Duration.zero;
  bool _resultSaved = false;

  @override
  void initState() {
    super.initState();
    _controller = GameController(onEvent: _handleGameEvent);
    _controller.loadLevel(widget.initialLevel);

    widget.sensorService.start();
    widget.sensorService.calibrate();

    _empSub = widget.sensorService.onEmpPulse.listen((_) {
      _controller.triggerEmpPulse();
    });

    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final double dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    _controller.update(dt, widget.sensorService.snapshot);
  }

  void _handleGameEvent(GameEvent event) {
    switch (event) {
      case GameEvent.wallBounce:
        HapticFeedback.selectionClick();
      case GameEvent.coreCollected:
        HapticFeedback.lightImpact();
      case GameEvent.phaseCoreCollected:
      case GameEvent.wallDestroyed:
      case GameEvent.droneStunned:
      case GameEvent.portalWarp:
      case GameEvent.exitUnlocked:
        HapticFeedback.mediumImpact();
      case GameEvent.empFired:
      case GameEvent.damageTaken:
        HapticFeedback.heavyImpact();
      case GameEvent.levelWon:
        HapticFeedback.heavyImpact();
        _saveCampaignWin();
      case GameEvent.levelLost:
        HapticFeedback.vibrate();
        _saveEndlessIfApplicable();
      case GameEvent.endlessWaveCleared:
        HapticFeedback.heavyImpact();
        final int nextWave = _controller.endlessWave + 1;
        widget.progressService.recordEndlessResult(
          score: _controller.score,
          wave: _controller.endlessWave,
        );
        _controller.loadLevel(
          LevelCatalog.generateEndlessWave(nextWave),
          preserveEndlessProgress: true,
        );
    }
  }

  void _saveCampaignWin() {
    if (_resultSaved || _controller.level.isEndless) return;
    _resultSaved = true;
    widget.progressService.recordLevelWin(
      levelId: _controller.level.id,
      score: _controller.score,
      stars: _controller.starsEarned,
    );
  }

  void _saveEndlessIfApplicable() {
    if (_resultSaved || !_controller.level.isEndless) return;
    _resultSaved = true;
    widget.progressService.recordEndlessResult(
      score: _controller.score,
      wave: _controller.endlessWave,
    );
  }

  void _loadNextCampaignLevel() {
    final int currentId = _controller.level.id;
    final int nextIndex = LevelCatalog.campaignLevels.indexWhere(
      (l) => l.id == currentId + 1,
    );
    if (nextIndex == -1) {
      Navigator.of(context).pop();
      return;
    }
    _resultSaved = false;
    _controller.loadLevel(LevelCatalog.campaignLevels[nextIndex]);
    widget.sensorService.calibrate();
  }

  void _restartCurrent() {
    _resultSaved = false;
    if (_controller.level.isEndless) {
      _controller.loadLevel(LevelCatalog.generateEndlessWave(1));
    } else {
      _controller.restart();
    }
    widget.sensorService.calibrate();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _empSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_controller, widget.sensorService]),
          builder: (context, _) {
            return Column(
              children: [
                _buildTopHud(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: ArenaBounds.aspectRatio,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _controller.exitUnlocked
                                      ? AppColors.emerald
                                      : AppColors.cyan.withValues(alpha: 0.55),
                                  width: 2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: CustomPaint(
                                  painter: ArenaPainter(
                                    controller: _controller,
                                    sensor: widget.sensorService.snapshot,
                                  ),
                                ),
                              ),
                            ),
                            _buildBannerOverlay(),
                            if (_controller.status == GameStatus.paused)
                              _buildPauseOverlay(),
                            if (_controller.status == GameStatus.won)
                              _buildWinOverlay(),
                            if (_controller.status == GameStatus.lost)
                              _buildLoseOverlay(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _buildBottomSensorBar(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopHud() {
    final bool lowTime = _controller.timeRemaining <= 10;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          // Vidas
          Row(
            children: List.generate(
              GameController.maxLives,
              (i) => Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(
                  i < _controller.lives
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: i < _controller.lives
                      ? AppColors.danger
                      : AppColors.textSecondary,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Estrellas / Reliquias
          _HudBadge(
            icon: Icons.star,
            color: _controller.exitUnlocked
                ? AppColors.gold
                : AppColors.steelGreen,
            text:
                '${_controller.collectedCoresCount}/${_controller.totalCores}',
          ),
          const Spacer(),
          // Puntaje y combo
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${_controller.score} pts',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
              if (_controller.comboCount > 1)
                Text(
                  'COMBO x${_controller.comboCount}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.gold,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          // Temporizador
          _HudBadge(
            icon: Icons.timer_outlined,
            color: lowTime ? AppColors.danger : AppColors.gold,
            text: '${_controller.timeRemaining.ceil()}s',
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: _controller.togglePause,
            icon: const Icon(Icons.pause_circle_outline, color: AppColors.cyan),
            tooltip: 'Pausa',
          ),
        ],
      ),
    );
  }

  Widget _buildBottomSensorBar() {
    final bool empReady = _controller.isEmpReady;
    final sensor = widget.sensorService.snapshot;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _controller.level.hint,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              // Barra + boton tactil auxiliar del Pulso EMP (Giroscopio)
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: empReady ? _controller.triggerEmpPulse : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: empReady
                          ? AppColors.magenta.withValues(alpha: 0.22)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: empReady
                            ? AppColors.magenta
                            : AppColors.textSecondary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              empReady
                                  ? 'GOLDEN SPIN LISTO (Gira)'
                                  : 'Cargando Golden Spin',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: empReady
                                    ? AppColors.gold
                                    : AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              '${(_controller.empEnergy * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _controller.empEnergy,
                            minHeight: 5,
                            backgroundColor: AppColors.background,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              empReady ? AppColors.gold : AppColors.steelGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Mini Brujula Magnetica
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _controller.magneticBonusActive
                        ? AppColors.gold
                        : AppColors.cyan.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Transform.rotate(
                      angle: _controller.radarAngleRad + math.pi / 2,
                      child: Icon(
                        Icons.navigation,
                        size: 18,
                        color: _controller.magneticBonusActive
                            ? AppColors.gold
                            : AppColors.cyan,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${sensor.magneticHeadingDeg.toStringAsFixed(0)}°',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Calibracion rapida en vivo
              IconButton.filledTonal(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  widget.sensorService.calibrate();
                },
                icon: const Icon(Icons.my_location, size: 20),
                tooltip: 'Calibrar punto cero',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBannerOverlay() {
    final String? msg = _controller.bannerMessage;
    return Positioned(
      top: 14,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: msg != null ? 1.0 : 0.0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cyan),
              ),
              child: Text(
                msg ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 1.2,
                  color: AppColors.cyan,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return _OverlayModal(
      title: 'PAUSA',
      subtitle: _controller.level.name,
      accent: AppColors.cyan,
      actions: [
        ElevatedButton.icon(
          onPressed: _controller.togglePause,
          icon: const Icon(Icons.play_arrow),
          label: const Text('CONTINUAR'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () {
            HapticFeedback.mediumImpact();
            widget.sensorService.calibrate();
            _controller.togglePause();
          },
          icon: const Icon(Icons.my_location),
          label: const Text('CALIBRAR Y CONTINUAR'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _restartCurrent,
          icon: const Icon(Icons.refresh),
          label: const Text('REINICIAR'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('SALIR AL MENU'),
        ),
      ],
    );
  }

  Widget _buildWinOverlay() {
    final bool hasNext = LevelCatalog.campaignLevels.any(
      (l) => l.id == _controller.level.id + 1,
    );
    final String winTitle = _controller.starsEarned == 3
        ? 'ARIGATO, GYRO!'
        : 'NYO-HO! ETAPA SUPERADA';
    return _OverlayModal(
      title: winTitle,
      subtitle: 'Puntaje final: ${_controller.score} pts',
      accent: AppColors.gold,
      headerExtra: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 1; i <= 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                i <= _controller.starsEarned ? Icons.star : Icons.star_border,
                size: 38,
                color: i <= _controller.starsEarned
                    ? AppColors.gold
                    : AppColors.textSecondary,
              ),
            ),
        ],
      ),
      actions: [
        if (hasNext)
          ElevatedButton.icon(
            onPressed: _loadNextCampaignLevel,
            icon: const Icon(Icons.arrow_forward),
            label: const Text('SIGUIENTE ETAPA'),
          ),
        if (hasNext) const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _restartCurrent,
          icon: const Icon(Icons.replay),
          label: const Text('REPETIR ETAPA'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('VOLVER A ETAPAS'),
        ),
      ],
    );
  }

  Widget _buildLoseOverlay() {
    final String subtitle = _controller.level.isEndless
        ? 'Tramo #${_controller.endlessWave} • ${_controller.score} pts'
        : 'Puntaje alcanzado: ${_controller.score} pts';
    return _OverlayModal(
      title: 'CAIDO EN LA CARRERA',
      subtitle: subtitle,
      accent: AppColors.danger,
      actions: [
        ElevatedButton.icon(
          onPressed: _restartCurrent,
          icon: const Icon(Icons.refresh),
          label: const Text('REINTENTAR'),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('SALIR'),
        ),
      ],
    );
  }
}

class _HudBadge extends StatelessWidget {
  const _HudBadge({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayModal extends StatelessWidget {
  const _OverlayModal({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.actions,
    this.headerExtra,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final Widget? headerExtra;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background.withValues(alpha: 0.82),
      child: Center(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: accent, width: 1.8),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                if (headerExtra != null) ...[
                  const SizedBox(height: 14),
                  headerExtra!,
                ],
                const SizedBox(height: 18),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
