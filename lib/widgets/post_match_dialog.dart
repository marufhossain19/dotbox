import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_theme.dart';

class PostMatchDialog extends StatelessWidget {
  final String p1Name;
  final String p2Name;
  final int p1Score;
  final int p2Score;
  final int totalMoves;
  final VoidCallback onPlayAgain;
  final VoidCallback onBackToHome;

  const PostMatchDialog({
    super.key,
    required this.p1Name,
    required this.p2Name,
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
    final winnerName = p1Won ? p1Name : p2Name;

    return Dialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppTheme.border, width: 1),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header icon badge
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isTie
                    ? AppTheme.background
                    : (p1Won ? AppTheme.p1Fill : AppTheme.p2Fill),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isTie
                      ? AppTheme.border
                      : (p1Won ? AppTheme.p1Accent : AppTheme.p2Accent),
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  isTie ? '🤝' : '🏆',
                  style: const TextStyle(fontSize: 28),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Headline
            Text(
              isTie ? 'Match Drawn!' : '$winnerName Won!',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              isTie
                  ? 'Incredible performance! Both players scored equally.'
                  : 'Victory claimed with superior territory control!',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // Scoreboard comparison card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.border, width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Player 1
                  Column(
                    children: [
                      Text(
                        p1Name,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.p1Primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$p1Score',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.p1Primary,
                        ),
                      ),
                      Text(
                        'boxes',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    width: 1,
                    height: 44,
                    color: AppTheme.border,
                  ),
                  // Player 2
                  Column(
                    children: [
                      Text(
                        p2Name,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.p2Primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$p2Score',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.p2Primary,
                        ),
                      ),
                      Text(
                        'boxes',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Actions
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onPlayAgain();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.textPrimary,
                  foregroundColor: AppTheme.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Play Again',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppTheme.onPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onBackToHome();
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.textSecondary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Back to Home',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

