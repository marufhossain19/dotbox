import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import 'ds_components.dart';

class PostMatchDialog extends StatelessWidget {
  final String p1Name;
  final String p2Name;
  final String p1Initial;
  final String p2Initial;
  final bool isAiMatch;
  final int p1Score;
  final int p2Score;
  final int totalMoves;
  final VoidCallback onPlayAgain;
  final VoidCallback onBackToHome;

  const PostMatchDialog({
    super.key,
    required this.p1Name,
    required this.p2Name,
    this.p1Initial = 'A',
    this.p2Initial = 'B',
    this.isAiMatch = false,
    required this.p1Score,
    required this.p2Score,
    this.totalMoves = 0,
    required this.onPlayAgain,
    required this.onBackToHome,
  });

  @override
  Widget build(BuildContext context) {
    final bool isTie = p1Score == p2Score;
    final bool p1Won = p1Score > p2Score;

    final String headline;
    if (isTie) {
      headline = 'Draw';
    } else if (isAiMatch) {
      headline = p1Won ? 'You win!' : 'AI wins';
    } else {
      headline = p1Won ? '$p1Name wins!' : '$p2Name wins!';
    }

    return DotBoxDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Winner avatar or Draw badge
          if (isTie)
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppTheme.primaryYellow,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.balance_rounded,
                size: 28,
                color: AppTheme.inkOnYellow,
              ),
            )
          else
            DotBoxAvatar(
              initial: p1Won ? p1Initial : p2Initial,
              isAi: !p1Won && isAiMatch,
              isPlayer1: p1Won,
              size: 56,
            ),
          const SizedBox(height: 16),

          // Result headline
          Text(
            headline,
            style: AppTheme.displayStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            isTie
                ? 'Both players claimed equal territory.'
                : 'Final box count',
            style: AppTheme.bodyStyle(
              fontSize: 14,
              color: AppTheme.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),

          // Final scores card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: AppTheme.surface2,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppTheme.border,
                width: AppTheme.borderWidth,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        p1Name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.playerBlueText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$p1Score',
                        style: AppTheme.displayStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.playerBlueText,
                          height: 1.0,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 2,
                  height: 44,
                  color: AppTheme.border,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        p2Name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.aiCoralText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$p2Score',
                        style: AppTheme.displayStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.aiCoralText,
                          height: 1.0,
                          tabularFigures: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Rematch & Home buttons
          DotBoxPrimaryButton(
            label: 'Rematch',
            onPressed: () {
              Navigator.of(context).pop();
              onPlayAgain();
            },
            height: 54,
            fontSize: 18,
          ),
          const SizedBox(height: 10),
          DotBoxSecondaryButton(
            label: 'Home',
            onPressed: () {
              Navigator.of(context).pop();
              onBackToHome();
            },
            height: 50,
            fontSize: 18,
          ),
        ],
      ),
    );
  }
}
