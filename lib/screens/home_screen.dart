import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_theme.dart';
import '../models/game_models.dart';
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import '../widgets/dotbox_logo.dart';
import '../widgets/ds_components.dart';
import '../widgets/rules_dialog.dart';
import '../widgets/settings_sheet.dart';
import 'game_screen.dart';
import 'splash_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  GameMode _selectedMode = GameMode.ai;
  late AiDifficulty _selectedDifficulty;
  OnlineRole _selectedRole = OnlineRole.host;
  late int _selectedGridSize;

  late TextEditingController _roomCodeCtrl;
  final FocusNode _joinFocusNode = FocusNode();
  String _lastGeneratedCode = '';
  String? _joinCodeError;

  @override
  void initState() {
    super.initState();
    _selectedDifficulty = SettingsService().defaultDifficulty;
    _selectedGridSize = SettingsService().defaultBoardSize;
    _lastGeneratedCode = _generateRoomCode();
    _roomCodeCtrl = TextEditingController(text: _lastGeneratedCode);
  }

  @override
  void dispose() {
    _roomCodeCtrl.dispose();
    _joinFocusNode.dispose();
    super.dispose();
  }

  String _generateRoomCode() {
    final rng = Random();
    return (1000 + rng.nextInt(9000)).toString();
  }

  void _onQuickMatchPressed() {
    SoundService().playPrimaryTap();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, anim, secAnim) => GameScreen(
          gameMode: GameMode.online,
          aiDifficulty: _selectedDifficulty,
          onlineRole: OnlineRole.quickMatch,
          gridSize: _selectedGridSize,
          roomCode: null,
        ),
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

  void _onStartPressed() {
    if (_selectedMode == GameMode.online &&
        _selectedRole != OnlineRole.quickMatch) {
      final code = _roomCodeCtrl.text.trim();
      if (code.length != 4 || int.tryParse(code) == null) {
        setState(() {
          _joinCodeError = 'Please enter a valid 4-digit room code.';
        });
        if (_selectedRole == OnlineRole.join) {
          _joinFocusNode.requestFocus();
        }
        showDotBoxSnackBar(
          context,
          'Please enter a valid 4-digit room code.',
          isError: true,
        );
        return;
      }
    }

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, anim, secAnim) => GameScreen(
          gameMode: _selectedMode,
          aiDifficulty: _selectedDifficulty,
          onlineRole: _selectedRole,
          gridSize: _selectedGridSize,
          roomCode: (_selectedMode == GameMode.online &&
                  _selectedRole != OnlineRole.quickMatch)
              ? _roomCodeCtrl.text.trim()
              : null,
        ),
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPaddingH,
                AppTheme.screenPaddingTop - 4,
                AppTheme.screenPaddingH,
                12,
              ),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'DotBox logo, tap to replay intro',
                    child: GestureDetector(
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const DotBoxLogo(size: 32, showWordmark: false),
                          const SizedBox(width: 10),
                          Text(
                            'DotBox',
                            style: AppTheme.displayStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  DotBoxIconButton(
                    icon: Icons.emoji_events_outlined,
                    semanticLabel: 'Stats and badges',
                    onPressed: () => StatsScreen.show(context),
                  ),
                  const SizedBox(width: 8),
                  DotBoxIconButton(
                    icon: Icons.help_outline_rounded,
                    semanticLabel: 'How to play',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const RulesDialog(),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  DotBoxIconButton(
                    icon: Icons.tune_rounded,
                    semanticLabel: 'Settings',
                    onPressed: () async {
                      await SettingsSheet.show(context);
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.screenPaddingH,
                  vertical: 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SELECT GAME MODE',
                      style: AppTheme.sectionLabelStyle(),
                    ),
                    const SizedBox(height: 12),

                    // Card 1: Player vs AI
                    _buildModeCard(
                      mode: GameMode.ai,
                      title: 'Player vs AI',
                      subtitle:
                          'Sharpen your strategy against adaptive algorithms',
                      icon: Icons.smart_toy_outlined,
                      expandedChild: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 14),
                          Divider(height: 1, color: AppTheme.border),
                          const SizedBox(height: 14),
                          Text(
                            'AI DIFFICULTY',
                            style: AppTheme.sectionLabelStyle(),
                          ),
                          const SizedBox(height: 10),
                          DotBoxSegmentedControl<AiDifficulty>(
                            items: const [
                              (value: AiDifficulty.casual, label: 'Casual'),
                              (value: AiDifficulty.tactical, label: 'Tactical'),
                              (value: AiDifficulty.master, label: 'Master'),
                            ],
                            selected: _selectedDifficulty,
                            onChanged: (diff) {
                              setState(() {
                                _selectedDifficulty = diff;
                              });
                            },
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Card 2: Player vs Player
                    _buildModeCard(
                      mode: GameMode.passAndPlay,
                      title: 'Player vs Player',
                      subtitle: 'Pass & play on one device',
                      icon: Icons.people_outline_rounded,
                    ),
                    const SizedBox(height: 12),

                    // Card 3: Online Multiplayer
                    _buildModeCard(
                      mode: GameMode.online,
                      title: 'Online Multiplayer',
                      subtitle: 'Real-time matches with room codes',
                      icon: Icons.language_rounded,
                      expandedChild: _buildOnlineRoomContent(),
                    ),
                    const SizedBox(height: 18),

                    // Section 2: Board Size
                    Row(
                      children: [
                        Text(
                          'BOARD SIZE',
                          style: AppTheme.sectionLabelStyle(),
                        ),
                        if (_selectedMode == GameMode.online &&
                            _selectedRole == OnlineRole.join) ...[
                          const Spacer(),
                          Text(
                            'SYNCED FROM HOST',
                            style: AppTheme.bodyStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    IgnorePointer(
                      ignoring: _selectedMode == GameMode.online &&
                          _selectedRole == OnlineRole.join,
                      child: Opacity(
                        opacity: (_selectedMode == GameMode.online &&
                                _selectedRole == OnlineRole.join)
                            ? 0.45
                            : 1.0,
                        child: Row(
                          children: [
                            _buildSizeChip(
                                size: 3, title: '3×3', sub: '9 boxes'),
                            const SizedBox(width: 10),
                            _buildSizeChip(
                                size: 4, title: '4×4', sub: '16 boxes'),
                            const SizedBox(width: 10),
                            _buildSizeChip(
                                size: 5, title: '5×5', sub: '25 boxes'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Pinned Bottom Primary CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPaddingH,
                8,
                AppTheme.screenPaddingH,
                AppTheme.screenPaddingBottom,
              ),
              child: DotBoxPrimaryButton(
                label: 'Start Match',
                icon: Icons.play_arrow_outlined,
                onPressed: _onStartPressed,
                height: 60,
                fontSize: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnlineRoomContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Divider(height: 1, color: AppTheme.border),
        const SizedBox(height: 14),

        // 1-Tap Quick Match Row
        Semantics(
          button: true,
          label: 'Quick Match. Auto-pair with an online player',
          child: Material(
            color: AppTheme.surface2,
            borderRadius: BorderRadius.circular(AppTheme.radiusSegment),
            child: InkWell(
              onTap: _onQuickMatchPressed,
              borderRadius: BorderRadius.circular(AppTheme.radiusSegment),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSegment),
                  border: Border.all(
                    color: AppTheme.borderStrong,
                    width: AppTheme.borderWidth,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryYellow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.bolt_rounded,
                        size: 20,
                        color: AppTheme.inkOnYellow,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quick Match',
                            style: AppTheme.displayStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Auto-pair with an online player',
                            style: AppTheme.bodyStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppTheme.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        Row(
          children: [
            Expanded(child: Divider(height: 1, color: AppTheme.border)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'OR ROOM CODE',
                style: AppTheme.bodyStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 11 * 0.08,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
            Expanded(child: Divider(height: 1, color: AppTheme.border)),
          ],
        ),
        const SizedBox(height: 14),

        // Create Room / Join Room segmented control
        DotBoxSegmentedControl<OnlineRole>(
          items: const [
            (value: OnlineRole.host, label: 'Create Room'),
            (value: OnlineRole.join, label: 'Join Room'),
          ],
          selected: _selectedRole,
          onChanged: (role) {
            setState(() {
              _selectedRole = role;
              _joinCodeError = null;
              if (role == OnlineRole.join) {
                if (_roomCodeCtrl.text == _lastGeneratedCode) {
                  _roomCodeCtrl.clear();
                }
              } else if (role == OnlineRole.host) {
                if (_roomCodeCtrl.text.isEmpty ||
                    _roomCodeCtrl.text.length != 4) {
                  _lastGeneratedCode = _generateRoomCode();
                  _roomCodeCtrl.text = _lastGeneratedCode;
                }
              }
            });
          },
        ),
        const SizedBox(height: 16),

        Text(
          'ROOM CODE',
          style: AppTheme.sectionLabelStyle(),
        ),
        const SizedBox(height: 10),

        if (_selectedRole == OnlineRole.host) ...[
          _buildRoomCodeTilesRow(editable: false),
          const SizedBox(height: 12),
          _buildHelperRow('Share this code, then tap Start Match.'),
        ] else ...[
          _buildEditableRoomCodeInput(),
          if (_joinCodeError != null) ...[
            const SizedBox(height: 8),
            Text(
              _joinCodeError!,
              style: AppTheme.bodyStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppTheme.aiCoralText,
              ),
            ),
          ],
          const SizedBox(height: 12),
          _buildHelperRow('Board size syncs automatically from Host.'),
        ],
      ],
    );
  }

  Widget _buildRoomCodeTilesRow({required bool editable}) {
    final code = _roomCodeCtrl.text.padRight(4, ' ');
    return Row(
      children: [
        for (int i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          _buildDigitTile(
            digit: code[i].trim(),
            isFocused: editable &&
                _joinFocusNode.hasFocus &&
                i == _roomCodeCtrl.text.length.clamp(0, 3),
            hasError: editable && _joinCodeError != null,
          ),
        ],
        const Spacer(),
        if (!editable) ...[
          DotBoxIconButton(
            icon: Icons.refresh_rounded,
            semanticLabel: 'Generate new room code',
            onPressed: () {
              setState(() {
                _lastGeneratedCode = _generateRoomCode();
                _roomCodeCtrl.text = _lastGeneratedCode;
              });
            },
          ),
          const SizedBox(width: 8),
          DotBoxIconButton(
            icon: Icons.copy_rounded,
            semanticLabel: 'Copy room code',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _roomCodeCtrl.text));
              showDotBoxSnackBar(context, 'Room code copied!');
            },
          ),
        ] else ...[
          DotBoxIconButton(
            icon: Icons.paste_rounded,
            semanticLabel: 'Paste room code',
            onPressed: () async {
              final data = await Clipboard.getData('text/plain');
              final digits =
                  (data?.text ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.isNotEmpty) {
                setState(() {
                  _roomCodeCtrl.text =
                      digits.length > 4 ? digits.substring(0, 4) : digits;
                  _joinCodeError = null;
                });
              }
            },
          ),
        ],
      ],
    );
  }

  Widget _buildEditableRoomCodeInput() {
    return GestureDetector(
      onTap: () => _joinFocusNode.requestFocus(),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          _buildRoomCodeTilesRow(editable: true),
          // Invisible TextField capturing numeric keypad input
          SizedBox(
            width: 210,
            height: 60,
            child: Opacity(
              opacity: 0.0,
              child: TextField(
                controller: _roomCodeCtrl,
                focusNode: _joinFocusNode,
                keyboardType: TextInputType.number,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (val) {
                  setState(() {
                    if (_joinCodeError != null && val.length == 4) {
                      _joinCodeError = null;
                    }
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDigitTile({
    required String digit,
    bool isFocused = false,
    bool hasError = false,
  }) {
    final borderColor = hasError
        ? AppTheme.aiCoral
        : (isFocused ? AppTheme.playerBlue : AppTheme.borderStrong);
    return Container(
      width: 44,
      height: 60,
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusRoomCodeTile),
        border: Border.all(
          color: borderColor,
          width: AppTheme.borderWidth,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        digit,
        style: AppTheme.displayStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
          tabularFigures: true,
        ),
      ),
    );
  }

  Widget _buildHelperRow(String text) {
    return Row(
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
            text,
            style: AppTheme.bodyStyle(
              fontSize: 13,
              color: AppTheme.textMuted,
            ),
          ),
        ),
      ],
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
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$title. $subtitle',
      child: GestureDetector(
        onTap: () {
          if (_selectedMode != mode) {
            SoundService().playSelectBlip();
          }
          setState(() {
            _selectedMode = mode;
            _joinCodeError = null;
          });
        },
        child: AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.selectedCardBg : AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            border: Border.all(
              color: isSelected ? AppTheme.playerBlue : AppTheme.border,
              width: AppTheme.borderWidth,
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color:
                          isSelected ? AppTheme.playerBlue : AppTheme.surface2,
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusModeTile),
                    ),
                    child: Icon(
                      icon,
                      size: 24,
                      color: isSelected
                          ? AppTheme.inkOnAccent
                          : AppTheme.textPrimary,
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
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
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
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? AppTheme.primaryYellow
                          : Colors.transparent,
                      border: isSelected
                          ? null
                          : Border.all(
                              color: AppTheme.borderStrong,
                              width: AppTheme.borderWidth,
                            ),
                    ),
                    child: isSelected
                        ? const Center(
                            child: Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: AppTheme.inkOnYellow,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
              if (isSelected && expandedChild != null)
                AnimatedSize(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: expandedChild,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSizeChip({
    required int size,
    required String title,
    required String sub,
  }) {
    final isSelected = _selectedGridSize == size;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '$title, $sub',
        child: GestureDetector(
          onTap: () {
            if (_selectedGridSize != size) {
              SoundService().playSelectBlip();
            }
            setState(() {
              _selectedGridSize = size;
            });
          },
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.selectedCardBg : AppTheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusSizeChip),
              border: Border.all(
                color: isSelected ? AppTheme.playerBlue : AppTheme.border,
                width: AppTheme.borderWidth,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTheme.displayStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
