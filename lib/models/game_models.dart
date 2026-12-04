enum GameMode {
  ai,
  passAndPlay,
  online,
}

enum AiDifficulty {
  casual,
  tactical,
  master,
}

enum OnlineRole {
  host, // Player 1 (Sky Blue)
  join, // Player 2 (Bright Red)
  quickMatch, // Auto-matched via public queue
}

class LineKey {
  final bool isHorizontal;
  final int row;
  final int col;

  const LineKey({
    required this.isHorizontal,
    required this.row,
    required this.col,
  });

  String get key => isHorizontal ? 'h_${row}_$col' : 'v_${row}_$col';

  static LineKey parse(String key) {
    final parts = key.split('_');
    final isH = parts[0] == 'h';
    final r = int.parse(parts[1]);
    final c = int.parse(parts[2]);
    return LineKey(isHorizontal: isH, row: r, col: c);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LineKey &&
          runtimeType == other.runtimeType &&
          isHorizontal == other.isHorizontal &&
          row == other.row &&
          col == other.col;

  @override
  int get hashCode => isHorizontal.hashCode ^ row.hashCode ^ col.hashCode;

  @override
  String toString() => key;
}

class BoxCoord {
  final int row;
  final int col;

  const BoxCoord(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoxCoord &&
          runtimeType == other.runtimeType &&
          row == other.row &&
          col == other.col;

  @override
  int get hashCode => row.hashCode ^ col.hashCode;

  @override
  String toString() => 'box_${row}_$col';
}

class MoveRecord {
  final LineKey line;
  final int player; // 1 or 2
  final List<BoxCoord> capturedBoxes;

  const MoveRecord({
    required this.line,
    required this.player,
    required this.capturedBoxes,
  });
}

