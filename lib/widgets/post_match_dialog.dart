import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import 'ds_components.dart';

class PostMatchDialog extends StatefulWidget {
  final String p1Name;
  final String p2Name;
  final String p1Initial;
  final String p2Initial;
  final bool isAiMatch;
  final int p1Score;
  final int p2Score;
  final int totalMoves;
  final Color? p1Color;
  final Color? p1TextColor;
  final Color? p2Color;
  final Color? p2TextColor;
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
    this.p1Color,
    this.p1TextColor,
    this.p2Color,
    this.p2TextColor,
    required this.onPlayAgain,
    required this.onBackToHome,
  });

  @override
  State<PostMatchDialog> createState() => _PostMatchDialogState();
}

class _PostMatchDialogState extends State<PostMatchDialog>
    with TickerProviderStateMixin {
  late AnimationController _entryController;
  late AnimationController _pulseController;
  late Animation<double> _badgeScale;
  late Animation<double> _scoreProgress;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _badgeScale = CurvedAnimation(
      parent: _entryController,
      curve: Curves.elasticOut,
    );
    _scoreProgress = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduceMotion =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduceMotion) {
        _entryController.value = 1.0;
      } else {
        _entryController.forward();
        _pulseController.repeat();
      }
    });
  }

  @override
  void dispose() {
    _entryController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isTie = widget.p1Score == widget.p2Score;
    final bool p1Won = widget.p1Score > widget.p2Score;

    final String headline;
    if (isTie) {
      headline = 'Draw';
    } else if (widget.isAiMatch) {
      headline = p1Won ? 'You win!' : 'AI wins';
    } else {
      headline = p1Won ? '${widget.p1Name} wins!' : '${widget.p2Name} wins!';
    }

    final effectiveP1Color = widget.p1Color ?? AppTheme.playerBlue;
    final effectiveP1Text = widget.p1TextColor ?? AppTheme.playerBlueText;
    final effectiveP2Color = widget.p2Color ?? AppTheme.aiCoral;
    final effectiveP2Text = widget.p2TextColor ?? AppTheme.aiCoralText;

    final ringColor = isTie
        ? AppTheme.primaryYellow
        : (p1Won ? effectiveP1Color : effectiveP2Color);

    return DotBoxDialog(
      child: AnimatedBuilder(
        animation: Listenable.merge([_entryController, _pulseController]),
        builder: (context, _) {
          final p1Display =
              (widget.p1Score * _scoreProgress.value).round();
          final p2Display =
              (widget.p2Score * _scoreProgress.value).round();

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Animated Winner Avatar / Draw Badge with pulsing ring
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_pulseController.isAnimating)
                      Transform.scale(
                        scale: 0.9 + 0.45 * _pulseController.value,
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: ringColor.withValues(
                                alpha:
                                    (1.0 - _pulseController.value) * 0.55,
                              ),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    Transform.scale(
                      scale: (0.3 + 0.7 * _badgeScale.value).clamp(0.0, 1.25),
                      child: isTie
                          ? Container(
                              width: 60,
                              height: 60,
                              decoration: const BoxDecoration(
                                color: AppTheme.primaryYellow,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.balance_rounded,
                                size: 30,
                                color: AppTheme.inkOnYellow,
                              ),
                            )
                          : DotBoxAvatar(
                              initial:
                                  p1Won ? widget.p1Initial : widget.p2Initial,
                              isAi: !p1Won && widget.isAiMatch,
                              isPlayer1: p1Won,
                              fillColor:
                                  p1Won ? effectiveP1Color : effectiveP2Color,
                              size: 60,
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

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

              // Final scores card with animated count-up
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
                            widget.p1Name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: effectiveP1Text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$p1Display',
                            style: AppTheme.displayStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w700,
                              color: effectiveP1Text,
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
                            widget.p2Name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: effectiveP2Text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$p2Display',
                            style: AppTheme.displayStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w700,
                              color: effectiveP2Text,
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
                  widget.onPlayAgain();
                },
                height: 54,
                fontSize: 18,
              ),
              const SizedBox(height: 10),
              DotBoxSecondaryButton(
                label: 'Home',
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onBackToHome();
                },
                height: 50,
                fontSize: 18,
              ),
            ],
          );
        },
      ),
    );
  }
}
