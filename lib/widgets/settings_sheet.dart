import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
                              const SizedBox(height: 14),
                              _rowHeader(
                                'Your color',
                                'Line and claimed box color in AI, Online & local matches',
                              ),
                              const SizedBox(height: 10),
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

  Widget _buildColorPickerRow({
    required String selectedId,
    required ValueChanged<String> onSelect,
  }) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final colorOpt in AppTheme.playerColors)
          Semantics(
            button: true,
            selected: colorOpt.id == selectedId,
            label: '${colorOpt.name} color',
            child: GestureDetector(
              onTap: () => onSelect(colorOpt.id),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colorOpt.fill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colorOpt.id == selectedId
                        ? AppTheme.textPrimary
                        : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                child: colorOpt.id == selectedId
                    ? Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: AppTheme.inkOnAccent,
                      )
                    : null,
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
