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
  //
  // La fisica usa la formula corretta:
  //   accelerazione  = ax * _sensitivity          (pixel/s²)
  //   velocità      += accelerazione * dt          (si accumula nel tempo)
  //   attrito        = exp(-_damping * dt)         (viscoso, indipendente da dt)
  //   posizione     += velocità * dt
  //
  // In questo modo più il telefono è inclinato → ax/ay più grande →
  // la pallina accelera proporzionalmente e rotola sempre più veloce.

  /// Converte i m/s² dell'accelerometro in pixel/s².
  /// Aumentalo per una pallina più reattiva, abbassalo per più controllo.
  static const double _sensitivity  = 320.0;

  /// Coefficiente di smorzamento viscoso (attrito dell'aria/superficie).
  /// Più è alto più la pallina si ferma rapidamente quando si raddrizza il telefono.
  /// Valore consigliato: 1.5 – 3.0
  static const double _damping      = 2.2;

  /// Velocità massima assoluta in pixel/s (impedisce velocità irrealistiche).
  static const double _maxSpeed     = 500.0;

  /// Rimbalzo sui muri (0 = nessun rimbalzo, 0.3 = leggero rimbalzo).
  static const double _bounceFactor = 0.15;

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
  ///   ax positivo → telefono inclinato a destra → pallina accelera a destra
  ///   ay positivo → telefono inclinato in avanti → pallina accelera in basso
  void update(double ax, double ay, double dt) {
    if (_won) return;

    // 1. Accelerazione = inclinazione × sensibilità (pixel/s²)
    final double accX = ax * _sensitivity;
    final double accY = ay * _sensitivity;

    // 2. Integra: velocità += accelerazione * dt
    double vx = _velocity.dx + accX * dt;
    double vy = _velocity.dy + accY * dt;

    // 3. Attrito viscoso corretto rispetto al dt: e^(-damping * dt)
    //    Permette alla pallina di accelerare davvero su inclinazioni forti
    //    e di rallentare progressivamente raddrizzando il telefono.
    final double fattoreAttrito = exp(-_damping * dt);
    vx *= fattoreAttrito;
    vy *= fattoreAttrito;

    // 4. Limite di velocità massima (pixel/s)
    vx = vx.clamp(-_maxSpeed, _maxSpeed);
    vy = vy.clamp(-_maxSpeed, _maxSpeed);

    // 5. Spostamento = velocità * dt
    Offset newPos = _position + Offset(vx * dt, vy * dt);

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
    final Offset closest = _closestPointOnSegment(pos, wall.start, wall.end);
    final double dist = (pos - closest).distance;

    if (dist < r) {
      // Sposta la pallina fuori dal muro
      final Offset normal = (pos - closest) / max(dist, 0.0001);
      final double penetration = r - dist;
      final Offset newPos = pos + normal * penetration;

      // Riflette la componente di velocità lungo la normale del muro
      // e applica il coefficiente di rimbalzo
      final double dot = vx * normal.dx + vy * normal.dy;
      final double newVx = vx - (1.0 + _bounceFactor) * dot * normal.dx;
      final double newVy = vy - (1.0 + _bounceFactor) * dot * normal.dy;

      return _CollisionResult(newPos, newVx, newVy);
    }
    return _CollisionResult(pos, vx, vy);
  }

  /// Punto del segmento AB più vicino a P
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