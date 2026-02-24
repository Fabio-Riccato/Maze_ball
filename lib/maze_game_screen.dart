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

  // ── Scia pallina ─────────────────────────────────────────────────────────
  final List<Offset> _trail = [];
  static const int _trailMaxLength = 22;

  // ── Accelerometro ────────────────────────────────────────────────────────
  StreamSubscription<AccelerometerEvent>? _accelSub;
  double _ax = 0.0;
  double _ay = 0.0;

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
    _trail.clear();
    setState(() {
      _isPlaying = true;
      _showWin   = false;
    });

    _accelSub ??= accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen((event) {
      _ax =  event.x;
      _ay = -event.y;
    });

    _lastElapsed = Duration.zero;
    _ticker?.start();
  }

  // ── Stop ───────────────────────────────────────────────────────────────
  void _stopGame() {
    _ticker?.stop();
    _accelSub?.cancel();
    _accelSub = null;
    _trail.clear();
    setState(() => _isPlaying = false);
  }

  // ── Tick ───────────────────────────────────────────────────────────────
  void _onTick(Duration elapsed) {
    final double dt = (elapsed - _lastElapsed).inMilliseconds / 1000.0;
    _lastElapsed = elapsed;
    if (dt <= 0 || dt > 0.1) return;

    _ballController.update(_ax, _ay, dt);

    // Aggiorna scia
    _trail.add(_ballController.position);
    if (_trail.length > _trailMaxLength) _trail.removeAt(0);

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
      _trail.clear();
      if (_isPlaying) {
        _ballController.resetBall();
      } else {
        _startGame();
      }
    }
    _lastTapTime = now;
  }

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07060F),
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

  // ── Header ─────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Logo / titolo
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [Color(0xFF8B9BFF), Color(0xFFCDD3FF)],
            ).createShader(bounds),
            child: const Text(
              '◈  MAZE BALL',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
              ),
            ),
          ),

          if (_isPlaying)
            GestureDetector(
              onTap: _stopGame,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.redAccent.withOpacity(0.7)),
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.redAccent.withOpacity(0.08),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.stop_rounded, color: Colors.redAccent, size: 16),
                    SizedBox(width: 5),
                    Text('STOP',
                        style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Area labirinto ─────────────────────────────────────────────────────
  Widget _buildMazeArea() {
    return GestureDetector(
      onTap: _isPlaying ? _handleTap : null,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: AspectRatio(
            aspectRatio: MazeData.cols / MazeData.rows,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  children: [
                    // Bordo esterno luminoso attorno al labirinto
                    _buildMazeBorder(constraints),

                    // Canvas labirinto
                    Positioned.fill(
                      child: CustomPaint(
                        painter: MazePainter(
                          controller: _ballController,
                          mazeWidth:  constraints.maxWidth,
                          mazeHeight: constraints.maxHeight,
                          isPlaying:  _isPlaying,
                          trail:      List.unmodifiable(_trail),
                        ),
                        size: Size(constraints.maxWidth, constraints.maxHeight),
                      ),
                    ),

                    // Overlay vittoria
                    if (_showWin) _buildWinOverlay(),

                    // Hint doppio tap
                    if (_isPlaying)
                      Positioned(
                        bottom: 6,
                        right: 8,
                        child: Text(
                          'double tap → restart',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.25),
                            fontSize: 9,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // Bordo con glow attorno al labirinto
  Widget _buildMazeBorder(BoxConstraints constraints) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: const Color(0xFF4A5FD5).withOpacity(0.7),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B9BFF).withOpacity(0.25),
              blurRadius: 12,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }

  // ── Overlay vittoria ────────────────────────────────────────────────────
  Widget _buildWinOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF07060F).withOpacity(0.88),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icona trofeo con alone
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF00C853).withOpacity(0.12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00C853).withOpacity(0.35),
                    blurRadius: 24,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: const Center(
                child: Text('🏆', style: TextStyle(fontSize: 36)),
              ),
            ),
            const SizedBox(height: 16),

            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Color(0xFF69FF9B), Color(0xFF00C853)],
              ).createShader(bounds),
              child: const Text(
                'YOU WIN!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 5,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Sei uscito dal labirinto',
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 13,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 28),

            GestureDetector(
              onTap: _startGame,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 13),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00C853), Color(0xFF69FF9B)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00C853).withOpacity(0.45),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.replay_rounded, color: Colors.black, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'GIOCA ANCORA',
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Footer con pulsante Start ────────────────────────────────────────────
  Widget _buildFooter() {
    if (_isPlaying || _showWin) return const SizedBox(height: 24);

    return Padding(
      padding: const EdgeInsets.only(bottom: 30, top: 16),
      child: Column(
        children: [
          // Istruzione
          Text(
            'Inclina il telefono per muovere la pallina',
            style: TextStyle(
              color: Colors.white.withOpacity(0.35),
              fontSize: 11,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),

          // Pulsante START con glow
          GestureDetector(
            onTap: _startGame,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: const LinearGradient(
                  colors: [Color(0xFF5C6BC0), Color(0xFF8B9BFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7C83FD).withOpacity(0.5),
                    blurRadius: 20,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'INIZIA A GIOCARE',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      letterSpacing: 2.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}