import 'package:flutter/material.dart';
import '../constants/app_theme.dart';
import '../services/stats_service.dart';
import '../widgets/ds_components.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  static Future<void> show(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, anim, secAnim) => const StatsScreen(),
        transitionDuration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
        transitionsBuilder: (context, anim, secAnim, child) {
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.03, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _confirmReset(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: AppTheme.overlay,
      builder: (ctx) => DotBoxDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Reset stats?',
              style: AppTheme.displayStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'This will clear your match history, win streaks, and AI badges.',
              style: AppTheme.bodyStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            DotBoxDestructiveButton(
              label: 'Reset all stats',
              onPressed: () {
                StatsService().resetStats();
                Navigator.of(ctx).pop();
                showDotBoxSnackBar(context, 'Stats reset.');
              },
              height: 50,
              fontSize: 18,
            ),
            const SizedBox(height: 10),
            DotBoxSecondaryButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(ctx).pop(),
              height: 48,
              fontSize: 18,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stats = StatsService();

    return AnimatedBuilder(
      animation: stats,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppTheme.background,
          body: SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.screenPaddingH,
                    AppTheme.screenPaddingTop - 4,
                    AppTheme.screenPaddingH,
                    12,
                  ),
                  child: Row(
                    children: [
                      DotBoxIconButton(
                        icon: Icons.chevron_left_rounded,
                        semanticLabel: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Stats & Badges',
                        style: AppTheme.displayStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.screenPaddingH,
                      4,
                      AppTheme.screenPaddingH,
                      AppTheme.screenPaddingBottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('OVERVIEW', style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),

                        // 3 Summary Stat Tiles
                        Row(
                          children: [
                            _summaryTile(
                              label: 'Matches',
                              value: '${stats.gamesPlayed}',
                              color: AppTheme.textPrimary,
                            ),
                            const SizedBox(width: 10),
                            _summaryTile(
                              label: 'Win rate',
                              value: '${stats.winRatePercent}%',
                              color: AppTheme.playerBlueText,
                            ),
                            const SizedBox(width: 10),
                            _summaryTile(
                              label: 'Boxes',
                              value: '${stats.totalBoxesCaptured}',
                              color: AppTheme.aiCoralText,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Streaks & W/L/D Card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            border: Border.all(
                              color: AppTheme.border,
                              width: AppTheme.borderWidth,
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _streakColumn(
                                      icon: Icons.local_fire_department_rounded,
                                      iconBg: AppTheme.primaryYellow,
                                      iconFg: AppTheme.inkOnYellow,
                                      label: 'Current streak',
                                      value: '${stats.currentStreak}',
                                    ),
                                  ),
                                  Container(
                                    width: 2,
                                    height: 40,
                                    color: AppTheme.border,
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 14),
                                      child: _streakColumn(
                                        icon: Icons.emoji_events_rounded,
                                        iconBg: AppTheme.playerBlue,
                                        iconFg: AppTheme.inkOnAccent,
                                        label: 'Best streak',
                                        value: '${stats.bestStreak}',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _wldItem('Wins', stats.wins,
                                      AppTheme.playerBlueText),
                                  _wldItem('Losses', stats.losses,
                                      AppTheme.aiCoralText),
                                  _wldItem('Draws', stats.draws,
                                      AppTheme.textSecondary),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // AI Badges Section
                        Text('AI BADGES', style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            border: Border.all(
                              color: AppTheme.border,
                              width: AppTheme.borderWidth,
                            ),
                          ),
                          child: Column(
                            children: [
                              _aiBadgeRow(
                                title: 'Casual Challenger',
                                subtitle: 'Beat Casual AI',
                                played: stats.casualPlayed,
                                wins: stats.casualWins,
                                badgeColor: AppTheme.playerBlue,
                                icon: Icons.smart_toy_outlined,
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              _aiBadgeRow(
                                title: 'Tactical Strategist',
                                subtitle: 'Beat Tactical AI',
                                played: stats.tacticalPlayed,
                                wins: stats.tacticalWins,
                                badgeColor: AppTheme.primaryYellow,
                                icon: Icons.psychology_outlined,
                                darkIconOnBadge: true,
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              _aiBadgeRow(
                                title: 'Master Conqueror',
                                subtitle: 'Beat Master AI',
                                played: stats.masterPlayed,
                                wins: stats.masterWins,
                                badgeColor: AppTheme.aiCoral,
                                icon: Icons.military_tech_rounded,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        if (stats.gamesPlayed > 0)
                          DotBoxSecondaryButton(
                            label: 'Reset stats',
                            icon: Icons.delete_outline_rounded,
                            onPressed: () => _confirmReset(context),
                            height: 50,
                            fontSize: 17,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _summaryTile({
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusSizeChip),
          border: Border.all(
            color: AppTheme.border,
            width: AppTheme.borderWidth,
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTheme.displayStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: color,
                tabularFigures: true,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTheme.bodyStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _streakColumn({
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconBg,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: iconFg),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: AppTheme.displayStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                height: 1.0,
                tabularFigures: true,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTheme.bodyStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _wldItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          '$count',
          style: AppTheme.displayStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: color,
            tabularFigures: true,
          ),
        ),
        Text(
          label,
          style: AppTheme.bodyStyle(
            fontSize: 12,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _aiBadgeRow({
    required String title,
    required String subtitle,
    required int played,
    required int wins,
    required Color badgeColor,
    required IconData icon,
    bool darkIconOnBadge = false,
  }) {
    final unlocked = wins > 0;
    final winRate = played == 0 ? 0 : ((wins / played) * 100).round();

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: unlocked ? badgeColor : AppTheme.surface2,
            shape: BoxShape.circle,
            border: unlocked
                ? null
                : Border.all(
                    color: AppTheme.border,
                    width: AppTheme.borderWidth,
                  ),
          ),
          child: Icon(
            unlocked ? icon : Icons.lock_outline_rounded,
            size: 22,
            color: unlocked
                ? (darkIconOnBadge ? AppTheme.inkOnYellow : AppTheme.inkOnAccent)
                : AppTheme.textMuted,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.displayStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                played == 0
                    ? subtitle
                    : '$wins ${wins == 1 ? 'win' : 'wins'} · $played played ($winRate%)',
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: unlocked ? AppTheme.primaryYellow : AppTheme.surface2,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            unlocked ? 'Unlocked' : 'Locked',
            style: AppTheme.bodyStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: unlocked ? AppTheme.inkOnYellow : AppTheme.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
