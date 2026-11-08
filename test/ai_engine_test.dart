import 'package:flutter_test/flutter_test.dart';
import 'package:dotbox/models/game_models.dart';
import 'package:dotbox/services/ai_engine.dart';

void main() {
  group('AiEngine Tests', () {
    test('getAllLines count for 3x3 box grid (4x4 dots)', () {
      final lines = AiEngine.getAllLines(3);
      // Horizontal: 4 rows * 3 cols = 12
      // Vertical: 3 rows * 4 cols = 12
      // Total = 24
      expect(lines.length, equals(24));
    });

    test('Immediate box completion detection', () {
      // Create a box at (0, 0) with 3 walls claimed
      final claimed = <String>{
        'h_0_0', // top
        'v_0_0', // left
        'h_1_0', // bottom
      };

      final completes = AiEngine.getBoxCompletingLines(3, claimed);
      expect(completes.length, equals(1));
      expect(completes.first.key, equals('v_0_1')); // right wall completes the box
    });

    test('Safe line calculation prevents giving away 3rd wall', () {
      // Box (0,0) has 1 wall ('h_0_0')
      // Playing 'v_0_0' makes 2 walls (still safe!)
      final claimed = <String>{'h_0_0'};
      final safeLines = AiEngine.getSafeLines(3, claimed);
      expect(safeLines.any((l) => l.key == 'v_0_0'), isTrue);

      // Now add 'v_0_0'. Box (0,0) now has 2 walls.
      // Playing 'h_1_0' would give (0,0) its 3rd wall (unsafe!)
      claimed.add('v_0_0');
      final safeAfter = AiEngine.getSafeLines(3, claimed);
      expect(safeAfter.any((l) => l.key == 'h_1_0'), isFalse);
    });

    test('AI chooses completing move in Tactical mode', () {
      final claimed = <String>{
        'h_0_0',
        'v_0_0',
        'h_1_0',
      };
      final move = AiEngine.chooseMove(
        gridSize: 3,
        claimedLines: claimed,
        difficulty: AiDifficulty.tactical,
      );
      expect(move?.key, equals('v_0_1'));
    });
  });
}

