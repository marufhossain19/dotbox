import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../constants/app_theme.dart';

class DotBoxLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final double dotProgress;
  final double dashedProgress;
  final double solidBoxProgress;
  final double wordmarkProgress;
  final bool appIconStyle;
  final Color? backgroundColor;
  final Color? dotColor;
  final Color? solidBoxColor;
  final Color? dashedColor;

  const DotBoxLogo({
    super.key,
    this.size = 120,
    this.showWordmark = true,
    this.dotProgress = 1.0,
    this.dashedProgress = 1.0,
    this.solidBoxProgress = 1.0,
    this.wordmarkProgress = 1.0,
    this.appIconStyle = false,
    this.backgroundColor,
    this.dotColor,
    this.solidBoxColor,
    this.dashedColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFFAFAFA) : const Color(0xFF111111);
    final mutedColor = isDark ? const Color(0xFFA1A1A6) : const Color(0xFF5F6368);

    final effectiveDotColor =
        dotColor ?? (appIconStyle ? Colors.white : textColor);
    final effectiveSolidColor =
        solidBoxColor ?? (appIconStyle ? Colors.white : textColor);
    final effectiveDashedColor =
        dashedColor ?? (appIconStyle ? const Color(0xFFA1A1A6) : mutedColor);
    final effectiveBgColor =
        backgroundColor ?? (appIconStyle ? Colors.black : Colors.transparent);

    Widget logoWidget = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DotBoxLogoPainter(
          dotProgress: dotProgress,
          dashedProgress: dashedProgress,
          solidBoxProgress: solidBoxProgress,
          dotColor: effectiveDotColor,
          solidBoxColor: effectiveSolidColor,
          dashedColor: effectiveDashedColor,
        ),
      ),
    );

    if (effectiveBgColor != Colors.transparent) {
      logoWidget = Container(
        width: size,
        height: size,
        color: effectiveBgColor,
        child: logoWidget,
      );
    }

    if (!showWordmark) {
      return logoWidget;
    }

    final double titleFontSize = (size * 0.28).clamp(18.0, 42.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        logoWidget,
        SizedBox(height: size * 0.12),
        Opacity(
          opacity: wordmarkProgress.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - wordmarkProgress) * 12.0),
            child: Text(
              'DotBox',
              style: AppTheme.displayStyle(
                fontSize: titleFontSize,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: -0.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DotBoxLogoPainter extends CustomPainter {
  final double dotProgress;
  final double dashedProgress;
  final double solidBoxProgress;
  final Color dotColor;
  final Color solidBoxColor;
  final Color dashedColor;

  _DotBoxLogoPainter({
    required this.dotProgress,
    required this.dashedProgress,
    required this.solidBoxProgress,
    required this.dotColor,
    required this.solidBoxColor,
    required this.dashedColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Square grid area with padding
    final padding = size.width * 0.12;
    final gridWidth = size.width - (padding * 2);
    final step = gridWidth / 2.0;

    // 3x3 positions (r: 0..2, c: 0..2)
    Offset getDotPos(int r, int c) {
      return Offset(padding + c * step, padding + r * step);
    }

    final dotRadius = (size.width * 0.062).clamp(2.2, 7.5);
    final solidLineWidth = (size.width * 0.082).clamp(2.6, 9.0);
    final dashedLineWidth = (size.width * 0.042).clamp(1.6, 4.5);

    final dotPaint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;

    // 1. Draw 8 Dashed Remaining Grid Segments
    if (dashedProgress > 0) {
      final dashPaint = Paint()
        ..color = dashedColor.withValues(alpha: (dashedColor == AppTheme.textPrimary ? 0.35 * dashedProgress : 1.0 * dashedProgress).clamp(0.0, 1.0))
        ..strokeWidth = dashedLineWidth
        ..style = PaintingStyle.stroke;

      final remainingSegments = [
        // Horizontal:
        [getDotPos(0, 1), getDotPos(0, 2)],
        [getDotPos(1, 1), getDotPos(1, 2)],
        [getDotPos(2, 0), getDotPos(2, 1)],
        [getDotPos(2, 1), getDotPos(2, 2)],
        // Vertical:
        [getDotPos(0, 2), getDotPos(1, 2)],
        [getDotPos(1, 0), getDotPos(2, 0)],
        [getDotPos(1, 1), getDotPos(2, 1)],
        [getDotPos(1, 2), getDotPos(2, 2)],
      ];

      for (final seg in remainingSegments) {
        _drawDashedLine(canvas, seg[0], seg[1], dashPaint, size.width * 0.045);
      }
    }

    // 2. Draw Top-Left 1x1 Box with thick solid lines clockwise
    // Corner dots: (0,0) -> (0,1) -> (1,1) -> (1,0) -> (0,0)
    if (solidBoxProgress > 0) {
      final solidPaint = Paint()
        ..color = solidBoxColor
        ..strokeWidth = solidLineWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final p0 = getDotPos(0, 0);
      final p1 = getDotPos(0, 1);
      final p2 = getDotPos(1, 1);
      final p3 = getDotPos(1, 0);

      final totalPerimeter = step * 4;
      final currentLength = totalPerimeter * solidBoxProgress.clamp(0.0, 1.0);

      final boxPath = Path();
      boxPath.moveTo(p0.dx, p0.dy);

      if (currentLength <= step) {
        final t = currentLength / step;
        boxPath.lineTo(p0.dx + (p1.dx - p0.dx) * t, p0.dy);
      } else if (currentLength <= step * 2) {
        boxPath.lineTo(p1.dx, p1.dy);
        final t = (currentLength - step) / step;
        boxPath.lineTo(p1.dx, p1.dy + (p2.dy - p1.dy) * t);
      } else if (currentLength <= step * 3) {
        boxPath.lineTo(p1.dx, p1.dy);
        boxPath.lineTo(p2.dx, p2.dy);
        final t = (currentLength - step * 2) / step;
        boxPath.lineTo(p2.dx + (p3.dx - p2.dx) * t, p2.dy);
      } else {
        boxPath.lineTo(p1.dx, p1.dy);
        boxPath.lineTo(p2.dx, p2.dy);
        boxPath.lineTo(p3.dx, p3.dy);
        final t = (currentLength - step * 3) / step;
        boxPath.lineTo(p3.dx, p3.dy + (p0.dy - p3.dy) * t);
      }

      canvas.drawPath(boxPath, solidPaint);
    }

    // 3. Draw 9 Solid Black Circular Dots
    if (dotProgress > 0) {
      for (int r = 0; r < 3; r++) {
        for (int c = 0; c < 3; c++) {
          final index = r * 3 + c;
          // Staggered pop for each dot
          final dotStart = (index / 9.0) * 0.6;
          final localT = ((dotProgress - dotStart) / 0.4).clamp(0.0, 1.0);
          if (localT > 0) {
            final scale = Curves.elasticOut.transform(localT);
            final pos = getDotPos(r, c);
            canvas.drawCircle(pos, dotRadius * scale, dotPaint);
          }
        }
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint, double dashWidth) {
    final double dx = p2.dx - p1.dx;
    final double dy = p2.dy - p1.dy;
    final double distance = math.sqrt(dx * dx + dy * dy);
    final double dashSpace = dashWidth * 0.75;
    double current = 0.0;

    while (current < distance) {
      final double next = math.min(current + dashWidth, distance);
      final double t1 = current / distance;
      final double t2 = next / distance;
      canvas.drawLine(
        Offset(p1.dx + dx * t1, p1.dy + dy * t1),
        Offset(p1.dx + dx * t2, p1.dy + dy * t2),
        paint,
      );
      current += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DotBoxLogoPainter oldDelegate) {
    return oldDelegate.dotProgress != dotProgress ||
        oldDelegate.dashedProgress != dashedProgress ||
        oldDelegate.solidBoxProgress != solidBoxProgress ||
        oldDelegate.dotColor != dotColor ||
        oldDelegate.solidBoxColor != solidBoxColor ||
        oldDelegate.dashedColor != dashedColor;
  }
}
