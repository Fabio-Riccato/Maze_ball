import 'dart:ui';

// Rappresenta un singolo muro come segmento tra due punti
class Wall {
  final Offset start;
  final Offset end;

  const Wall(this.start, this.end);
}

// Classe che definisce il labirinto: dimensioni, muri e posizione di uscita
class MazeData {
  /// Numero di celle per riga e colonna
  static const int cols = 9;
  static const int rows = 11;

  // Larghezza e altezza di ogni cella (in pixel logici, scalata al runtime)
  static const double cellSize = 40.0;

  // Posizione iniziale della pallina (centro del labirinto)
  static Offset get startPosition => const Offset(
    (cols / 2) * cellSize,
    (rows / 2) * cellSize,
  );

  // Raggio della pallina
  static const double ballRadius = 10.0;

  // Spessore muri
  static const double wallThickness = 3.0;

  // Lista di muri del labirinto.
  // Le coordinate sono in unità cella; verranno scalate in MazePainter.
  //
  // Ogni muro è definito da (colonna_start, riga_start) → (colonna_end, riga_end)
  // dove i valori rappresentano i vertici della griglia (0..cols x 0..rows).
  static List<Wall> buildWalls(double cellW, double cellH) {
    // Funzione helper per convertire coordinate griglia → pixel
    Offset p(double c, double r) => Offset(c * cellW, r * cellH);

    return [
      // ─── Bordo esterno ──────────────────────────────────────────────────
      // Top (con apertura di uscita a destra — col 7→9, riga 0)
      Wall(p(0, 0), p(7, 0)),
      // Uscita in alto a destra (col 7..9 non ha muro top → exit)
      Wall(p(0, rows.toDouble()), p(cols.toDouble(), rows.toDouble())), // Bottom
      Wall(p(0, 0), p(0, rows.toDouble())),   // Left
      Wall(p(cols.toDouble(), 0), p(cols.toDouble(), rows.toDouble())), // Right

      // ─── Muri interni ───────────────────────────────────────────────────
      // Riga 0
      Wall(p(1, 0), p(1, 2)),
      Wall(p(2, 0), p(2, 1)),
      Wall(p(3, 0), p(3, 2)),
      Wall(p(5, 0), p(5, 1)),
      Wall(p(6, 0), p(6, 2)),

      // Riga 1
      Wall(p(1, 1), p(3, 1)),
      Wall(p(4, 1), p(6, 1)),
      Wall(p(7, 0), p(7, 1)),
      Wall(p(8, 1), p(9, 1)),

      // Riga 2
      Wall(p(0, 2), p(2, 2)),
      Wall(p(3, 2), p(5, 2)),
      Wall(p(6, 2), p(8, 2)),
      Wall(p(2, 2), p(2, 3)),
      Wall(p(4, 2), p(4, 3)),
      Wall(p(7, 2), p(7, 3)),

      // Riga 3
      Wall(p(0, 3), p(1, 3)),
      Wall(p(2, 3), p(4, 3)),
      Wall(p(5, 3), p(7, 3)),
      Wall(p(8, 3), p(9, 3)),
      Wall(p(1, 3), p(1, 4)),
      Wall(p(3, 3), p(3, 4)),
      Wall(p(5, 3), p(5, 5)),
      Wall(p(8, 3), p(8, 4)),

      // Riga 4
      Wall(p(1, 4), p(3, 4)),
      Wall(p(4, 4), p(5, 4)),
      Wall(p(6, 4), p(8, 4)),
      Wall(p(0, 4), p(0, 5)), // già bordo ma per sicurezza
      Wall(p(2, 4), p(2, 5)),
      Wall(p(4, 4), p(4, 5)),
      Wall(p(6, 4), p(6, 5)),
      Wall(p(9, 4), p(9, 5)),

      // Riga 5 (centro verticale, la pallina inizia qui)
      Wall(p(0, 5), p(2, 5)),
      Wall(p(3, 5), p(5, 5)),
      Wall(p(6, 5), p(7, 5)),
      Wall(p(8, 5), p(9, 5)),
      Wall(p(1, 5), p(1, 6)),
      Wall(p(3, 5), p(3, 6)),
      Wall(p(7, 5), p(7, 6)),

      // Riga 6
      Wall(p(1, 6), p(3, 6)),
      Wall(p(4, 6), p(6, 6)),
      Wall(p(7, 6), p(9, 6)),
      Wall(p(2, 6), p(2, 7)),
      Wall(p(5, 6), p(5, 7)),
      Wall(p(8, 6), p(8, 7)),

      // Riga 7
      Wall(p(0, 7), p(2, 7)),
      Wall(p(3, 7), p(5, 7)),
      Wall(p(6, 7), p(8, 7)),
      Wall(p(1, 7), p(1, 8)),
      Wall(p(4, 7), p(4, 8)),
      Wall(p(6, 7), p(6, 8)),

      // Riga 8
      Wall(p(1, 8), p(4, 8)),
      Wall(p(5, 8), p(7, 8)),
      Wall(p(8, 8), p(9, 8)),
      Wall(p(2, 8), p(2, 9)),
      Wall(p(5, 8), p(5, 9)),
      Wall(p(7, 8), p(7, 9)),

      // Riga 9
      Wall(p(0, 9), p(2, 9)),
      Wall(p(3, 9), p(5, 9)),
      Wall(p(6, 9), p(7, 9)),
      Wall(p(8, 9), p(9, 9)),
      Wall(p(1, 9), p(1, 10)),
      Wall(p(3, 9), p(3, 10)),
      Wall(p(6, 9), p(6, 10)),
      Wall(p(8, 9), p(8, 10)),

      // Riga 10
      Wall(p(1, 10), p(3, 10)),
      Wall(p(4, 10), p(6, 10)),
      Wall(p(7, 10), p(8, 10)),
    ];
  }

  // Rettangolo di uscita: apertura in alto destra (col 7, riga 0)
  // La pallina vince quando supera questo Rect
  static Rect exitZone(double cellW, double cellH) {
    return Rect.fromLTWH(
      7 * cellW,
      0,
      2 * cellW,
      cellH * 0.5,
    );
  }
}