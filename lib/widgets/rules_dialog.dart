import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import 'ds_components.dart';

class RulesDialog extends StatelessWidget {
  const RulesDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return DotBoxDialog(
      padding: const EdgeInsets.all(22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'How to Play',
                    style: AppTheme.displayStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                DotBoxIconButton(
                  icon: Icons.close_rounded,
                  semanticLabel: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Mini board illustration in the same dots/lines style
            Container(
              width: double.infinity,
              height: 108,
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppTheme.border,
                  width: AppTheme.borderWidth,
                ),
              ),
              child: CustomPaint(
                painter: _MiniBoardIllustrationPainter(),
              ),
            ),
            const SizedBox(height: 16),

            _stepCard(
              step: '1',
              title: 'Draw a line',
              body: 'Take turns drawing a line between two dots.',
            ),
            const SizedBox(height: 10),
            _stepCard(
              step: '2',
              title: 'Claim a box',
              body: 'Complete a box to claim it and score 1 point.',
            ),
            const SizedBox(height: 10),
            _stepCard(
              step: '3',
              title: 'Bonus turn',
              body: 'Claim a box and you go again.',
            ),
            const SizedBox(height: 10),
            _stepCard(
              step: '4',
              title: 'Win the match',
              body: 'Most boxes wins when the board is full.',
            ),
            const SizedBox(height: 20),

            DotBoxPrimaryButton(
              label: 'Got it',
              onPressed: () => Navigator.of(context).pop(),
              height: 52,
              fontSize: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepCard({
    required String step,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.border,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: AppTheme.playerBlue,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              step,
              style: AppTheme.displayStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.inkOnAccent,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.displayStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBoardIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const step = 44.0;
    final startX = (size.width - step * 2) / 2;
    final startY = (size.height - step) / 2;

    Offset dot(int r, int c) => Offset(startX + c * step, startY + r * step);

    // Claimed left box
    final boxRect = Rect.fromCenter(
      center: Offset(startX + step / 2, startY + step / 2),
      width: step * 0.72,
      height: step * 0.72,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boxRect, const Radius.circular(8)),
      Paint()..color = AppTheme.playerBlue,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: 'M',
        style: AppTheme.displayStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppTheme.inkOnAccent,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(boxRect.center.dx - tp.width / 2, boxRect.center.dy - tp.height / 2),
    );

    // Dotted undrawn edges on right box
    final undrawn = Paint()..color = AppTheme.gridDots;
    for (final seg in [
      [dot(0, 1), dot(0, 2)],
      [dot(0, 2), dot(1, 2)],
      [dot(1, 1), dot(1, 2)],
    ]) {
      final p1 = seg[0];
      final p2 = seg[1];
      for (int i = 1; i <= 4; i++) {
        canvas.drawCircle(Offset.lerp(p1, p2, i / 5)!, 1.8, undrawn);
      }
    }

    // Drawn lines
    final blueLine = Paint()
      ..color = AppTheme.playerBlue
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    final coralLine = Paint()
      ..color = AppTheme.aiCoral
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(dot(0, 0), dot(0, 1), blueLine);
    canvas.drawLine(dot(0, 1), dot(1, 1), blueLine);
    canvas.drawLine(dot(1, 0), dot(1, 1), blueLine);
    canvas.drawLine(dot(0, 0), dot(1, 0), coralLine);

    // Dots
    final dotPaint = Paint()..color = AppTheme.textPrimary;
    for (int r = 0; r < 2; r++) {
      for (int c = 0; c < 3; c++) {
        canvas.drawCircle(dot(r, c), 4.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
