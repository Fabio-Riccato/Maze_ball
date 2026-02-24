import 'dart:math';
import 'package:flutter/material.dart';
import 'ball_controller.dart';
import 'maze_data.dart';

/// Disegna il labirinto e la pallina su un canvas.
class MazePainter extends CustomPainter {
  final BallController controller;
  final double mazeWidth;
  final double mazeHeight;

  MazePainter({
    required this.controller,
    required this.mazeWidth,
    required this.mazeHeight,
  }) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    // ── Calcola dimensione celle in base allo spazio disponibile ─────────
    final double cellW = mazeWidth / MazeData.cols;
    final double cellH = mazeHeight / MazeData.rows;

    // Informa il controller della dimensione reale
    controller.setCellSize(cellW, cellH);

    // ── Sfondo labirinto ─────────────────────────────────────────────────
    final bgPaint = Paint()..color = const Color(0xFF1A1A2E);
    canvas.drawRect(Rect.fromLTWH(0, 0, mazeWidth, mazeHeight), bgPaint);

    // ── Evidenzia uscita ─────────────────────────────────────────────────
    final exitZone = MazeData.exitZone(cellW, cellH);
    final exitPaint = Paint()..color = const Color(0xFF00E676);
    canvas.drawRect(exitZone, exitPaint);

    // Icona "EXIT" testuale
    final TextPainter tp = TextPainter(
      text: const TextSpan(
        text: 'EXIT',
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    tp.paint(
      canvas,
      Offset(
        exitZone.center.dx - tp.width / 2,
        exitZone.center.dy - tp.height / 2,
      ),
    );

    // ── Disegna muri
    final wallPaint = Paint()
      ..color = const Color(0xFF7C83FD)
      ..strokeWidth = MazeData.wallThickness
      ..strokeCap = StrokeCap.square;

    final walls = MazeData.buildWalls(cellW, cellH);
    for (final wall in walls) {
      canvas.drawLine(wall.start, wall.end, wallPaint);
    }

    // ── Griglia tenue (debug/estetica)
    // Commentala se non la vuoi
    // _drawGrid(canvas, cellW, cellH);

    // ── Disegna pallina
    final ballPos = controller.position;
    final double r = MazeData.ballRadius;

    // Ombra
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(ballPos + const Offset(2, 2), r, shadowPaint);

    final ballPaint = Paint()
      ..shader = RadialGradient(
        colors: [Colors.orange.shade200, Colors.deepOrange.shade700],
        center: const Alignment(-0.3, -0.3),
      ).createShader(Rect.fromCircle(center: ballPos, radius: r));
    canvas.drawCircle(ballPos, r, ballPaint);

    // Riflesso lucido
    final highlightPaint = Paint()..color = Colors.white.withOpacity(0.5);
    canvas.drawCircle(ballPos + Offset(-r * 0.3, -r * 0.3), r * 0.25, highlightPaint);
  }

  void _drawGrid(Canvas canvas, double cW, double cH) {
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..strokeWidth = 0.5;
    for (int c = 0; c <= MazeData.cols; c++) {
      canvas.drawLine(
        Offset(c * cW, 0),
        Offset(c * cW, mazeHeight),
        gridPaint,
      );
    }
    for (int r = 0; r <= MazeData.rows; r++) {
      canvas.drawLine(
        Offset(0, r * cH),
        Offset(mazeWidth, r * cH),
        gridPaint,
      );
    }
  }

  @override
  bool shouldRepaint(MazePainter oldDelegate) => true;
}