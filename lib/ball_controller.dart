import 'dart:math';
import 'package:flutter/material.dart';
import 'ball_controller.dart';
import 'maze_data.dart';
import 'maze_painter.dart';


class _Palette {
  static const Color bgDeep    = Color(0xFF07060F);
  static const Color wallBase  = Color(0xFF4A5FD5);
  static const Color wallGlow  = Color(0xFF8B9BFF);
  static const Color wallCap   = Color(0xFFCDD3FF);
  static const Color exitBase  = Color(0xFF00C853);
  static const Color exitGlow  = Color(0xFFB9F6CA);
  static const Color floorTile = Color(0xFF0D0B1E);
  static const Color floorAlt  = Color(0xFF0F0D22);
  static const Color trailColor = Color(0xFFFF6D00);
}

/// Disegna labirinto, scia e pallina su un Canvas con effetti neon.
class MazePainter extends CustomPainter {
  final BallController controller;
  final double mazeWidth;
  final double mazeHeight;
  final bool isPlaying;
  final List<Offset> trail;

  MazePainter({
    required this.controller,
    required this.mazeWidth,
    required this.mazeHeight,
    required this.isPlaying,
    required this.trail,
  }) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    final double cW = mazeWidth  / MazeData.cols;
    final double cH = mazeHeight / MazeData.rows;

    controller.setCellSize(cW, cH);

    _drawBackground(canvas, cW, cH);
    _drawFloorTiles(canvas, cW, cH);
    _drawExitGlow(canvas, cW, cH);
    _drawWalls(canvas, cW, cH);
    _drawExitLabel(canvas, cW, cH);
    if (isPlaying) _drawTrail(canvas);
    _drawBall(canvas);
  }

  // ── Sfondo con alone viola centrale ──────────────────────────────────────
  void _drawBackground(Canvas canvas, double cW, double cH) {
    final Rect bounds = Rect.fromLTWH(0, 0, mazeWidth, mazeHeight);
    canvas.drawRect(bounds, Paint()..color = _Palette.bgDeep);

    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF1A1550).withOpacity(0.8),
            _Palette.bgDeep.withOpacity(0.0),
          ],
          radius: 0.7,
        ).createShader(bounds),
    );
  }

  // ── Pavimento a scacchiera ────────────────────────────────────────────────
  void _drawFloorTiles(Canvas canvas, double cW, double cH) {
    for (int col = 0; col < MazeData.cols; col++) {
      for (int row = 0; row < MazeData.rows; row++) {
        canvas.drawRect(
          Rect.fromLTWH(col * cW, row * cH, cW, cH),
          Paint()
            ..color = (col + row) % 2 == 0
                ? _Palette.floorTile
                : _Palette.floorAlt,
        );
      }
    }
  }

  // ── Bagliore zona uscita ──────────────────────────────────────────────────
  void _drawExitGlow(Canvas canvas, double cW, double cH) {
    final Rect exit = MazeData.exitZone(cW, cH);

    // Alone pulsante (strati)
    for (int i = 5; i >= 1; i--) {
      final double expand = i * 3.0;
      canvas.drawRect(
        exit.inflate(expand),
        Paint()
          ..color = _Palette.exitBase.withOpacity(0.06 * i)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, expand * 1.5),
      );
    }

    // Riempimento con gradiente
    canvas.drawRect(
      exit,
      Paint()
        ..shader = LinearGradient(
          colors: [_Palette.exitBase, _Palette.exitGlow],
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
        ).createShader(exit),
    );

    // Bordo neon
    canvas.drawRect(
      exit,
      Paint()
        ..color = _Palette.exitGlow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  // ── Muri con effetto neon a tre strati ────────────────────────────────────
  void _drawWalls(Canvas canvas, double cW, double cH) {
    final walls = MazeData.buildWalls(cW, cH);
    final double t = MazeData.wallThickness;

    for (final wall in walls) {
      // Strato 1: bloom esterno sfumato
      canvas.drawLine(wall.start, wall.end,
          Paint()
            ..color = _Palette.wallGlow.withOpacity(0.18)
            ..strokeWidth = t + 7
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));

      // Strato 2: alone interno
      canvas.drawLine(wall.start, wall.end,
          Paint()
            ..color = _Palette.wallGlow.withOpacity(0.38)
            ..strokeWidth = t + 2.5
            ..strokeCap = StrokeCap.round);

      // Strato 3: corpo principale
      canvas.drawLine(wall.start, wall.end,
          Paint()
            ..color = _Palette.wallBase
            ..strokeWidth = t
            ..strokeCap = StrokeCap.round);

      // Strato 4: riflesso bianco centrale
      canvas.drawLine(wall.start, wall.end,
          Paint()
            ..color = _Palette.wallCap.withOpacity(0.45)
            ..strokeWidth = t * 0.25
            ..strokeCap = StrokeCap.round);
    }
  }

  // ── Etichetta EXIT ────────────────────────────────────────────────────────
  void _drawExitLabel(Canvas canvas, double cW, double cH) {
    final Rect exit = MazeData.exitZone(cW, cH);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: 'EXIT',
        style: TextStyle(
          color: Colors.white.withOpacity(0.92),
          fontSize: (cH * 0.28).clamp(7.0, 13.0),
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
          shadows: [
            Shadow(color: _Palette.exitBase.withOpacity(0.9), blurRadius: 6),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    tp.paint(canvas,
        Offset(exit.center.dx - tp.width / 2, exit.center.dy - tp.height / 2));
  }

  // ── Scia arancione ────────────────────────────────────────────────────────
  void _drawTrail(Canvas canvas) {
    if (trail.length < 2) return;
    final int n = trail.length;
    for (int i = 1; i < n; i++) {
      final double progress = i / n;
      final double alpha    = progress * 0.55;
      final double radius   = MazeData.ballRadius * 0.55 * progress;
      canvas.drawCircle(
        trail[i],
        radius,
        Paint()
          ..color = _Palette.trailColor.withOpacity(alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.8),
      );
    }
  }

  // ── Pallina sferica con gradiente avanzato ────────────────────────────────
  void _drawBall(Canvas canvas) {
    final Offset pos = controller.position;
    final double r   = MazeData.ballRadius;

    // Ombra ellittica proiettata
    canvas.drawOval(
      Rect.fromCenter(
        center: pos + Offset(r * 0.3, r * 0.55),
        width:  r * 1.8,
        height: r * 0.7,
      ),
      Paint()
        ..color = Colors.black.withOpacity(0.45)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.8),
    );

    // Alone arancione (luce emessa)
    canvas.drawCircle(
      pos,
      r * 1.6,
      Paint()
        ..color = const Color(0xFFFF6D00).withOpacity(0.22)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.2),
    );

    // Corpo con gradiente sferico (luce da alto-sinistra)
    canvas.drawCircle(
      pos,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: const [
            Color(0xFFFFCC80), // punto luce
            Color(0xFFFF6D00), // arancione medio
            Color(0xFFBF360C), // ombra rosso-scura
          ],
          stops: const [0.0, 0.55, 1.0],
          center: const Alignment(-0.45, -0.5),
          focal:  const Alignment(-0.3, -0.35),
          focalRadius: 0.2,
        ).createShader(Rect.fromCircle(center: pos, radius: r)),
    );

    // Contorno per definire il bordo
    canvas.drawCircle(
      pos,
      r,
      Paint()
        ..color = const Color(0xFFBF360C).withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Riflesso principale (ovale alto-sinistra)
    canvas.drawOval(
      Rect.fromCenter(
        center: pos + Offset(-r * 0.32, -r * 0.38),
        width:  r * 0.52,
        height: r * 0.30,
      ),
      Paint()
        ..color = Colors.white.withOpacity(0.75)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.15),
    );

    // Puntino riflesso secondario
    canvas.drawCircle(
      pos + Offset(-r * 0.18, -r * 0.22),
      r * 0.11,
      Paint()..color = Colors.white.withOpacity(0.55),
    );
  }

  @override
  bool shouldRepaint(MazePainter old) => true;
}