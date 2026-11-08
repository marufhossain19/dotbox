import 'dart:math';
import '../models/game_models.dart';

class AiEngine {
  static final Random _rng = Random();

  /// Gets all potential line keys for an [N x N] box grid ((N+1) x (N+1) dots).
  static List<LineKey> getAllLines(int gridSize) {
    final lines = <LineKey>[];
    // Horizontal lines: (gridSize + 1) rows, gridSize cols
    for (int r = 0; r <= gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        lines.add(LineKey(isHorizontal: true, row: r, col: c));
      }
    }
    // Vertical lines: gridSize rows, (gridSize + 1) cols
    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c <= gridSize; c++) {
        lines.add(LineKey(isHorizontal: false, row: r, col: c));
      }
    }
    return lines;
  }

  /// Returns boxes bounded by a given line.
  static List<BoxCoord> getAdjacentBoxes(LineKey line, int gridSize) {
    final boxes = <BoxCoord>[];
    if (line.isHorizontal) {
      // Horizontal line at row r, col c
      if (line.row > 0) {
        boxes.add(BoxCoord(line.row - 1, line.col)); // Box above
      }
      if (line.row < gridSize) {
        boxes.add(BoxCoord(line.row, line.col)); // Box below
      }
    } else {
      // Vertical line at row r, col c
      if (line.col > 0) {
        boxes.add(BoxCoord(line.row, line.col - 1)); // Box to left
      }
      if (line.col < gridSize) {
        boxes.add(BoxCoord(line.row, line.col)); // Box to right
      }
    }
    return boxes;
  }

  /// Returns the 4 boundary line keys for a given box (row, col).
  static List<String> getBoxWallKeys(BoxCoord box) {
    return [
      'h_${box.row}_${box.col}', // top
      'h_${box.row + 1}_${box.col}', // bottom
      'v_${box.row}_${box.col}', // left
      'v_${box.row}_${box.col + 1}', // right
    ];
  }

  /// Count how many walls of [box] are currently claimed.
  static int countBoxWalls(BoxCoord box, Set<String> claimedLines) {
    int count = 0;
    for (final wall in getBoxWallKeys(box)) {
      if (claimedLines.contains(wall)) {
        count++;
      }
    }
    return count;
  }

  /// Returns lines that complete at least one box (i.e. box currently has 3 walls).
  static List<LineKey> getBoxCompletingLines(
    int gridSize,
    Set<String> claimedLines,
  ) {
    final completing = <LineKey>[];
    final all = getAllLines(gridSize);

    for (final line in all) {
      if (claimedLines.contains(line.key)) continue;

      final adj = getAdjacentBoxes(line, gridSize);
      for (final box in adj) {
        if (countBoxWalls(box, claimedLines) == 3) {
          completing.add(line);
          break;
        }
      }
    }
    return completing;
  }

  /// Returns lines that do NOT create a 3rd wall in any adjacent box.
  static List<LineKey> getSafeLines(
    int gridSize,
    Set<String> claimedLines,
  ) {
    final safe = <LineKey>[];
    final all = getAllLines(gridSize);

    for (final line in all) {
      if (claimedLines.contains(line.key)) continue;

      final adj = getAdjacentBoxes(line, gridSize);
      bool isSafe = true;
      for (final box in adj) {
        final currentWalls = countBoxWalls(box, claimedLines);
        // If it currently has 2 walls, adding this line makes 3 walls (unsafe for us!)
        if (currentWalls == 2) {
          isSafe = false;
          break;
        }
      }
      if (isSafe) {
        safe.add(line);
      }
    }
    return safe;
  }

  /// Choose move based on AI difficulty.
  static LineKey? chooseMove({
    required int gridSize,
    required Set<String> claimedLines,
    required AiDifficulty difficulty,
  }) {
    final allAvailable = getAllLines(gridSize)
        .where((line) => !claimedLines.contains(line.key))
        .toList();

    if (allAvailable.isEmpty) return null;

    final completingLines = getBoxCompletingLines(gridSize, claimedLines);

    switch (difficulty) {
      case AiDifficulty.casual:
        // 50% chance to take an immediate completing box if available
        if (completingLines.isNotEmpty && _rng.nextBool()) {
          return completingLines[_rng.nextInt(completingLines.length)];
        }
        return allAvailable[_rng.nextInt(allAvailable.length)];

      case AiDifficulty.tactical:
        // 1. Take completing moves
        if (completingLines.isNotEmpty) {
          return completingLines[_rng.nextInt(completingLines.length)];
        }
        // 2. Play safe edges (doesn't give opponent 3-walled boxes)
        final safeLines = getSafeLines(gridSize, claimedLines);
        if (safeLines.isNotEmpty) {
          return safeLines[_rng.nextInt(safeLines.length)];
        }
        // 3. Fallback to random available edge
        return allAvailable[_rng.nextInt(allAvailable.length)];

      case AiDifficulty.master:
        // 1. Take completing moves
        if (completingLines.isNotEmpty) {
          return completingLines[_rng.nextInt(completingLines.length)];
        }
        // 2. Play safe edges
        final safeLines = getSafeLines(gridSize, claimedLines);
        if (safeLines.isNotEmpty) {
          // Among safe lines, prefer lines bounding boxes with 0 walls over 1 wall
          safeLines.sort((a, b) {
            final aMaxWalls = getAdjacentBoxes(a, gridSize)
                .map((bx) => countBoxWalls(bx, claimedLines))
                .fold<int>(0, max);
            final bMaxWalls = getAdjacentBoxes(b, gridSize)
                .map((bx) => countBoxWalls(bx, claimedLines))
                .fold<int>(0, max);
            return aMaxWalls.compareTo(bMaxWalls);
          });
          return safeLines.first;
        }
        // 3. Forced sacrifice: evaluate which line sacrifices the smallest chain of boxes
        LineKey bestSacrifice = allAvailable.first;
        int minChainSize = 9999;

        for (final candidate in allAvailable) {
          final chainLoss = _simulateOpponentChain(candidate, gridSize, claimedLines);
          if (chainLoss < minChainSize) {
            minChainSize = chainLoss;
            bestSacrifice = candidate;
          }
        }
        return bestSacrifice;
    }
  }

  /// Simulates how many boxes the opponent can cascade-capture if [sacrificeLine] is played.
  static int _simulateOpponentChain(
    LineKey sacrificeLine,
    int gridSize,
    Set<String> currentClaimed,
  ) {
    final simClaimed = Set<String>.from(currentClaimed)..add(sacrificeLine.key);
    int capturedCount = 0;

    bool foundMore = true;
    while (foundMore) {
      foundMore = false;
      final completes = getBoxCompletingLines(gridSize, simClaimed);
      if (completes.isNotEmpty) {
        // Take the first completing line
        final nextLine = completes.first;
        simClaimed.add(nextLine.key);
        // Count how many boxes were completed
        for (final bx in getAdjacentBoxes(nextLine, gridSize)) {
          if (countBoxWalls(bx, simClaimed) == 4) {
            capturedCount++;
          }
        }
        foundMore = true;
      }
    }
    return capturedCount;
  }
}

