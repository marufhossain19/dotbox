import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_theme.dart';
import '../services/settings_service.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SettingsSheet(),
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

  late int _selectedTimer;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _p1NameCtrl = TextEditingController(text: _settings.p1Name);
    _p2NameCtrl = TextEditingController(text: _settings.p2Name);
    _p1InitialCtrl = TextEditingController(text: _settings.p1Initial);
    _p2InitialCtrl = TextEditingController(text: _settings.p2Initial);

    _selectedTimer = _settings.turnTimerSeconds;
    _isMuted = _settings.isSoundMuted;
  }

  @override
  void dispose() {
    _p1NameCtrl.dispose();
    _p2NameCtrl.dispose();
    _p1InitialCtrl.dispose();
    _p2InitialCtrl.dispose();
    super.dispose();
  }

  void _saveSettings() {
    _settings.setPlayer1Profile(_p1NameCtrl.text, _p1InitialCtrl.text);
    _settings.setPlayer2Profile(_p2NameCtrl.text, _p2InitialCtrl.text);
    _settings.setTurnTimerSeconds(_selectedTimer);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final currentP1Init = _p1InitialCtrl.text.trim().toUpperCase();
    final currentP2Init = _p2InitialCtrl.text.trim().toUpperCase();
    final isCollision = currentP1Init.isNotEmpty &&
        currentP2Init.isNotEmpty &&
        currentP1Init == currentP2Init;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Settings & Preferences',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, size: 20, color: AppTheme.textSecondary),
                onPressed: () {
                  _saveSettings();
                  Navigator.of(context).pop();
                },
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Initial Collision Warning Banner
                  if (isCollision)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7), // Amber 100
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCD34D), width: 1),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Color(0xFFD97706), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Both players selected '$currentP1Init'. Boxes will display P1 & P2 during matches.",
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Player 1 Profile
                  _buildSectionHeader('Player 1 (Sky Blue)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildTextField(
                          controller: _p1NameCtrl,
                          label: 'P1 Name',
                          maxLength: 14,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 1,
                        child: _buildTextField(
                          controller: _p1InitialCtrl,
                          label: 'Initial',
                          maxLength: 1,
                          isInitial: true,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Player 2 Profile
                  _buildSectionHeader('Player 2 / AI (Bright Red)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildTextField(
                          controller: _p2NameCtrl,
                          label: 'P2 Name',
                          maxLength: 14,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 1,
                        child: _buildTextField(
                          controller: _p2InitialCtrl,
                          label: 'Initial',
                          maxLength: 1,
                          isInitial: true,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Turn Timer Duration
                  _buildSectionHeader('Turn Timer Duration'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildTimerPill(0, 'Off'),
                      const SizedBox(width: 10),
                      _buildTimerPill(15, '15s'),
                      const SizedBox(width: 10),
                      _buildTimerPill(30, '30s'),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Dark Mode Setting
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border, width: 1),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _settings.isDarkMode ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                              color: AppTheme.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Pure Black Dark Mode',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: _settings.isDarkMode,
                          activeThumbColor: AppTheme.textPrimary,
                          activeTrackColor: AppTheme.border,
                          onChanged: (val) async {
                            await _settings.setDarkMode(val);
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Sound Setting
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border, width: 1),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                              color: AppTheme.textPrimary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Sound Effects & Haptics',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: !_isMuted,
                          activeThumbColor: AppTheme.textPrimary,
                          activeTrackColor: AppTheme.border,
                          onChanged: (val) async {
                            await _settings.toggleSound();
                            setState(() {
                              _isMuted = _settings.isSoundMuted;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Save and close CTA
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () {
                _saveSettings();
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.textPrimary,
                foregroundColor: AppTheme.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'Save Preferences',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: AppTheme.onPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppTheme.textSecondary,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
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
      style: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppTheme.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        filled: true,
        fillColor: AppTheme.background,
        labelStyle: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: AppTheme.textSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.textPrimary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildTimerPill(int duration, String label) {
    final isSelected = _selectedTimer == duration;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedTimer = duration;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 42,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.textPrimary : AppTheme.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppTheme.textPrimary : AppTheme.border,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isSelected ? AppTheme.onPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
