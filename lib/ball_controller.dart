import 'dart:math';
import 'package:flutter/material.dart';
import 'maze_data.dart';

/// Gestisce la posizione, velocità e collisione della pallina.
class BallController extends ChangeNotifier {
  // ── Stato della pallina ────────────────────────────────────────────────
  Offset _position;
  Offset _velocity = Offset.zero;
  bool _won = false;

  // ── Parametri fisici ───────────────────────────────────────────────────
  static const double _friction    = 0.92;   // attrito (0=fermo, 1=senza attrito)
  static const double _gravity     = 0.6;    // fattore moltiplicativo accelerometro→velocità
  static const double _maxSpeed    = 8.0;    // velocità massima
  static const double _bounceFactor = 0.0;   // rimbalzo (0 = nessun rimbalzo)

  // ── Dimensioni cella (impostate da MazePainter al primo build) ─────────
  double cellW = MazeData.cellSize;
  double cellH = MazeData.cellSize;
  late List<Wall> _walls;

  BallController() : _position = _startPos() {
    _initWalls();
  }

  // ── Getter pubblici ────────────────────────────────────────────────────
  Offset get position => _position;
  bool get hasWon => _won;

  // ── Inizializzazione ───────────────────────────────────────────────────
  static Offset _startPos() => Offset(
    MazeData.cols / 2 * MazeData.cellSize,
    MazeData.rows / 2 * MazeData.cellSize,
  );

  void _initWalls() {
    _walls = MazeData.buildWalls(cellW, cellH);
  }

  /// Chiamato da MazePainter quando conosce la dimensione reale delle celle.
  void setCellSize(double w, double h) {
    if ((w - cellW).abs() > 0.1 || (h - cellH).abs() > 0.1) {
      cellW = w;
      cellH = h;
      _initWalls();
      resetBall();
    }
  }

  // ── Reset ──────────────────────────────────────────────────────────────
  void resetBall() {
    _position = Offset(
      MazeData.cols / 2 * cellW,
      MazeData.rows / 2 * cellH,
    );
    _velocity = Offset.zero;
    _won = false;
    notifyListeners();
  }

  // ── Update (chiamato ogni frame dal ticker) ────────────────────────────
  /// [ax] e [ay] sono i valori dell'accelerometro (m/s²).
  /// Convenzionalmente:  ax positivo → telefono inclinato a destra → pallina va a destra
  ///                     ay positivo → telefono inclinato in giù   → pallina va in basso
  void update(double ax, double ay, double dt) {
    if (_won) return;

    // Integra accelerazione → velocità
    double vx = (_velocity.dx + ax * _gravity).clamp(-_maxSpeed, _maxSpeed);
    double vy = (_velocity.dy + ay * _gravity).clamp(-_maxSpeed, _maxSpeed);

    // Applica attrito
    vx *= _friction;
    vy *= _friction;

    // Nuova posizione candidata
    Offset newPos = _position + Offset(vx, vy);

    // ── Collisione con bordo del labirinto ─────────────────────────────
    final double r = MazeData.ballRadius;
    final double mazeW = MazeData.cols * cellW;
    final double mazeH = MazeData.rows * cellH;

    // Uscita in alto a destra (col 7..9, riga 0) → non collide con top
    final exitR = MazeData.exitZone(cellW, cellH);
    final bool isInExitColumn = newPos.dx + r > exitR.left && newPos.dx - r < exitR.right;

    if (newPos.dy - r < 0) {
      if (isInExitColumn) {
        // Pallina nell'apertura di uscita → vittoria!
        _won = true;
        notifyListeners();
        return;
      } else {
        newPos = Offset(newPos.dx, r);
        vy = -vy * _bounceFactor;
      }
    }
    if (newPos.dy + r > mazeH) {
      newPos = Offset(newPos.dx, mazeH - r);
      vy = -vy * _bounceFactor;
    }
    if (newPos.dx - r < 0) {
      newPos = Offset(r, newPos.dy);
      vx = -vx * _bounceFactor;
    }
    if (newPos.dx + r > mazeW) {
      newPos = Offset(mazeW - r, newPos.dy);
      vx = -vx * _bounceFactor;
    }

    // ── Collisione con muri interni ────────────────────────────────────
    for (final wall in _walls) {
      final result = _resolveWallCollision(newPos, r, vx, vy, wall);
      newPos = result.position;
      vx = result.vx;
      vy = result.vy;
    }

    _position = newPos;
    _velocity = Offset(vx, vy);
    notifyListeners();
  }

  // ── Collisione con un singolo muro ─────────────────────────────────────
  _CollisionResult _resolveWallCollision(
      Offset pos, double r, double vx, double vy, Wall wall) {
    // Trova il punto più vicino del segmento alla pallina
    final Offset closest = _closestPointOnSegment(pos, wall.start, wall.end);
    final double dist = (pos - closest).distance;

    if (dist < r) {
      // Sposta la pallina fuori dal muro
      final Offset normal = (pos - closest) / max(dist, 0.0001);
      final double penetration = r - dist;
      final Offset newPos = pos + normal * penetration;

      // Rifletti la velocità lungo la normale
      final double dot = vx * normal.dx + vy * normal.dy;
      double newVx = vx - (1 + _bounceFactor) * dot * normal.dx;
      double newVy = vy - (1 + _bounceFactor) * dot * normal.dy;

      // Attrito sul muro
      newVx *= _friction;
      newVy *= _friction;

      return _CollisionResult(newPos, newVx, newVy);
    }
    return _CollisionResult(pos, vx, vy);
  }

  Offset _closestPointOnSegment(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq < 0.0001) return a;
    final double t = ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / lenSq;
    final double clamped = t.clamp(0.0, 1.0);
    return a + ab * clamped;
  }
}

class _CollisionResult {
  final Offset position;
  final double vx;
  final double vy;
  _CollisionResult(this.position, this.vx, this.vy);
}