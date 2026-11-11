import 'dart:async';
import 'dart:math' as math;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_theme.dart';
import '../models/game_models.dart';
import '../services/ai_engine.dart';
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import '../services/supabase_service.dart';
import '../widgets/post_match_dialog.dart';
import '../widgets/settings_sheet.dart';

enum OnlineMatchState {
  waitingForOpponent,
  connecting,
  ready,
  playing,
  roomNotFound,
  roomFull,
}

class GameScreen extends StatefulWidget {
  final GameMode gameMode;
  final AiDifficulty aiDifficulty;
  final OnlineRole onlineRole;
  final int gridSize; // 3, 4, 5
  final String? roomCode;

  const GameScreen({
    super.key,
    required this.gameMode,
    this.aiDifficulty = AiDifficulty.tactical,
    this.onlineRole = OnlineRole.host,
    this.gridSize = 3,
    this.roomCode,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final SettingsService _settings = SettingsService();
  final SoundService _sound = SoundService();
  final SupabaseService _supabase = SupabaseService();

  late ConfettiController _confettiController;

  // Dynamic synchronized game & player identity state
  late int _effectiveGridSize;
  late String _p1DisplayName;
  late String _p2DisplayName;
  late String _p1DisplayInitial;
  late String _p2DisplayInitial;
  OnlineMatchState _onlineMatchState = OnlineMatchState.playing;

  // Game state
  int _currentPlayer = 1; // 1 = P1, 2 = P2 / AI
  final Map<String, int> _claimedLines = {}; // lineKey -> player
  final Map<String, int> _capturedBoxes = {}; // 'r_c' -> player
  final List<MoveRecord> _moveHistory = [];
  String? _lastPlayedLineKey;

  // Touch & Preview state
  LineKey? _previewLine;

  // Hint state
  LineKey? _hintLine;
  Timer? _hintTimer;

  // Turn timer state
  int _timeRemaining = 0;
  Timer? _turnCountdownTimer;

  // Online connection & opponent presence state
  bool _isOpponentOnline = true;
  String _connectionStatus = 'connected';
  int _disconnectCountdown = 30;
  Timer? _disconnectTimer;

  // Game status
  bool _isGameOver = false;
  bool _isAiThinking = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));

    _effectiveGridSize = widget.gridSize;
    _p1DisplayName = _settings.p1Name;
    _p2DisplayName = widget.gameMode == GameMode.ai ? 'AI Engine' : _settings.p2Name;
    _p1DisplayInitial = _settings.resolvedInitial(1);
    _p2DisplayInitial = _settings.resolvedInitial(2);

    if (widget.gameMode == GameMode.online) {
      _onlineMatchState = widget.onlineRole == OnlineRole.host
          ? OnlineMatchState.waitingForOpponent
          : OnlineMatchState.connecting;
    }

    _initOnlineOrLocal();
    _resetTurnTimer();

    // Show "Who Moves First?" popup for vs AI and Pass & Play
    if (widget.gameMode == GameMode.ai || widget.gameMode == GameMode.passAndPlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showFirstMoveDialog();
        }
      });
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _turnCountdownTimer?.cancel();
    _hintTimer?.cancel();
    _disconnectTimer?.cancel();
    if (widget.gameMode == GameMode.online) {
      _supabase.leaveCurrentRoom();
    }
    super.dispose();
  }

  void _initOnlineOrLocal() {
    if (widget.gameMode == GameMode.online && widget.roomCode != null) {
      // Both Host and Joiner represent themselves on their own device using their Player 1 profile
      final myName = _settings.p1Name;
      final myInitial = _settings.p1Initial;
      final myRole = widget.onlineRole == OnlineRole.host ? 'host' : 'join';

      _supabase.onConnectionStatusChanged = (status) {
        if (!mounted) return;
        setState(() {
          _connectionStatus = status;
        });
      };

      _supabase.onRoomNotFound = () {
        if (!mounted) return;
        setState(() {
          _onlineMatchState = OnlineMatchState.roomNotFound;
        });
      };

      _supabase.onRoomFull = () {
        if (!mounted) return;
        setState(() {
          _onlineMatchState = OnlineMatchState.roomFull;
        });
      };

      _supabase.onMatchReady = (config) {
        if (!mounted) return;
        final initialCollision =
            config.hostInitial.toUpperCase() == config.joinerInitial.toUpperCase();
        setState(() {
          _effectiveGridSize = config.gridSize;
          _p1DisplayName = config.hostName;
          _p1DisplayInitial = initialCollision ? 'P1' : config.hostInitial;
          _p2DisplayName = config.joinerName;
          _p2DisplayInitial = initialCollision ? 'P2' : config.joinerInitial;
          _isOpponentOnline = true;
          _onlineMatchState = OnlineMatchState.ready;
          _currentPlayer = 1; // Host always starts
        });
        _sound.playBoxCapture();
        Future.delayed(const Duration(milliseconds: 1100), () {
          if (mounted) {
            setState(() {
              _onlineMatchState = OnlineMatchState.playing;
            });
          }
        });
      };

      _supabase.onRemoteMove = (lineKey, player) {
        if (!mounted || _isGameOver) return;
        final parsed = LineKey.parse(lineKey);
        _applyMove(parsed, player, isRemote: true);
      };

      _supabase.onOpponentPresenceChanged = (isOnline) {
        if (!mounted || _isGameOver) return;
        setState(() {
          _isOpponentOnline = isOnline;
        });

        if (!isOnline) {
          _startOpponentDisconnectCountdown();
        } else {
          _cancelOpponentDisconnectCountdown();
        }
      };

      _supabase.onRematchRequested = () {
        if (!mounted) return;
        _showOpponentRematchRequestDialog();
      };

      _supabase.onRematchAccepted = (gridSize) {
        if (!mounted) return;
        Navigator.of(context, rootNavigator: true).popUntil(
          (route) => route.isFirst || route is MaterialPageRoute,
        );
        setState(() {
          _effectiveGridSize = gridSize;
        });
        _resetMatch();
      };

      _supabase.onOpponentForfeit = () {
        if (!mounted || _isGameOver) return;
        _handleOpponentForfeit();
      };

      _supabase.joinRoom(
        roomCode: widget.roomCode!,
        playerName: myName,
        playerInitial: myInitial,
        role: myRole,
        gridSize: widget.gridSize,
      );
    }
  }

  void _handleOpponentForfeit() {
    if (_isGameOver) return;
    _turnCountdownTimer?.cancel();
    _disconnectTimer?.cancel();

    final myPlayerNum = widget.onlineRole == OnlineRole.host ? 1 : 2;
    for (int r = 0; r < _effectiveGridSize; r++) {
      for (int c = 0; c < _effectiveGridSize; c++) {
        final key = '${r}_$c';
        if (!_capturedBoxes.containsKey(key)) {
          _capturedBoxes[key] = myPlayerNum;
        }
      }
    }

    _handleMatchEnd(isAbandonment: true);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.onlineRole == OnlineRole.host
              ? '$_p2DisplayName has forfeited. You win!'
              : '$_p1DisplayName has forfeited. You win!',
        ),
        backgroundColor: AppTheme.textPrimary,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showOpponentRematchRequestDialog() {
    final opponentName = widget.onlineRole == OnlineRole.host ? _p2DisplayName : _p1DisplayName;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppTheme.border),
        ),
        title: Row(
          children: [
            const Icon(Icons.refresh_rounded, color: AppTheme.p1Primary),
            const SizedBox(width: 8),
            Text(
              'Rematch Proposed',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: AppTheme.textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          '$opponentName has proposed a rematch on a fresh $_effectiveGridSize×$_effectiveGridSize board!',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            color: AppTheme.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Decline',
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _supabase.broadcastRematchAccept(gridSize: _effectiveGridSize);
              _resetMatch();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.textPrimary,
              foregroundColor: AppTheme.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text(
              'Accept Rematch',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: AppTheme.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _startOpponentDisconnectCountdown() {
    _disconnectTimer?.cancel();
    setState(() {
      _disconnectCountdown = 30;
    });

    _disconnectTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _isGameOver) {
        timer.cancel();
        return;
      }
      setState(() {
        _disconnectCountdown--;
      });

      if (_disconnectCountdown <= 0) {
        timer.cancel();
        _handleOpponentAbandoned();
      }
    });
  }

  void _cancelOpponentDisconnectCountdown() {
    _disconnectTimer?.cancel();
    setState(() {
      _disconnectCountdown = 30;
    });
  }

  void _handleOpponentAbandoned() {
    if (_isGameOver) return;
    _turnCountdownTimer?.cancel();

    // Award all remaining boxes to current online player
    final myPlayerNum = widget.onlineRole == OnlineRole.host ? 1 : 2;
    for (int r = 0; r < _effectiveGridSize; r++) {
      for (int c = 0; c < _effectiveGridSize; c++) {
        final key = '${r}_$c';
        if (!_capturedBoxes.containsKey(key)) {
          _capturedBoxes[key] = myPlayerNum;
        }
      }
    }

    _handleMatchEnd(isAbandonment: true);
  }

  void _resetMatch() {
    setState(() {
      _currentPlayer = 1;
      _claimedLines.clear();
      _capturedBoxes.clear();
      _moveHistory.clear();
      _lastPlayedLineKey = null;
      _previewLine = null;
      _hintLine = null;
      _isGameOver = false;
      _isAiThinking = false;
      _isOpponentOnline = true;
      if (widget.gameMode == GameMode.online) {
        _onlineMatchState = OnlineMatchState.playing;
      }
    });
    _cancelOpponentDisconnectCountdown();
    _resetTurnTimer();

    if (widget.gameMode == GameMode.ai || widget.gameMode == GameMode.passAndPlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showFirstMoveDialog();
        }
      });
    }
  }

  void _showFirstMoveDialog() {
    final p2DisplayName =
        widget.gameMode == GameMode.ai ? 'AI Engine' : _settings.p2Name;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => Dialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppTheme.border, width: 1.2),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.all(22.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Who Moves First?',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Select who draws the opening line.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 20),

              // Player 1 Card (Sky Blue)
              _buildFirstMoveOption(
                name: widget.gameMode == GameMode.ai ? 'You (${_settings.p1Name})' : _settings.p1Name,
                initial: _settings.resolvedInitial(1),
                subtitle: 'Make the opening move',
                primaryColor: AppTheme.p1Primary,
                fillColor: AppTheme.p1Fill,
                accentColor: AppTheme.p1Accent,
                onTap: () {
                  Navigator.of(dialogCtx).pop();
                  setState(() {
                    _currentPlayer = 1;
                  });
                  _resetTurnTimer();
                },
              ),
              const SizedBox(height: 12),

              // Player 2 / AI Card (Bright Red)
              _buildFirstMoveOption(
                name: p2DisplayName,
                initial: _settings.resolvedInitial(2),
                subtitle: widget.gameMode == GameMode.ai ? 'Let AI open the match' : 'Play first move',
                primaryColor: AppTheme.p2Primary,
                fillColor: AppTheme.p2Fill,
                accentColor: AppTheme.p2Accent,
                onTap: () {
                  Navigator.of(dialogCtx).pop();
                  setState(() {
                    _currentPlayer = 2;
                  });
                  _resetTurnTimer();
                  if (widget.gameMode == GameMode.ai) {
                    _triggerAiMove();
                  }
                },
              ),
              const SizedBox(height: 14),

              // Random Toss Button
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(dialogCtx).pop();
                    final randomPlayer = math.Random().nextBool() ? 1 : 2;
                    setState(() {
                      _currentPlayer = randomPlayer;
                    });
                    _resetTurnTimer();
                    if (randomPlayer == 2 && widget.gameMode == GameMode.ai) {
                      _triggerAiMove();
                    }
                  },
                  icon: Icon(Icons.casino_rounded, size: 18, color: AppTheme.textPrimary),
                  label: Text(
                    'Random Coin Toss',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppTheme.border, width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFirstMoveOption({
    required String name,
    required String initial,
    required String subtitle,
    required Color primaryColor,
    required Color fillColor,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border, width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accentColor, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: primaryColor,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  void _resetTurnTimer() {
    _turnCountdownTimer?.cancel();
    final limit = _settings.turnTimerSeconds;
    if (limit <= 0 || _isGameOver) return;

    setState(() {
      _timeRemaining = limit;
    });

    _turnCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _isGameOver) {
        timer.cancel();
        return;
      }
      setState(() {
        _timeRemaining--;
      });

      if (_timeRemaining <= 5 && _timeRemaining > 0) {
        _sound.playTimerTick();
      }

      if (_timeRemaining <= 0) {
        timer.cancel();
        _handleTurnTimeout();
      }
    });
  }

  void _handleTurnTimeout() {
    if (_isGameOver) return;
    final move = AiEngine.chooseMove(
      gridSize: _effectiveGridSize,
      claimedLines: _claimedLines.keys.toSet(),
      difficulty: AiDifficulty.tactical,
    );
    if (move != null) {
      _applyMove(move, _currentPlayer);
    }
  }

  bool get _isBoardLocked {
    if (_isGameOver) return true;
    if (widget.gameMode == GameMode.ai && _currentPlayer == 2) return true;
    if (widget.gameMode == GameMode.online) {
      if (_onlineMatchState != OnlineMatchState.playing) return true;
      final myPlayerNum = widget.onlineRole == OnlineRole.host ? 1 : 2;
      if (_currentPlayer != myPlayerNum) return true;
      if (!_isOpponentOnline) return true;
    }
    return false;
  }

  void _onLineSelected(LineKey line) {
    if (_isBoardLocked) return;
    if (_claimedLines.containsKey(line.key)) return;

    // Capture the moving player BEFORE _applyMove mutates _currentPlayer
    final movingPlayer = _currentPlayer;
    _applyMove(line, movingPlayer);

    if (widget.gameMode == GameMode.online) {
      _supabase.broadcastMove(
        lineKey: line.key,
        player: movingPlayer,
      );
    }
  }

  void _applyMove(LineKey line, int player, {bool isRemote = false}) {
    if (_claimedLines.containsKey(line.key) || _isGameOver) return;

    _sound.playLineTap();

    setState(() {
      _claimedLines[line.key] = player;
      _lastPlayedLineKey = line.key;
      _previewLine = null;
      _hintLine = null;
    });

    // Check newly completed boxes
    final adjacentBoxes = AiEngine.getAdjacentBoxes(line, _effectiveGridSize);
    final newlyCompleted = <BoxCoord>[];

    for (final box in adjacentBoxes) {
      if (AiEngine.countBoxWalls(box, _claimedLines.keys.toSet()) == 4) {
        final boxKey = '${box.row}_${box.col}';
        if (!_capturedBoxes.containsKey(boxKey)) {
          _capturedBoxes[boxKey] = player;
          newlyCompleted.add(box);
        }
      }
    }

    _moveHistory.add(
      MoveRecord(
        line: line,
        player: player,
        capturedBoxes: newlyCompleted,
      ),
    );

    final totalBoxes = _effectiveGridSize * _effectiveGridSize;
    if (_capturedBoxes.length >= totalBoxes) {
      _handleMatchEnd();
      return;
    }

    if (newlyCompleted.isNotEmpty) {
      _sound.playBoxCapture(comboCount: newlyCompleted.length);
      // BONUS TURN granted: currentPlayer remains the same!
      _resetTurnTimer();

      if (widget.gameMode == GameMode.ai && _currentPlayer == 2) {
        _triggerAiMove();
      }
    } else {
      // Switch player
      setState(() {
        _currentPlayer = _currentPlayer == 1 ? 2 : 1;
      });
      _resetTurnTimer();

      if (widget.gameMode == GameMode.ai && _currentPlayer == 2) {
        _triggerAiMove();
      }
    }
  }

  void _triggerAiMove() {
    if (_isGameOver) return;
    setState(() {
      _isAiThinking = true;
    });

    final delay = widget.aiDifficulty == AiDifficulty.casual ? 500 : 700;
    Future.delayed(Duration(milliseconds: delay), () {
      if (!mounted || _isGameOver || _currentPlayer != 2) return;
      final aiMove = AiEngine.chooseMove(
        gridSize: _effectiveGridSize,
        claimedLines: _claimedLines.keys.toSet(),
        difficulty: widget.aiDifficulty,
      );
      setState(() {
        _isAiThinking = false;
      });
      if (aiMove != null) {
        _applyMove(aiMove, 2);
      }
    });
  }

  void _handleMatchEnd({bool isAbandonment = false}) {
    _turnCountdownTimer?.cancel();
    _disconnectTimer?.cancel();

    setState(() {
      _isGameOver = true;
      _isAiThinking = false;
    });

    final p1Score = _capturedBoxes.values.where((p) => p == 1).length;
    final p2Score = _capturedBoxes.values.where((p) => p == 2).length;
    final isTie = p1Score == p2Score;
    final p1Won = p1Score > p2Score;

    _confettiController.play();
    _sound.playMatchEnd(isTie: isTie, player1Won: p1Won);

    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => PostMatchDialog(
          p1Name: _p1DisplayName,
          p2Name: _p2DisplayName,
          p1Score: p1Score,
          p2Score: p2Score,
          totalMoves: _claimedLines.length,
          onPlayAgain: () {
            if (widget.gameMode == GameMode.online) {
              Navigator.of(context).pop();
              _supabase.broadcastRematchRequest();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Rematch proposed! Waiting for opponent to accept...'),
                  duration: Duration(seconds: 4),
                ),
              );
            } else {
              _resetMatch();
            }
          },
          onBackToHome: () {
            if (widget.gameMode == GameMode.online) {
              _supabase.broadcastForfeit();
              _supabase.leaveCurrentRoom();
            }
            Navigator.of(context).pop(); // dismiss dialog
            Navigator.of(context).pop(); // exit to home
          },
        ),
      );
    });
  }

  void _undoMove() {
    if (_moveHistory.isEmpty || _isGameOver) return;
    if (widget.gameMode == GameMode.online) return;

    if (widget.gameMode == GameMode.ai) {
      while (_moveHistory.isNotEmpty) {
        final last = _moveHistory.removeLast();
        _claimedLines.remove(last.line.key);
        for (final b in last.capturedBoxes) {
          _capturedBoxes.remove('${b.row}_${b.col}');
        }
        if (last.player == 1 && last.capturedBoxes.isEmpty) {
          break;
        }
      }
      setState(() {
        _currentPlayer = 1;
        _lastPlayedLineKey = _moveHistory.isNotEmpty ? _moveHistory.last.line.key : null;
        _previewLine = null;
        _hintLine = null;
      });
      _resetTurnTimer();
    } else {
      final last = _moveHistory.removeLast();
      _claimedLines.remove(last.line.key);
      for (final b in last.capturedBoxes) {
        _capturedBoxes.remove('${b.row}_${b.col}');
      }
      setState(() {
        _currentPlayer = last.player;
        _lastPlayedLineKey = _moveHistory.isNotEmpty ? _moveHistory.last.line.key : null;
        _previewLine = null;
        _hintLine = null;
      });
      _resetTurnTimer();
    }
  }

  void _giveHint() {
    if (_isBoardLocked || _claimedLines.length == 2 * _effectiveGridSize * (_effectiveGridSize + 1)) {
      return;
    }
    final hint = AiEngine.chooseMove(
      gridSize: _effectiveGridSize,
      claimedLines: _claimedLines.keys.toSet(),
      difficulty: AiDifficulty.tactical,
    );
    if (hint != null) {
      setState(() {
        _hintLine = hint;
      });
      _hintTimer?.cancel();
      _hintTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) {
          setState(() {
            _hintLine = null;
          });
        }
      });
    }
  }

  Future<bool> _showLeaveDialog() async {
    final isOnlineActive = widget.gameMode == GameMode.online &&
        _onlineMatchState == OnlineMatchState.playing &&
        !_isGameOver;

    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppTheme.border),
        ),
        title: Text(
          isOnlineActive ? 'Leave & Forfeit Match?' : 'Leave Match?',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: AppTheme.textPrimary,
          ),
        ),
        content: Text(
          isOnlineActive
              ? 'Leaving now will forfeit the game to your opponent.'
              : 'Your match progress will be lost. Are you sure you want to exit?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            color: AppTheme.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Stay',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (isOnlineActive) {
                _supabase.broadcastForfeit();
                _supabase.leaveCurrentRoom();
              }
              Navigator.of(context).pop(true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.p2Primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              isOnlineActive ? 'Forfeit' : 'Leave Match',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return shouldLeave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final p1Score = _capturedBoxes.values.where((p) => p == 1).length;
    final p2Score = _capturedBoxes.values.where((p) => p == 2).length;
    final totalBoxes = _effectiveGridSize * _effectiveGridSize;
    final boxesLeft = totalBoxes - _capturedBoxes.length;

    final isOnlineLobby = widget.gameMode == GameMode.online &&
        _onlineMatchState != OnlineMatchState.playing;

    return PopScope(
      canPop: _claimedLines.isEmpty || _isGameOver || isOnlineLobby,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final shouldLeave = await _showLeaveDialog();
        if (shouldLeave && mounted) {
          if (widget.gameMode == GameMode.online) {
            _supabase.leaveCurrentRoom();
          }
          navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  // Top Match Bar
                  _buildTopMatchBar(),

                  if (isOnlineLobby)
                    Expanded(child: _buildOnlineLobbyView())
                  else ...[
                    // Scoreboard
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: _buildScoreboard(
                        p1Score: p1Score,
                        p2Score: p2Score,
                        totalBoxes: totalBoxes,
                        p2DisplayName: _p2DisplayName,
                      ),
                    ),

                    // Boxes Left & Active Player Move Banner (Image 1 reference)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: _buildBoxesLeftCard(
                        boxesLeft: boxesLeft,
                        totalBoxes: totalBoxes,
                        p1Score: p1Score,
                        p2Score: p2Score,
                        p2DisplayName: _p2DisplayName,
                      ),
                    ),

                    // Offline / Connection Issue Alert Banner
                    if (widget.gameMode == GameMode.online)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                        child: _buildOnlineStatusBanner(),
                      ),

                    // Center Game Board Area
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _currentPlayer == 1
                                      ? AppTheme.p1Accent.withValues(alpha: 0.55)
                                      : AppTheme.p2Accent.withValues(alpha: 0.55),
                                  width: 2.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (_currentPlayer == 1
                                            ? AppTheme.p1Primary
                                            : AppTheme.p2Primary)
                                        .withValues(alpha: 0.08),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanDown: (details) {
                                      _handleTouch(
                                          details.localPosition, constraints.biggest);
                                    },
                                    onPanUpdate: (details) {
                                      _handleTouch(
                                          details.localPosition, constraints.biggest);
                                    },
                                    onPanEnd: (_) {
                                      if (_previewLine != null) {
                                        _onLineSelected(_previewLine!);
                                      }
                                    },
                                    onPanCancel: () {
                                      setState(() {
                                        _previewLine = null;
                                      });
                                    },
                                    onTapUp: (details) {
                                      _handleTouch(
                                          details.localPosition, constraints.biggest);
                                      if (_previewLine != null) {
                                        _onLineSelected(_previewLine!);
                                      }
                                    },
                                    child: CustomPaint(
                                      size: constraints.biggest,
                                      painter: _BoardPainter(
                                        gridSize: _effectiveGridSize,
                                        claimedLines: _claimedLines,
                                        capturedBoxes: _capturedBoxes,
                                        previewLine: _previewLine,
                                        hintLine: _hintLine,
                                        lastPlayedLineKey: _lastPlayedLineKey,
                                        activePlayer: _currentPlayer,
                                        p1Initial: _p1DisplayInitial,
                                        p2Initial: _p2DisplayInitial,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Confetti Overlay
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  AppTheme.p1Primary,
                  AppTheme.p2Primary,
                  AppTheme.goldAccent,
                ],
                numberOfParticles: 40,
                gravity: 0.18,
                emissionFrequency: 0.05,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopMatchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          // Back button
          IconButton(
            onPressed: () async {
              if (_claimedLines.isEmpty || _isGameOver) {
                Navigator.of(context).pop();
                return;
              }
              final navigator = Navigator.of(context);
              final leave = await _showLeaveDialog();
              if (leave && mounted) {
                navigator.pop();
              }
            },
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            tooltip: 'Leave Match',
          ),
          const Spacer(),

          // Undo button (vs AI & Local 2P)
          if (widget.gameMode != GameMode.online)
            IconButton(
              onPressed: _moveHistory.isNotEmpty && !_isBoardLocked ? _undoMove : null,
              icon: const Icon(Icons.undo_rounded, size: 22),
              tooltip: 'Undo Move',
            ),

          // Hint button
          IconButton(
            onPressed: !_isBoardLocked ? _giveHint : null,
            icon: const Icon(Icons.lightbulb_outline_rounded, size: 22),
            tooltip: 'Show Safe Edge Hint',
          ),

          // Theme toggle
          IconButton(
            onPressed: () {
              SettingsService().toggleDarkMode();
              setState(() {});
            },
            icon: Icon(
              SettingsService().isDarkMode
                  ? Icons.dark_mode_rounded
                  : Icons.light_mode_rounded,
              size: 22,
            ),
            tooltip: 'Toggle Dark Mode',
          ),

          // Mute toggle
          IconButton(
            onPressed: () async {
              await _sound.toggleMute();
              setState(() {});
            },
            icon: Icon(
              _sound.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              size: 22,
            ),
            tooltip: 'Toggle Sound',
          ),

          // Settings gear
          IconButton(
            onPressed: () => SettingsSheet.show(context),
            icon: const Icon(Icons.settings_outlined, size: 22),
            tooltip: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildScoreboard({
    required int p1Score,
    required int p2Score,
    required int totalBoxes,
    required String p2DisplayName,
  }) {
    final isP1Active = _currentPlayer == 1;

    return Row(
      children: [
        // Player 1 Card
        Expanded(
          child: _buildPlayerCard(
            name: _p1DisplayName,
            initial: _p1DisplayInitial,
            score: p1Score,
            color: AppTheme.p1Primary,
            fillColor: AppTheme.p1Fill,
            accentColor: AppTheme.p1Accent,
            isActive: isP1Active,
          ),
        ),
        const SizedBox(width: 12),
        // Player 2 / AI Card
        Expanded(
          child: _buildPlayerCard(
            name: _p2DisplayName,
            initial: _p2DisplayInitial,
            score: p2Score,
            color: AppTheme.p2Primary,
            fillColor: AppTheme.p2Fill,
            accentColor: AppTheme.p2Accent,
            isActive: !isP1Active,
          ),
        ),
      ],
    );
  }

  Widget _buildBoxesLeftCard({
    required int boxesLeft,
    required int totalBoxes,
    required int p1Score,
    required int p2Score,
    required String p2DisplayName,
  }) {
    final isP1Active = _currentPlayer == 1;

    String moveText;
    if (_isGameOver) {
      moveText = 'Match Finished';
    } else if (widget.gameMode == GameMode.online) {
      final isMyTurn = (widget.onlineRole == OnlineRole.host && _currentPlayer == 1) ||
          (widget.onlineRole == OnlineRole.join && _currentPlayer == 2);
      final activePlayerName = _currentPlayer == 1 ? _p1DisplayName : _p2DisplayName;
      moveText = isMyTurn ? 'Your Move' : "$activePlayerName's Move";
    } else if (widget.gameMode == GameMode.ai && (_currentPlayer == 2 || _isAiThinking)) {
      moveText = 'AI Thinking...';
    } else {
      moveText = isP1Active ? "$_p1DisplayName's Move" : "$_p2DisplayName's Move";
    }

    final activeColor = isP1Active ? AppTheme.p1Primary : AppTheme.p2Primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppTheme.textPrimary.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$boxesLeft ${boxesLeft == 1 ? "box" : "boxes"} left',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: activeColor,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    moveText,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: activeColor,
                    ),
                  ),
                  if (_settings.turnTimerSeconds > 0 && !_isGameOver) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _timeRemaining <= 5
                            ? AppTheme.p2Fill
                            : AppTheme.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _timeRemaining <= 5
                              ? AppTheme.p2Primary.withValues(alpha: 0.5)
                              : AppTheme.border,
                        ),
                      ),
                      child: Text(
                        '${_timeRemaining}s',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _timeRemaining <= 5
                              ? AppTheme.p2Primary
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Clean progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 6,
              color: AppTheme.border,
              child: Row(
                children: [
                  Expanded(
                    flex: p1Score,
                    child: Container(color: AppTheme.p1Primary),
                  ),
                  Expanded(
                    flex: math.max(0, totalBoxes - p1Score - p2Score),
                    child: Container(color: AppTheme.background),
                  ),
                  Expanded(
                    flex: p2Score,
                    child: Container(color: AppTheme.p2Primary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnlineStatusBanner() {
    if (!_isOpponentOnline) {
      return Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFCA5A5), width: 1),
        ),
        child: Row(
          children: [
            const Icon(Icons.wifi_off_rounded, color: AppTheme.p2Primary, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Opponent went offline! Victory in ${_disconnectCountdown}s...',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.p2Primary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_connectionStatus == 'error' || _connectionStatus == 'disconnected') {
      return Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFCD34D), width: 1),
        ),
        child: Row(
          children: [
            const Icon(Icons.sync_problem_rounded, color: AppTheme.amberWarning, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Network issue detected. Reconnecting...',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF92400E),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildPlayerCard({
    required String name,
    required String initial,
    required int score,
    required Color color,
    required Color fillColor,
    required Color accentColor,
    required bool isActive,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? color : AppTheme.border,
          width: isActive ? 2.0 : 1.0,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accentColor, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  '$score pts',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _handleTouch(Offset touch, Size boardSize) {
    if (_isBoardLocked) return;

    final padding = boardSize.width * 0.08;
    final gridWidth = boardSize.width - (padding * 2);
    final step = gridWidth / _effectiveGridSize;

    LineKey? closest;
    double minDistance = 28.0; // 28px hit radius

    // 1. Check Horizontal lines: (gridSize + 1) rows, gridSize cols
    for (int r = 0; r <= _effectiveGridSize; r++) {
      final y = padding + r * step;
      for (int c = 0; c < _effectiveGridSize; c++) {
        final key = 'h_${r}_$c';
        if (_claimedLines.containsKey(key)) continue;

        final x1 = padding + c * step;
        final x2 = x1 + step;

        final double dist;
        if (touch.dx >= x1 && touch.dx <= x2) {
          dist = (touch.dy - y).abs();
        } else if (touch.dx < x1) {
          dist = math.sqrt(math.pow(touch.dx - x1, 2) + math.pow(touch.dy - y, 2));
        } else {
          dist = math.sqrt(math.pow(touch.dx - x2, 2) + math.pow(touch.dy - y, 2));
        }

        if (dist < minDistance) {
          minDistance = dist;
          closest = LineKey(isHorizontal: true, row: r, col: c);
        }
      }
    }

    // 2. Check Vertical lines: gridSize rows, (gridSize + 1) cols
    for (int r = 0; r < _effectiveGridSize; r++) {
      final y1 = padding + r * step;
      final y2 = y1 + step;
      for (int c = 0; c <= _effectiveGridSize; c++) {
        final key = 'v_${r}_$c';
        if (_claimedLines.containsKey(key)) continue;

        final x = padding + c * step;

        final double dist;
        if (touch.dy >= y1 && touch.dy <= y2) {
          dist = (touch.dx - x).abs();
        } else if (touch.dy < y1) {
          dist = math.sqrt(math.pow(touch.dx - x, 2) + math.pow(touch.dy - y1, 2));
        } else {
          dist = math.sqrt(math.pow(touch.dx - x, 2) + math.pow(touch.dy - y2, 2));
        }

        if (dist < minDistance) {
          minDistance = dist;
          closest = LineKey(isHorizontal: false, row: r, col: c);
        }
      }
    }

    if (closest != _previewLine) {
      setState(() {
        _previewLine = closest;
      });
    }
  }

  Widget _buildOnlineLobbyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_onlineMatchState == OnlineMatchState.waitingForOpponent) ...[
                // Host Waiting Lobby
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppTheme.p1Fill,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.p1Accent),
                  ),
                  child: const Icon(
                    Icons.wifi_tethering_rounded,
                    color: AppTheme.p1Primary,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Waiting for Opponent',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Share this 4-digit code with your friend to connect:',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),

                // Room Code Box
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.border, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.roomCode ?? '----',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 6.0,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      IconButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: widget.roomCode ?? ''));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Room code copied to clipboard!'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        tooltip: 'Copy Code',
                        icon: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: const Icon(Icons.copy_rounded, size: 18),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Match details chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Text(
                    '$_effectiveGridSize×$_effectiveGridSize Boxes (${_effectiveGridSize + 1}×${_effectiveGridSize + 1} Dots) • Host: $_p1DisplayName',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Pulsing indicator
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(AppTheme.p1Primary),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Listening for Player 2 to join...',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.p1Primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Leave Room Button
                TextButton(
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Cancel & Leave Room',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.p2Primary,
                    ),
                  ),
                ),
              ] else if (_onlineMatchState == OnlineMatchState.connecting) ...[
                // Joiner Connecting
                const SizedBox(
                  width: 48,
                  height: 48,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation(AppTheme.p2Primary),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Connecting to Room ${widget.roomCode}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Verifying Host and establishing Realtime synchronization...',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ] else if (_onlineMatchState == OnlineMatchState.ready) ...[
                // Match Ready Handshake Complete
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF16A34A),
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Opponent Connected!',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$_p1DisplayName (Sky Blue) vs $_p2DisplayName (Bright Red)',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.p1Primary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Board: $_effectiveGridSize×$_effectiveGridSize Boxes. Starting match now...',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ] else if (_onlineMatchState == OnlineMatchState.roomNotFound) ...[
                // Room Not Found
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: const Icon(
                    Icons.search_off_rounded,
                    color: AppTheme.p2Primary,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Room Not Found',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'No active Host found for room code "${widget.roomCode}". Please ensure the Host has created the room first.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.textPrimary,
                    foregroundColor: AppTheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: Text(
                    'Back to Home',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.onPrimary,
                    ),
                  ),
                ),
              ] else if (_onlineMatchState == OnlineMatchState.roomFull) ...[
                // Room Full
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: const Icon(
                    Icons.group_off_rounded,
                    color: Color(0xFFD97706),
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Room is Full',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Room "${widget.roomCode}" already has 2 players engaged in a match.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.textPrimary,
                    foregroundColor: AppTheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: Text(
                    'Back to Home',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.onPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


class _BoardPainter extends CustomPainter {
  final int gridSize;
  final Map<String, int> claimedLines;
  final Map<String, int> capturedBoxes;
  final LineKey? previewLine;
  final LineKey? hintLine;
  final String? lastPlayedLineKey;
  final int activePlayer;
  final String p1Initial;
  final String p2Initial;

  _BoardPainter({
    required this.gridSize,
    required this.claimedLines,
    required this.capturedBoxes,
    required this.previewLine,
    required this.hintLine,
    required this.lastPlayedLineKey,
    required this.activePlayer,
    required this.p1Initial,
    required this.p2Initial,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final padding = size.width * 0.08;
    final gridWidth = size.width - (padding * 2);
    final step = gridWidth / gridSize;

    Offset getDotPos(int r, int c) {
      return Offset(padding + c * step, padding + r * step);
    }

    // 1. Draw Captured Boxes Fill & Resolved Initials
    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        final boxKey = '${r}_$c';
        if (capturedBoxes.containsKey(boxKey)) {
          final player = capturedBoxes[boxKey]!;
          final isP1 = player == 1;
          final fillPaint = Paint()
            ..color = isP1 ? AppTheme.p1Fill : AppTheme.p2Fill
            ..style = PaintingStyle.fill;

          final topLeft = getDotPos(r, c);
          final boxRect = Rect.fromLTWH(topLeft.dx, topLeft.dy, step, step);
          canvas.drawRRect(
            RRect.fromRectAndRadius(boxRect, const Radius.circular(8)),
            fillPaint,
          );

          // Draw Initial
          final initial = isP1 ? p1Initial : p2Initial;
          final textPainter = TextPainter(
            text: TextSpan(
              text: initial,
              style: GoogleFonts.plusJakartaSans(
                fontSize: (step * 0.42).clamp(14.0, 32.0),
                fontWeight: FontWeight.w800,
                color: isP1 ? AppTheme.p1Primary : AppTheme.p2Primary,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();

          textPainter.paint(
            canvas,
            Offset(
              boxRect.center.dx - textPainter.width / 2,
              boxRect.center.dy - textPainter.height / 2,
            ),
          );
        }
      }
    }

    // 2. Draw Unclaimed Edges as Dotted Lines (#CBD5E1, dotRadius: 1.8, spacing: 7.0)
    final dotPaint = Paint()
      ..color = AppTheme.unclaimedLine
      ..style = PaintingStyle.fill;

    // Unclaimed Horizontal
    for (int r = 0; r <= gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        final key = 'h_${r}_$c';
        if (!claimedLines.containsKey(key)) {
          _drawDottedEdge(
            canvas,
            getDotPos(r, c),
            getDotPos(r, c + 1),
            dotPaint,
            dotRadius: 1.8,
            spacing: 7.0,
          );
        }
      }
    }

    // Unclaimed Vertical
    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c <= gridSize; c++) {
        final key = 'v_${r}_$c';
        if (!claimedLines.containsKey(key)) {
          _drawDottedEdge(
            canvas,
            getDotPos(r, c),
            getDotPos(r + 1, c),
            dotPaint,
            dotRadius: 1.8,
            spacing: 7.0,
          );
        }
      }
    }

    // 3. Draw Hint Edge if active (glowing gold pulse)
    if (hintLine != null && !claimedLines.containsKey(hintLine!.key)) {
      final hintPaint = Paint()
        ..color = AppTheme.goldAccent.withValues(alpha: 0.85)
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;

      final p1 = hintLine!.isHorizontal
          ? getDotPos(hintLine!.row, hintLine!.col)
          : getDotPos(hintLine!.row, hintLine!.col);
      final p2 = hintLine!.isHorizontal
          ? getDotPos(hintLine!.row, hintLine!.col + 1)
          : getDotPos(hintLine!.row + 1, hintLine!.col);

      canvas.drawLine(p1, p2, hintPaint);
    }

    // 4. Draw Touch Preview Line (translucent in active player's color)
    if (previewLine != null && !claimedLines.containsKey(previewLine!.key)) {
      final previewColor =
          (activePlayer == 1 ? AppTheme.p1Primary : AppTheme.p2Primary).withValues(alpha: 0.5);
      final previewPaint = Paint()
        ..color = previewColor
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;

      final p1 = previewLine!.isHorizontal
          ? getDotPos(previewLine!.row, previewLine!.col)
          : getDotPos(previewLine!.row, previewLine!.col);
      final p2 = previewLine!.isHorizontal
          ? getDotPos(previewLine!.row, previewLine!.col + 1)
          : getDotPos(previewLine!.row + 1, previewLine!.col);

      canvas.drawLine(p1, p2, previewPaint);
    }

    // 5. Draw Claimed Edges (solid rounded lines strokeWidth: 5.5, StrokeCap.round)
    claimedLines.forEach((key, player) {
      final parsed = LineKey.parse(key);
      final isLastPlayed = key == lastPlayedLineKey;
      final playerColor = player == 1 ? AppTheme.p1Primary : AppTheme.p2Primary;

      final p1 = parsed.isHorizontal
          ? getDotPos(parsed.row, parsed.col)
          : getDotPos(parsed.row, parsed.col);
      final p2 = parsed.isHorizontal
          ? getDotPos(parsed.row, parsed.col + 1)
          : getDotPos(parsed.row + 1, parsed.col);

      // Outer highlight on the most recently played edge
      if (isLastPlayed) {
        final highlightPaint = Paint()
          ..color = (player == 1 ? AppTheme.p1Accent : AppTheme.p2Accent).withValues(alpha: 0.4)
          ..strokeWidth = 10.0
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p1, p2, highlightPaint);
      }

      final linePaint = Paint()
        ..color = playerColor
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, linePaint);
    });

    // 6. Draw Grid Dots ((N+1) x (N+1) solid dots)
    final dotColor = AppTheme.gridDot;
    final dotRadius = (size.width * 0.018).clamp(3.5, 6.0);
    final dotPointPaint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;

    for (int r = 0; r <= gridSize; r++) {
      for (int c = 0; c <= gridSize; c++) {
        canvas.drawCircle(getDotPos(r, c), dotRadius, dotPointPaint);
      }
    }
  }

  void _drawDottedEdge(
    Canvas canvas,
    Offset p1,
    Offset p2,
    Paint paint, {
    required double dotRadius,
    required double spacing,
  }) {
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final distance = math.sqrt(dx * dx + dy * dy);

    double current = spacing;
    while (current < distance - spacing / 2) {
      final t = current / distance;
      final pos = Offset(p1.dx + dx * t, p1.dy + dy * t);
      canvas.drawCircle(pos, dotRadius, paint);
      current += spacing;
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) {
    return true;
  }
}
