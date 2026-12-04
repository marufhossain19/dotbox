import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_theme.dart';
import '../models/game_models.dart';
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import 'dotbox_logo.dart';
import 'ds_components.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, anim, secAnim) => const SettingsSheet(),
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

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  final _settings = SettingsService();

  late TextEditingController _p1NameCtrl;
  late TextEditingController _p2NameCtrl;
  late TextEditingController _p1InitialCtrl;
  late TextEditingController _p2InitialCtrl;

  @override
  void initState() {
    super.initState();
    _p1NameCtrl = TextEditingController(text: _settings.p1Name);
    _p2NameCtrl = TextEditingController(text: _settings.p2Name);
    _p1InitialCtrl = TextEditingController(text: _settings.p1Initial);
    _p2InitialCtrl = TextEditingController(text: _settings.p2Initial);
  }

  @override
  void dispose() {
    _saveProfiles();
    _p1NameCtrl.dispose();
    _p2NameCtrl.dispose();
    _p1InitialCtrl.dispose();
    _p2InitialCtrl.dispose();
    super.dispose();
  }

  void _saveProfiles() {
    _settings.setPlayer1Profile(_p1NameCtrl.text, _p1InitialCtrl.text);
    _settings.setPlayer2Profile(_p2NameCtrl.text, _p2InitialCtrl.text);
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      barrierColor: AppTheme.overlay,
      builder: (ctx) => DotBoxDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DotBoxLogo(size: 72, showWordmark: true),
            const SizedBox(height: 12),
            Text(
              'Version 1.0.5',
              style: AppTheme.bodyStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Classic Dots & Boxes strategy game for solo, local, and online play.',
              style: AppTheme.bodyStyle(
                fontSize: 13,
                color: AppTheme.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            DotBoxPrimaryButton(
              label: 'Close',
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
    final currentP1Init = _p1InitialCtrl.text.trim().toUpperCase();
    final currentP2Init = _p2InitialCtrl.text.trim().toUpperCase();
    final isCollision = currentP1Init.isNotEmpty &&
        currentP2Init.isNotEmpty &&
        currentP1Init == currentP2Init;

    return AnimatedBuilder(
      animation: _settings,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppTheme.background,
          body: SafeArea(
            child: Column(
              children: [
                // Header: Back + title "Settings"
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
                        onPressed: () {
                          _saveProfiles();
                          Navigator.of(context).pop();
                        },
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Settings',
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
                        // APPEARANCE
                        Text('APPEARANCE', style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),
                        _surfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _rowHeader(
                                'Theme',
                                'Choose dark, light, or match your device',
                              ),
                              const SizedBox(height: 12),
                              DotBoxSegmentedControl<ThemeMode>(
                                items: const [
                                  (value: ThemeMode.system, label: 'System'),
                                  (value: ThemeMode.dark, label: 'Dark'),
                                  (value: ThemeMode.light, label: 'Light'),
                                ],
                                selected: _settings.themeMode,
                                onChanged: (mode) {
                                  _settings.setThemeMode(mode);
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // SOUND & HAPTICS
                        Text('SOUND & HAPTICS',
                            style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),
                        _surfaceCard(
                          child: Column(
                            children: [
                              _toggleRow(
                                title: 'Sound effects',
                                subtitle: 'Acoustic taps, captures, and fanfare',
                                value: !_settings.isSoundMuted,
                                onChanged: (_) => _settings.toggleSound(),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              _toggleRow(
                                title: 'Haptics',
                                subtitle: 'Tactile feedback on lines and boxes',
                                value: _settings.hapticsEnabled,
                                onChanged: (val) =>
                                    _settings.setHapticsEnabled(val),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // GAMEPLAY DEFAULTS
                        Text('GAMEPLAY DEFAULTS',
                            style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),
                        _surfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _rowHeader(
                                'Default AI difficulty',
                                'Pre-selected level on the home screen',
                              ),
                              const SizedBox(height: 10),
                              DotBoxSegmentedControl<AiDifficulty>(
                                items: const [
                                  (value: AiDifficulty.casual, label: 'Casual'),
                                  (
                                    value: AiDifficulty.tactical,
                                    label: 'Tactical'
                                  ),
                                  (value: AiDifficulty.master, label: 'Master'),
                                ],
                                selected: _settings.defaultDifficulty,
                                onChanged: (diff) =>
                                    _settings.setDefaultDifficulty(diff),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              _rowHeader(
                                'Default board size',
                                'Pre-selected grid size for new matches',
                              ),
                              const SizedBox(height: 10),
                              DotBoxSegmentedControl<int>(
                                items: const [
                                  (value: 3, label: '3×3'),
                                  (value: 4, label: '4×4'),
                                  (value: 5, label: '5×5'),
                                ],
                                selected: _settings.defaultBoardSize,
                                onChanged: (size) =>
                                    _settings.setDefaultBoardSize(size),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              _rowHeader(
                                'Turn timer',
                                'Auto-play a move when time expires',
                              ),
                              const SizedBox(height: 10),
                              DotBoxSegmentedControl<int>(
                                items: const [
                                  (value: 0, label: 'Off'),
                                  (value: 15, label: '15s'),
                                  (value: 30, label: '30s'),
                                ],
                                selected: _settings.turnTimerSeconds,
                                onChanged: (sec) =>
                                    _settings.setTurnTimerSeconds(sec),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // PLAYER PROFILE
                        Text('PLAYERS', style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),
                        _surfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (isCollision) ...[
                                Container(
                                  margin: const EdgeInsets.only(bottom: 14),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surface2,
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusInput),
                                    border: Border.all(
                                      color: AppTheme.primaryYellow,
                                      width: AppTheme.borderWidth,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppTheme.primaryYellow,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          "Both players use '$currentP1Init'. Boxes will show P1 & P2.",
                                          style: AppTheme.bodyStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              _rowHeader(
                                'Player name',
                                'Shown on the scoreboard and claimed boxes',
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: _buildTextField(
                                      controller: _p1NameCtrl,
                                      label: 'Your name',
                                      maxLength: 14,
                                      onChanged: (_) => _saveProfiles(),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 1,
                                    child: _buildTextField(
                                      controller: _p1InitialCtrl,
                                      label: 'Initial',
                                      maxLength: 1,
                                      isInitial: true,
                                      onChanged: (_) {
                                        _saveProfiles();
                                        setState(() {});
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              _buildColorHeaderRow(
                                title: 'Your color',
                                subtitle:
                                    'Line & box color in AI, Online & local matches',
                                initial: _p1InitialCtrl.text.trim().isEmpty
                                    ? 'M'
                                    : _p1InitialCtrl.text.trim().toUpperCase(),
                                colorOpt: AppTheme.colorById(_settings.p1ColorId),
                              ),
                              const SizedBox(height: 12),
                              _buildColorPickerRow(
                                selectedId: _settings.p1ColorId,
                                onSelect: (id) {
                                  SoundService().playSelectBlip();
                                  _settings.setPlayer1Color(id);
                                },
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                child: Divider(height: 1, color: AppTheme.border),
                              ),
                              _rowHeader(
                                'Player 2 (Pass & Play)',
                                'Local opponent name, box initial, and color',
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: _buildTextField(
                                      controller: _p2NameCtrl,
                                      label: 'Player 2 name',
                                      maxLength: 14,
                                      onChanged: (_) => _saveProfiles(),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 1,
                                    child: _buildTextField(
                                      controller: _p2InitialCtrl,
                                      label: 'Initial',
                                      maxLength: 1,
                                      isInitial: true,
                                      onChanged: (_) {
                                        _saveProfiles();
                                        setState(() {});
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _buildColorHeaderRow(
                                title: 'Player 2 color',
                                subtitle: 'Used in Pass & Play matches',
                                initial: _p2InitialCtrl.text.trim().isEmpty
                                    ? 'B'
                                    : _p2InitialCtrl.text.trim().toUpperCase(),
                                colorOpt: AppTheme.colorById(_settings.p2ColorId),
                              ),
                              const SizedBox(height: 12),
                              _buildColorPickerRow(
                                selectedId: _settings.p2ColorId,
                                onSelect: (id) {
                                  SoundService().playSelectBlip();
                                  _settings.setPlayer2Color(id);
                                },
                              ),
                              if (AppTheme.colorsAreTooClose(
                                AppTheme.colorById(_settings.p1ColorId),
                                AppTheme.colorById(_settings.p2ColorId),
                              )) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppTheme.primaryYellow,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Shades are too close — matches will fall back to Blue & Coral.',
                                        style: AppTheme.bodyStyle(
                                          fontSize: 12,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // ABOUT
                        Text('ABOUT', style: AppTheme.sectionLabelStyle()),
                        const SizedBox(height: 10),
                        Material(
                          color: AppTheme.surface,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusCard),
                          child: InkWell(
                            onTap: _showAboutDialog,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 60),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusCard),
                                border: Border.all(
                                  color: AppTheme.border,
                                  width: AppTheme.borderWidth,
                                ),
                              ),
                              child: Row(
                                children: [
                                  const DotBoxLogo(
                                    size: 28,
                                    showWordmark: false,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'About DotBox',
                                          style: AppTheme.bodyStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          'Version 1.0.5',
                                          style: AppTheme.bodyStyle(
                                            fontSize: 13,
                                            color: AppTheme.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: AppTheme.surface,
                          borderRadius:
                              BorderRadius.circular(AppTheme.radiusCard),
                          child: InkWell(
                            onTap: _showDeveloperDialog,
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusCard),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 60),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusCard),
                                border: Border.all(
                                  color: AppTheme.border,
                                  width: AppTheme.borderWidth,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.code_rounded,
                                    size: 26,
                                    color: AppTheme.textPrimary,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      'Developer Info',
                                      style: AppTheme.bodyStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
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

  Future<void> _openSocialUrl(String url) async {
    SoundService().playIconTick();
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        showDotBoxSnackBar(context, 'Could not open link.', isError: true);
      }
    } catch (_) {
      if (mounted) {
        showDotBoxSnackBar(context, 'Could not open link.', isError: true);
      }
    }
  }

  void _showDeveloperDialog() {
    SoundService().playIconTick();
    showDialog(
      context: context,
      barrierColor: AppTheme.overlay,
      builder: (ctx) => DotBoxDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.borderStrong,
                  width: AppTheme.borderWidth,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'assets/file_00000000752881f4905e67938d6eac4a.png',
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Maruf Hossain',
              style: AppTheme.displayStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Developer · DotBox',
              style: AppTheme.bodyStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _socialIcon(
                  label: 'LinkedIn',
                  url: 'https://www.linkedin.com/in/marufhossain19',
                  painter: _SocialLogoPainter(_SocialPlatform.linkedin),
                ),
                const SizedBox(width: 18),
                _socialIcon(
                  label: 'Facebook',
                  url: 'https://www.facebook.com/marufhossain19',
                  painter: _SocialLogoPainter(_SocialPlatform.facebook),
                ),
                const SizedBox(width: 18),
                _socialIcon(
                  label: 'Instagram',
                  url: 'https://www.instagram.com/maruf_here_19',
                  painter: _SocialLogoPainter(_SocialPlatform.instagram),
                ),
                const SizedBox(width: 18),
                _socialIcon(
                  label: 'GitHub',
                  url: 'https://github.com/marufhossain19',
                  painter: _SocialLogoPainter(_SocialPlatform.github),
                ),
              ],
            ),
            const SizedBox(height: 24),
            DotBoxPrimaryButton(
              label: 'Close',
              onPressed: () => Navigator.of(ctx).pop(),
              height: 48,
              fontSize: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _socialIcon({
    required String label,
    required String url,
    required CustomPainter painter,
  }) {
    return Semantics(
      button: true,
      label: 'Open $label profile',
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onTap: () => _openSocialUrl(url),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: SizedBox(
                width: 34,
                height: 34,
                child: CustomPaint(painter: painter),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _surfaceCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: AppTheme.border,
          width: AppTheme.borderWidth,
        ),
      ),
      child: child,
    );
  }

  Widget _rowHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTheme.bodyStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppTheme.bodyStyle(
            fontSize: 13,
            color: AppTheme.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _toggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(child: _rowHeader(title, subtitle)),
          const SizedBox(width: 12),
          DotBoxSwitch(
            value: value,
            onChanged: onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }

  Widget _buildColorHeaderRow({
    required String title,
    required String subtitle,
    required String initial,
    required PlayerColorOption colorOpt,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: AppTheme.bodyStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.surface2,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      colorOpt.name,
                      style: AppTheme.bodyStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: colorOpt.textColor(AppTheme.isDark),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // Live claimed-box preview tile
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colorOpt.fill,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            initial,
            style: AppTheme.displayStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkOnAccent,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildColorPickerRow({
    required String selectedId,
    required ValueChanged<String> onSelect,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final colorOpt in AppTheme.playerColors)
          Semantics(
            button: true,
            selected: colorOpt.id == selectedId,
            label: '${colorOpt.name} color',
            child: GestureDetector(
              onTap: () => onSelect(colorOpt.id),
              child: SizedBox(
                width: 36,
                height: 44,
                child: Center(
                  child: Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: colorOpt.id == selectedId
                          ? Border.all(
                              color: AppTheme.textPrimary,
                              width: 2.0,
                            )
                          : null,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colorOpt.fill,
                        shape: BoxShape.circle,
                      ),
                      child: colorOpt.id == selectedId
                          ? Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: AppTheme.inkOnAccent,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    int? maxLength,
    bool isInitial = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      maxLength: maxLength,
      textCapitalization:
          isInitial ? TextCapitalization.characters : TextCapitalization.words,
      inputFormatters: isInitial
          ? [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z]')),
              LengthLimitingTextInputFormatter(1),
            ]
          : null,
      onChanged: onChanged,
      style: AppTheme.bodyStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        filled: true,
        fillColor: AppTheme.surface2,
      ),
    );
  }
}

enum _SocialPlatform { linkedin, facebook, instagram, github }

class _SocialLogoPainter extends CustomPainter {
  final _SocialPlatform platform;

  _SocialLogoPainter(this.platform);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final boxRadius = Radius.circular(w * 0.22);

    switch (platform) {
      case _SocialPlatform.linkedin:
        // LinkedIn blue rounded square + white "in"
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), boxRadius),
          Paint()..color = const Color(0xFF0A66C2),
        );
        final fg = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(w * 0.29, h * 0.29), w * 0.075, fg);
        canvas.drawRect(
          Rect.fromLTWH(w * 0.225, h * 0.42, w * 0.13, h * 0.37),
          fg,
        );
        canvas.drawRect(
          Rect.fromLTWH(w * 0.44, h * 0.42, w * 0.125, h * 0.37),
          fg,
        );
        final nPath = Path()
          ..moveTo(w * 0.56, h * 0.50)
          ..quadraticBezierTo(w * 0.65, h * 0.39, w * 0.74, h * 0.44)
          ..quadraticBezierTo(w * 0.80, h * 0.48, w * 0.80, h * 0.58)
          ..lineTo(w * 0.80, h * 0.79)
          ..lineTo(w * 0.675, h * 0.79)
          ..lineTo(w * 0.675, h * 0.58)
          ..quadraticBezierTo(w * 0.675, h * 0.51, w * 0.615, h * 0.51)
          ..quadraticBezierTo(w * 0.56, h * 0.51, w * 0.56, h * 0.58)
          ..close();
        canvas.drawPath(nPath, fg);
        break;

      case _SocialPlatform.facebook:
        // Facebook blue rounded square + white "f"
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), boxRadius),
          Paint()..color = const Color(0xFF1877F2),
        );
        final fPath = Path()
          ..moveTo(w * 0.65, h * 0.56)
          ..lineTo(w * 0.68, h * 0.42)
          ..lineTo(w * 0.56, h * 0.42)
          ..lineTo(w * 0.56, h * 0.33)
          ..quadraticBezierTo(w * 0.56, h * 0.27, w * 0.63, h * 0.27)
          ..lineTo(w * 0.69, h * 0.27)
          ..lineTo(w * 0.69, h * 0.15)
          ..quadraticBezierTo(w * 0.62, h * 0.14, w * 0.57, h * 0.14)
          ..quadraticBezierTo(w * 0.43, h * 0.14, w * 0.43, h * 0.31)
          ..lineTo(w * 0.43, h * 0.42)
          ..lineTo(w * 0.33, h * 0.42)
          ..lineTo(w * 0.33, h * 0.56)
          ..lineTo(w * 0.43, h * 0.56)
          ..lineTo(w * 0.43, h * 1.00)
          ..lineTo(w * 0.56, h * 1.00)
          ..lineTo(w * 0.56, h * 0.56)
          ..close();
        canvas.drawPath(fPath, Paint()..color = Colors.white);
        break;

      case _SocialPlatform.instagram:
        // Instagram gradient rounded square + white camera glyph
        final rect = Rect.fromLTWH(0, 0, w, h);
        final grad = const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            Color(0xFFFEDA75),
            Color(0xFFFA7E1E),
            Color(0xFFD62976),
            Color(0xFF962FBF),
            Color(0xFF4F5BD5),
          ],
        ).createShader(rect);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, boxRadius),
          Paint()..shader = grad,
        );
        final stroke = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.08;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.18, h * 0.18, w * 0.64, h * 0.64),
            Radius.circular(w * 0.16),
          ),
          stroke,
        );
        canvas.drawCircle(Offset(w / 2, h / 2), w * 0.155, stroke);
        canvas.drawCircle(
          Offset(w * 0.69, h * 0.31),
          w * 0.055,
          Paint()..color = Colors.white,
        );
        break;

      case _SocialPlatform.github:
        // GitHub dark rounded square + white Octocat silhouette
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), boxRadius),
          Paint()..color = const Color(0xFF24292F),
        );
        final fg = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
        final path = Path()
          ..moveTo(w * 0.50, h * 0.14)
          ..cubicTo(w * 0.30, h * 0.14, w * 0.14, h * 0.30, w * 0.14, h * 0.50)
          ..cubicTo(w * 0.14, h * 0.66, w * 0.24, h * 0.79, w * 0.38, h * 0.84)
          ..cubicTo(w * 0.40, h * 0.85, w * 0.41, h * 0.83, w * 0.41, h * 0.82)
          ..lineTo(w * 0.41, h * 0.75)
          ..cubicTo(w * 0.31, h * 0.77, w * 0.29, h * 0.71, w * 0.29, h * 0.71)
          ..cubicTo(w * 0.27, h * 0.67, w * 0.25, h * 0.65, w * 0.25, h * 0.65)
          ..cubicTo(w * 0.22, h * 0.63, w * 0.25, h * 0.63, w * 0.25, h * 0.63)
          ..cubicTo(w * 0.29, h * 0.64, w * 0.31, h * 0.67, w * 0.31, h * 0.67)
          ..cubicTo(w * 0.34, h * 0.72, w * 0.39, h * 0.71, w * 0.41, h * 0.70)
          ..cubicTo(w * 0.42, h * 0.68, w * 0.43, h * 0.66, w * 0.44, h * 0.65)
          ..cubicTo(w * 0.36, h * 0.64, w * 0.27, h * 0.61, w * 0.27, h * 0.48)
          ..cubicTo(w * 0.27, h * 0.44, w * 0.29, h * 0.41, w * 0.31, h * 0.38)
          ..cubicTo(w * 0.31, h * 0.37, w * 0.29, h * 0.34, w * 0.31, h * 0.29)
          ..cubicTo(w * 0.31, h * 0.29, w * 0.35, h * 0.28, w * 0.41, h * 0.33)
          ..cubicTo(w * 0.44, h * 0.32, w * 0.47, h * 0.32, w * 0.50, h * 0.32)
          ..cubicTo(w * 0.53, h * 0.32, w * 0.56, h * 0.32, w * 0.59, h * 0.33)
          ..cubicTo(w * 0.65, h * 0.28, w * 0.69, h * 0.29, w * 0.69, h * 0.29)
          ..cubicTo(w * 0.71, h * 0.34, w * 0.69, h * 0.37, w * 0.69, h * 0.38)
          ..cubicTo(w * 0.71, h * 0.41, w * 0.73, h * 0.44, w * 0.73, h * 0.48)
          ..cubicTo(w * 0.73, h * 0.61, w * 0.64, h * 0.64, w * 0.56, h * 0.65)
          ..cubicTo(w * 0.57, h * 0.66, w * 0.59, h * 0.68, w * 0.59, h * 0.72)
          ..lineTo(w * 0.59, h * 0.82)
          ..cubicTo(w * 0.59, h * 0.83, w * 0.60, h * 0.85, w * 0.62, h * 0.84)
          ..cubicTo(w * 0.76, h * 0.79, w * 0.86, h * 0.66, w * 0.86, h * 0.50)
          ..cubicTo(w * 0.86, h * 0.30, w * 0.70, h * 0.14, w * 0.50, h * 0.14)
          ..close();
        canvas.drawPath(path, fg);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _SocialLogoPainter oldDelegate) =>
      oldDelegate.platform != platform;
}
