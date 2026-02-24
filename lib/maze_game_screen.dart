import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'ball_controller.dart';
import 'maze_data.dart';
import 'maze_painter.dart';

/// Schermata principale del gioco labirinto.
class MazeGameScreen extends StatefulWidget {
  const MazeGameScreen({super.key});

  @override
  State<MazeGameScreen> createState() => _MazeGameScreenState();
}

class _MazeGameScreenState extends State<MazeGameScreen>
    with SingleTickerProviderStateMixin {
  // ── Controller ──────────────────────────────────────────────────────────
  final BallController _ballController = BallController();

  // ── Stato gioco ──────────────────────────────────────────────────────────
  bool _isPlaying = false;
  bool _showWin   = false;

  // ── Accelerometro ────────────────────────────────────────────────────────
  StreamSubscription<AccelerometerEvent>? _accelSub;
  double _ax = 0.0;  // accelerazione X (m/s²)
  double _ay = 0.0;  // accelerazione Y (m/s²)

  // ── Game loop ────────────────────────────────────────────────────────────
  Ticker? _ticker;
  Duration _lastElapsed = Duration.zero;

  // ── Double tap per restart ────────────────────────────────────────────────
  DateTime? _lastTapTime;
  static const Duration _doubleTapThreshold = Duration(milliseconds: 300);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _ticker?.dispose();
    _ballController.dispose();
    super.dispose();
  }

  // ── Avvio partita ──────────────────────────────────────────────────────
  void _startGame() {
    _ballController.resetBall();
    setState(() {
      _isPlaying = true;
      _showWin   = false;
    });

    // Sottoscrivi accelerometro
    _accelSub ??= accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen((event) {
      // event.x: inclinazione sinistra/destra (+x = destra)
      // event.y: inclinazione su/giù   (+y = schermo verso l'alto → pallina in su)
      // Flutter: asse Y verso il basso, quindi invertiamo y
      _ax =  event.x;
      _ay = -event.y;
    });

    _lastElapsed = Duration.zero;
    _ticker?.start();
  }

  // ── Pausa/Stop ─────────────────────────────────────────────────────────
  void _stopGame() {
    _ticker?.stop();
    _accelSub?.cancel();
    _accelSub = null;
    setState(() => _isPlaying = false);
  }

  // ── Tick del game loop ─────────────────────────────────────────────────
  void _onTick(Duration elapsed) {
    final double dt = (elapsed - _lastElapsed).inMilliseconds / 1000.0;
    _lastElapsed = elapsed;

    if (dt <= 0 || dt > 0.1) return; // salta frame anomali

    _ballController.update(_ax, _ay, dt);

    if (_ballController.hasWon) {
      _ticker?.stop();
      _accelSub?.cancel();
      _accelSub = null;
      setState(() {
        _isPlaying = false;
        _showWin   = true;
      });
    }
  }

  // ── Doppio tap → restart ──────────────────────────────────────────────
  void _handleTap() {
    final now = DateTime.now();
    if (_lastTapTime != null &&
        now.difference(_lastTapTime!) < _doubleTapThreshold) {
      _restartGame();
    }
    _lastTapTime = now;
  }

  void _restartGame() {
    if (_isPlaying) {
      _ballController.resetBall();
    } else {
      _startGame();
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0E17),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildMazeArea()),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            '🌀 Maze Ball',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (_isPlaying)
            TextButton.icon(
              onPressed: _stopGame,
              icon: const Icon(Icons.stop, color: Colors.redAccent),
              label: const Text('Stop', style: TextStyle(color: Colors.redAccent)),
            ),
        ],
      ),
    );
  }

  Widget _buildMazeArea() {
    return GestureDetector(
      onTap: _isPlaying ? _handleTap : null,
      child: Center(
        child: AspectRatio(
          aspectRatio: MazeData.cols / MazeData.rows,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  // ── Canvas labirinto ──────────────────────────────────
                  CustomPaint(
                    painter: MazePainter(
                      controller: _ballController,
                      mazeWidth:  constraints.maxWidth,
                      mazeHeight: constraints.maxHeight,
                    ),
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                  ),

                  // ── Overlay "vittoria" ────────────────────────────────
                  if (_showWin) _buildWinOverlay(),

                  // ── Hint doppio tap ────────────────────────────────────
                  if (_isPlaying)
                    Positioned(
                      bottom: 6,
                      right: 8,
                      child: Text(
                        'Doppio tap → restart',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWinOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.7),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 8),
            const Text(
              'Hai vinto!',
              style: TextStyle(
                color: Colors.greenAccent,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _startGame,
              icon: const Icon(Icons.replay),
              label: const Text('Gioca ancora'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.greenAccent,
                foregroundColor: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24, top: 12),
      child: !_isPlaying && !_showWin
          ? ElevatedButton.icon(
        onPressed: _startGame,
        icon: const Icon(Icons.play_arrow),
        label: const Text(
          'Inizia a Giocare',
          style: TextStyle(fontSize: 16),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF7C83FD),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
      )
          : const SizedBox.shrink(),
    );
  }
}