import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_theme.dart';
import '../models/game_models.dart';
import '../services/settings_service.dart';
import '../widgets/dotbox_logo.dart';
import '../widgets/rules_dialog.dart';
import '../widgets/settings_sheet.dart';
import 'game_screen.dart';
import 'splash_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  GameMode _selectedMode = GameMode.ai;
  AiDifficulty _selectedDifficulty = AiDifficulty.tactical;
  OnlineRole _selectedRole = OnlineRole.host;
  int _selectedGridSize = 3; // 3 = 3x3 boxes, 4 = 4x4, 5 = 5x5

  late TextEditingController _roomCodeCtrl;

  String _lastGeneratedCode = '';

  @override
  void initState() {
    super.initState();
    _lastGeneratedCode = _generateRoomCode();
    _roomCodeCtrl = TextEditingController(text: _lastGeneratedCode);
  }

  @override
  void dispose() {
    _roomCodeCtrl.dispose();
    super.dispose();
  }

  String _generateRoomCode() {
    final rng = Random();
    return (1000 + rng.nextInt(9000)).toString();
  }

  void _onStartPressed() {
    if (_selectedMode == GameMode.online) {
      final code = _roomCodeCtrl.text.trim();
      if (code.length < 4) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter a valid 4-digit room code.'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => GameScreen(
          gameMode: _selectedMode,
          aiDifficulty: _selectedDifficulty,
          onlineRole: _selectedRole,
          gridSize: _selectedGridSize,
          roomCode: _selectedMode == GameMode.online ? _roomCodeCtrl.text.trim() : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        PageRouteBuilder(
                          pageBuilder: (context, anim, secAnim) =>
                              const SplashScreen(isReplay: true),
                          transitionsBuilder: (context, anim, secAnim, child) {
                            return FadeTransition(opacity: anim, child: child);
                          },
                        ),
                      );
                    },
                    child: const DotBoxLogo(size: 28, showWordmark: false),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'DotBox',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const Spacer(),
                  // Rules button
                  IconButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const RulesDialog(),
                      );
                    },
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border, width: 1),
                      ),
                      child: Center(
                        child: Text(
                          '?',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(width: 6),
                  // Dark mode toggle button
                  IconButton(
                    onPressed: () {
                      SettingsService().toggleDarkMode();
                      setState(() {});
                    },
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border, width: 1),
                      ),
                      child: Icon(
                        SettingsService().isDarkMode
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        size: 18,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(width: 6),
                  // Settings button
                  IconButton(
                    onPressed: () => SettingsSheet.show(context),
                    icon: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border, width: 1),
                      ),
                      child: Icon(
                        Icons.settings_outlined,
                        size: 18,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Game Mode',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card 1: Player vs AI
                    _buildModeCard(
                      mode: GameMode.ai,
                      title: 'Player vs AI',
                      subtitle: 'Sharpen your strategy against adaptive algorithms',
                      icon: Icons.smart_toy_outlined,
                      expandedChild: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          Divider(height: 1, color: AppTheme.border),
                          const SizedBox(height: 12),
                          Text(
                            'AI Difficulty',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _buildDifficultySegment(AiDifficulty.casual, 'Casual'),
                              const SizedBox(width: 8),
                              _buildDifficultySegment(AiDifficulty.tactical, 'Tactical'),
                              const SizedBox(width: 8),
                              _buildDifficultySegment(AiDifficulty.master, 'Master'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card 2: Pass & Play (Local 2P)
                    _buildModeCard(
                      mode: GameMode.passAndPlay,
                      title: 'Player vs Player',
                      subtitle: 'Pass & Play on a single device with friends',
                      icon: Icons.people_outline_rounded,
                    ),
                    const SizedBox(height: 12),

                    // Card 3: Online Multiplayer
                    _buildModeCard(
                      mode: GameMode.online,
                      title: 'Online Multiplayer',
                      subtitle: 'Realtime synchronized matchmaking via room codes',
                      icon: Icons.wifi_tethering_rounded,
                      expandedChild: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          Divider(height: 1, color: AppTheme.border),
                          const SizedBox(height: 12),

                          // Role Selector First
                          Text(
                            'Online Mode',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _buildRoleSegment(
                                role: OnlineRole.host,
                                label: 'Create Room',
                              ),
                              const SizedBox(width: 8),
                              _buildRoleSegment(
                                role: OnlineRole.join,
                                label: 'Join Room',
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // If Create Room: show generated code display
                          if (_selectedRole == OnlineRole.host) ...[
                            Text(
                              'Room Code',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppTheme.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.border, width: 1.2),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _roomCodeCtrl.text,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 6.0,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        onPressed: () {
                                          setState(() {
                                            _lastGeneratedCode = _generateRoomCode();
                                            _roomCodeCtrl.text = _lastGeneratedCode;
                                          });
                                        },
                                        tooltip: 'Generate New Code',
                                        icon: const Icon(Icons.refresh_rounded, size: 20),
                                        visualDensity: VisualDensity.compact,
                                        color: AppTheme.textPrimary,
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        onPressed: () {
                                          Clipboard.setData(ClipboardData(text: _roomCodeCtrl.text));
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text('Room code copied!'),
                                              duration: Duration(seconds: 1),
                                            ),
                                          );
                                        },
                                        tooltip: 'Copy Code',
                                        icon: const Icon(Icons.copy_rounded, size: 20),
                                        visualDensity: VisualDensity.compact,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Share this code with your opponent, then tap Start Match.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ] else ...[
                            // If Join Room: show input of typing code
                            Text(
                              'Enter Host\'s 4-Digit Code',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _roomCodeCtrl,
                                    keyboardType: TextInputType.number,
                                    maxLength: 4,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 4.0,
                                      color: AppTheme.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      counterText: '',
                                      filled: true,
                                      fillColor: AppTheme.background,
                                      hintText: 'Enter Code',
                                      hintStyle: GoogleFonts.plusJakartaSans(
                                        color: AppTheme.textSecondary.withValues(alpha: 0.5),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.0,
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: AppTheme.border,
                                          width: 1,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: AppTheme.textPrimary,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: () async {
                                    final data = await Clipboard.getData('text/plain');
                                    if (data?.text != null && data!.text!.trim().isNotEmpty) {
                                      setState(() {
                                        _roomCodeCtrl.text = data.text!.trim().replaceAll(RegExp(r'\D'), '');
                                      });
                                    }
                                  },
                                  tooltip: 'Paste Code',
                                  icon: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: AppTheme.background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: AppTheme.border),
                                    ),
                                    child: const Icon(Icons.paste_rounded, size: 18),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTheme.background,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.sync_rounded, size: 14, color: AppTheme.textSecondary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Board size will sync automatically from Host.',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11,
                                        color: AppTheme.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Section 2: Board Size Selector
                    Text(
                      'Board Size',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _buildSizeCard(
                          size: 3,
                          title: '3×3 Box',
                        ),
                        const SizedBox(width: 8),
                        _buildSizeCard(
                          size: 4,
                          title: '4×4 Box',
                        ),
                        const SizedBox(width: 8),
                        _buildSizeCard(
                          size: 5,
                          title: '5×5 Box',
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // Bottom Primary CTA
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _onStartPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.textPrimary,
                    foregroundColor: AppTheme.onPrimary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Start Match',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeCard({
    required GameMode mode,
    required String title,
    required String subtitle,
    required IconData icon,
    Widget? expandedChild,
  }) {
    final isSelected = _selectedMode == mode;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedMode = mode;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppTheme.textPrimary : AppTheme.border,
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.textPrimary.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.textPrimary : AppTheme.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: isSelected ? AppTheme.onPrimary : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppTheme.textPrimary : AppTheme.border,
                      width: 2,
                    ),
                    color: isSelected ? AppTheme.textPrimary : Colors.transparent,
                  ),
                  child: isSelected
                      ? Center(
                          child: Icon(Icons.check, size: 12, color: AppTheme.onPrimary),
                        )
                      : null,
                ),
              ],
            ),
            if (isSelected && expandedChild != null)
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                child: expandedChild,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDifficultySegment(AiDifficulty diff, String label) {
    final isSelected = _selectedDifficulty == diff;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedDifficulty = diff;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 38,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.textPrimary : AppTheme.background,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppTheme.textPrimary : AppTheme.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected ? AppTheme.onPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleSegment({
    required OnlineRole role,
    required String label,
  }) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedRole = role;
            if (role == OnlineRole.join) {
              if (_roomCodeCtrl.text == _lastGeneratedCode) {
                _roomCodeCtrl.clear();
              }
            } else {
              if (_roomCodeCtrl.text.isEmpty) {
                _lastGeneratedCode = _generateRoomCode();
                _roomCodeCtrl.text = _lastGeneratedCode;
              }
            }
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 40,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.textPrimary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppTheme.textPrimary : AppTheme.border,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isSelected ? AppTheme.onPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSizeCard({
    required int size,
    required String title,
  }) {
    final isSelected = _selectedGridSize == size;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedGridSize = size;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 52,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? (AppTheme.isDark ? const Color(0xFF1E1E1E) : AppTheme.surface)
                : AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? (AppTheme.isDark ? Colors.white : AppTheme.textPrimary) : AppTheme.border,
              width: isSelected ? 1.8 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppTheme.textPrimary.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isSelected ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}
