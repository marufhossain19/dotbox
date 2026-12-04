import 'dart:async';
import 'dart:math' as math;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import '../constants/app_theme.dart';
import '../models/game_models.dart';
import '../services/ai_engine.dart';
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import '../services/stats_service.dart';
import '../services/supabase_service.dart';
import '../widgets/ds_components.dart';
import '../widgets/post_match_dialog.dart';
import '../widgets/settings_sheet.dart';

enum OnlineMatchState {
  searchingQuickMatch,
  quickMatchTimedOut,
  waitingForOpponent,
  connecting,
  ready,
  playing,
  roomNotFound,
  roomFull,
  hostTimedOut,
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

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  final SettingsService _settings = SettingsService();
  final SoundService _sound = SoundService();
  final SupabaseService _supabase = SupabaseService();

  late ConfettiController _confettiController;
  late AnimationController _lineAnimController;
  late AnimationController _boxAnimController;

  // Dynamic synchronized game & player identity state
  late int _effectiveGridSize;
  late String _p1DisplayName;
  late String _p2DisplayName;
  late String _p1DisplayInitial;
  late String _p2DisplayInitial;
  late PlayerColorOption _p1Color;
  late PlayerColorOption _p2Color;
  OnlineMatchState _onlineMatchState = OnlineMatchState.playing;

  // Game state
  int _currentPlayer = 1; // 1 = P1, 2 = P2 / AI
  final Map<String, int> _claimedLines = {}; // lineKey -> player
  final Map<String, int> _capturedBoxes = {}; // 'r_c' -> player
  final List<MoveRecord> _moveHistory = [];
  String? _lastPlayedLineKey;
  final Set<String> _recentlyCapturedBoxKeys = {};
  bool _justClaimedBox = false;

  // Touch & Preview state
  LineKey? _previewLine;

  // Hint state
  LineKey? _hintLine;
  Timer? _hintTimer;

  // Turn timer state
  int _timeRemaining = 0;
  Timer? _turnCountdownTimer;

  // Online connection & opponent presence state
  late OnlineRole _effectiveOnlineRole;
  String? _effectiveRoomCode;
  bool _isOpponentOnline = true;
  String _connectionStatus = 'connected';
  int _disconnectCountdown = 30;
  Timer? _disconnectTimer;
  int _hostWaitRemaining = 180;
  Timer? _hostWaitTimer;
  int _quickMatchRemaining = 60;
  Timer? _quickMatchTimer;
  bool _quickMatchExpandedToAny = false;

  // Game status
  bool _isGameOver = false;
  bool _isAiThinking = false;
  bool _statsRecorded = false;

  @override
  void initState() {
    super.initState();
    _confettiController =
        ConfettiController(duration: const Duration(seconds: 3));
    _lineAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      value: 1.0,
    );
    _boxAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );

    _effectiveGridSize = widget.gridSize;
    _effectiveOnlineRole = widget.onlineRole;
    _effectiveRoomCode = widget.roomCode;
    _p1DisplayName = _settings.p1Name;
    _p2DisplayName =
        widget.gameMode == GameMode.ai ? 'AI Engine' : _settings.p2Name;
    _p1DisplayInitial = _settings.resolvedInitial(1);
    _p2DisplayInitial = _settings.resolvedInitial(2);

    if (widget.gameMode == GameMode.ai) {
      final resolved = AppTheme.resolveMatchColors(_settings.p1ColorId, 'coral');
      _p1Color = resolved.p1;
      _p2Color = resolved.p2;
    } else if (widget.gameMode == GameMode.passAndPlay) {
      final resolved = AppTheme.resolveMatchColors(
          _settings.p1ColorId, _settings.p2ColorId);
      _p1Color = resolved.p1;
      _p2Color = resolved.p2;
    } else {
      _p1Color = AppTheme.colorById('blue');
      _p2Color = AppTheme.colorById('coral');
    }

    if (widget.gameMode == GameMode.online) {
      if (_effectiveOnlineRole == OnlineRole.quickMatch) {
        _onlineMatchState = OnlineMatchState.searchingQuickMatch;
        _startQuickMatchSearch();
      } else {
        _onlineMatchState = _effectiveOnlineRole == OnlineRole.host
            ? OnlineMatchState.waitingForOpponent
            : OnlineMatchState.connecting;
        if (_effectiveOnlineRole == OnlineRole.host) {
          _startHostWaitCountdown();
        }
      }
    }

    _initOnlineOrLocal();
    _resetTurnTimer();

    // Show "Who moves first?" popup for vs AI and Pass & Play
    if (widget.gameMode == GameMode.ai ||
        widget.gameMode == GameMode.passAndPlay) {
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
    _lineAnimController.dispose();
    _boxAnimController.dispose();
    _turnCountdownTimer?.cancel();
    _hintTimer?.cancel();
    _disconnectTimer?.cancel();
    _hostWaitTimer?.cancel();
    _quickMatchTimer?.cancel();
    if (widget.gameMode == GameMode.online) {
      _supabase.cancelQuickMatch();
      _supabase.leaveCurrentRoom();
    }
    super.dispose();
  }

  void _startQuickMatchSearch() {
    _quickMatchTimer?.cancel();
    setState(() {
      _quickMatchRemaining = 60;
      _quickMatchExpandedToAny = false;
      _onlineMatchState = OnlineMatchState.searchingQuickMatch;
    });

    _quickMatchTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted ||
          _onlineMatchState != OnlineMatchState.searchingQuickMatch) {
        timer.cancel();
        return;
      }
      setState(() {
        _quickMatchRemaining = (_quickMatchRemaining - 1).clamp(0, 60);
      });
    });

    _supabase.findQuickMatch(
      playerName: _settings.p1Name,
      playerInitial: _settings.p1Initial,
      gridSize: widget.gridSize,
      onExpandedToAnySize: () {
        if (!mounted) return;
        setState(() {
          _quickMatchExpandedToAny = true;
        });
      },
      onMatched: (roomCode, assignedRole) {
        if (!mounted) return;
        _quickMatchTimer?.cancel();
        setState(() {
          _effectiveOnlineRole = assignedRole;
          _effectiveRoomCode = roomCode;
          _onlineMatchState = assignedRole == OnlineRole.host
              ? OnlineMatchState.waitingForOpponent
              : OnlineMatchState.connecting;
        });
        _initOnlineOrLocal();
      },
      onTimeout: () {
        if (!mounted) return;
        _quickMatchTimer?.cancel();
        setState(() {
          _onlineMatchState = OnlineMatchState.quickMatchTimedOut;
        });
      },
      onError: () {
        if (!mounted) return;
        _quickMatchTimer?.cancel();
        setState(() {
          _onlineMatchState = OnlineMatchState.quickMatchTimedOut;
        });
      },
    );
  }

  void _initOnlineOrLocal() {
    if (widget.gameMode == GameMode.online &&
        _effectiveRoomCode != null &&
        _effectiveOnlineRole != OnlineRole.quickMatch) {
      final myName = _settings.p1Name;
      final myInitial = _settings.p1Initial;
      final myRole = _effectiveOnlineRole == OnlineRole.host ? 'host' : 'join';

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
        _hostWaitTimer?.cancel();
        final initialCollision =
            config.hostInitial.toUpperCase() == config.joinerInitial.toUpperCase();
        final resolvedColors = AppTheme.resolveMatchColors(
          config.hostColorId,
          config.joinerColorId,
        );
        setState(() {
          _effectiveGridSize = config.gridSize;
          _p1DisplayName = config.hostName;
          _p1DisplayInitial = initialCollision ? 'P1' : config.hostInitial;
          _p2DisplayName = config.joinerName;
          _p2DisplayInitial = initialCollision ? 'P2' : config.joinerInitial;
          _p1Color = resolvedColors.p1;
          _p2Color = resolvedColors.p2;
          _isOpponentOnline = true;
          _onlineMatchState = OnlineMatchState.ready;
          _currentPlayer = 1; // Host always starts
        });
        if (resolvedColors.didFallback) {
          showDotBoxSnackBar(
            context,
            'Colors were too close — using Blue & Coral.',
          );
        }
        _sound.playBoxCapture();
        Future.delayed(const Duration(milliseconds: 1100), () {
          if (mounted) {
            _sound.playGameStart();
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
          (route) => route is! PopupRoute,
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
        roomCode: _effectiveRoomCode!,
        playerName: myName,
        playerInitial: myInitial,
        playerColorId: _settings.p1ColorId,
        role: myRole,
        gridSize: widget.gridSize,
      );
    }
  }

  void _handleOpponentForfeit() {
    if (_isGameOver) return;
    _turnCountdownTimer?.cancel();
    _disconnectTimer?.cancel();

    final myPlayerNum = _effectiveOnlineRole == OnlineRole.host ? 1 : 2;
    for (int r = 0; r < _effectiveGridSize; r++) {
      for (int c = 0; c < _effectiveGridSize; c++) {
        final key = '${r}_$c';
        if (!_capturedBoxes.containsKey(key)) {
          _capturedBoxes[key] = myPlayerNum;
        }
      }
    }

    _handleMatchEnd(isAbandonment: true);

    showDotBoxSnackBar(
      context,
      _effectiveOnlineRole == OnlineRole.host
          ? '$_p2DisplayName has forfeited. You win!'
          : '$_p1DisplayName has forfeited. You win!',
      duration: const Duration(seconds: 4),
    );
  }

  void _showOpponentRematchRequestDialog() {
    final opponentName =
        _effectiveOnlineRole == OnlineRole.host ? _p2DisplayName : _p1DisplayName;
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: AppTheme.overlay,
      builder: (ctx) => DotBoxDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppTheme.surface2,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.refresh_rounded,
                color: AppTheme.playerBlue,
                size: 26,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Rematch requested',
              style: AppTheme.displayStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '$opponentName wants a rematch on a fresh $_effectiveGridSize×$_effectiveGridSize board.',
              style: AppTheme.bodyStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            DotBoxPrimaryButton(
              label: 'Accept Rematch',
              onPressed: () {
                Navigator.of(ctx).pop();
                _supabase.broadcastRematchAccept(gridSize: _effectiveGridSize);
                _resetMatch();
              },
              height: 52,
              fontSize: 18,
            ),
            const SizedBox(height: 10),
            DotBoxSecondaryButton(
              label: 'Decline',
              onPressed: () => Navigator.of(ctx).pop(),
              height: 48,
              fontSize: 16,
            ),
          ],
        ),
      ),
    );
  }

  void _startHostWaitCountdown() {
    _hostWaitTimer?.cancel();
    _hostWaitRemaining = 180;

    _hostWaitTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted ||
          _onlineMatchState != OnlineMatchState.waitingForOpponent) {
        timer.cancel();
        return;
      }
      setState(() {
        _hostWaitRemaining--;
      });

      if (_hostWaitRemaining <= 0) {
        timer.cancel();
        _supabase.leaveCurrentRoom();
        setState(() {
          _onlineMatchState = OnlineMatchState.hostTimedOut;
        });
      }
    });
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

    final myPlayerNum = _effectiveOnlineRole == OnlineRole.host ? 1 : 2;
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
      _recentlyCapturedBoxKeys.clear();
      _justClaimedBox = false;
      _previewLine = null;
      _hintLine = null;
      _isGameOver = false;
      _isAiThinking = false;
      _statsRecorded = false;
      _isOpponentOnline = true;
      if (widget.gameMode == GameMode.online) {
        _onlineMatchState = OnlineMatchState.playing;
      }
    });
    _cancelOpponentDisconnectCountdown();
    _resetTurnTimer();

    if (widget.gameMode == GameMode.ai ||
        widget.gameMode == GameMode.passAndPlay) {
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
      barrierColor: AppTheme.overlay,
      builder: (dialogCtx) => DotBoxDialog(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Who moves first?',
              style: AppTheme.displayStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Pick who draws the opening line.',
              style: AppTheme.bodyStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),

            // Player 1 Option Row
            _buildFirstMoveOption(
              name: widget.gameMode == GameMode.ai
                  ? 'You (${_settings.p1Name})'
                  : _settings.p1Name,
              initial: _settings.resolvedInitial(1),
              subtitle: 'Make the opening move',
              isPlayer1: true,
              isAi: false,
              highlighted: true,
              onTap: () {
                _sound.playGameStart();
                Navigator.of(dialogCtx).pop();
                setState(() {
                  _currentPlayer = 1;
                });
                _resetTurnTimer();
              },
            ),
            const SizedBox(height: 12),

            // Player 2 / AI Option Row
            _buildFirstMoveOption(
              name: p2DisplayName,
              initial: _settings.resolvedInitial(2),
              subtitle: widget.gameMode == GameMode.ai
                  ? 'Let the AI open the match'
                  : 'Play first move',
              isPlayer1: false,
              isAi: widget.gameMode == GameMode.ai,
              highlighted: false,
              onTap: () {
                _sound.playGameStart();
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

            // Random Coin Toss
            DotBoxSecondaryButton(
              label: 'Random coin toss',
              icon: Icons.casino_outlined,
              height: 52,
              fontSize: 17,
              onPressed: () {
                _sound.playCoinToss();
                Navigator.of(dialogCtx).pop();
                final randomPlayer = math.Random().nextBool() ? 1 : 2;
                setState(() {
                  _currentPlayer = randomPlayer;
                });
                _resetTurnTimer();
                Future.delayed(const Duration(milliseconds: 140), () {
                  if (mounted) _sound.playGameStart();
                });
                if (randomPlayer == 2 && widget.gameMode == GameMode.ai) {
                  _triggerAiMove();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFirstMoveOption({
    required String name,
    required String initial,
    required String subtitle,
    required bool isPlayer1,
    required bool isAi,
    required bool highlighted,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: '$name. $subtitle',
      child: Material(
        color: AppTheme.surface2,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: () {
            _sound.playSelectBlip();
            onTap();
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted ? _p1Color.fill : AppTheme.border,
                width: AppTheme.borderWidth,
              ),
            ),
            child: Row(
              children: [
                DotBoxAvatar(
                  initial: initial,
                  isAi: isAi,
                  isPlayer1: isPlayer1,
                  fillColor: isPlayer1 ? _p1Color.fill : _p2Color.fill,
                  size: 44,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: AppTheme.displayStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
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
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: AppTheme.textMuted,
                ),
              ],
            ),
          ),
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
      final myPlayerNum = _effectiveOnlineRole == OnlineRole.host ? 1 : 2;
      if (_currentPlayer != myPlayerNum) return true;
      if (!_isOpponentOnline) return true;
    }
    return false;
  }

  void _onLineSelected(LineKey line) {
    if (_isBoardLocked) return;
    if (_claimedLines.containsKey(line.key)) return;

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

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    setState(() {
      _claimedLines[line.key] = player;
      _lastPlayedLineKey = line.key;
      _previewLine = null;
      _hintLine = null;
    });

    if (reduceMotion) {
      _lineAnimController.value = 1.0;
    } else {
      _lineAnimController.forward(from: 0.0);
    }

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

    if (newlyCompleted.isNotEmpty) {
      setState(() {
        _recentlyCapturedBoxKeys
          ..clear()
          ..addAll(newlyCompleted.map((b) => '${b.row}_${b.col}'));
        _justClaimedBox = true;
      });
      if (reduceMotion) {
        _boxAnimController.value = 1.0;
      } else {
        _boxAnimController.forward(from: 0.0);
      }
    } else {
      setState(() {
        _recentlyCapturedBoxKeys.clear();
        _justClaimedBox = false;
      });
    }

    final totalBoxes = _effectiveGridSize * _effectiveGridSize;
    if (_capturedBoxes.length >= totalBoxes) {
      _handleMatchEnd();
      return;
    }

    if (newlyCompleted.isNotEmpty) {
      _sound.playBoxCapture(comboCount: newlyCompleted.length);
      _resetTurnTimer();

      if (widget.gameMode == GameMode.ai && _currentPlayer == 2) {
        _triggerAiMove();
      }
    } else {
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

    final delay = widget.aiDifficulty == AiDifficulty.casual ? 450 : 650;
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

    if (!_statsRecorded) {
      _statsRecorded = true;
      final isLocalP1 = widget.gameMode != GameMode.online ||
          _effectiveOnlineRole == OnlineRole.host;
      StatsService().recordMatch(
        mode: widget.gameMode,
        difficulty: widget.gameMode == GameMode.ai ? widget.aiDifficulty : null,
        p1Score: p1Score,
        p2Score: p2Score,
        isLocalP1: isLocalP1,
      );
    }

    _confettiController.play();
    _sound.playMatchEnd(isTie: isTie, player1Won: p1Won);

    Future.delayed(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: AppTheme.overlay,
        builder: (context) => PostMatchDialog(
          p1Name: _p1DisplayName,
          p2Name: _p2DisplayName,
          p1Initial: _p1DisplayInitial,
          p2Initial: _p2DisplayInitial,
          isAiMatch: widget.gameMode == GameMode.ai,
          p1Score: p1Score,
          p2Score: p2Score,
          totalMoves: _claimedLines.length,
          p1Color: _p1Color.fill,
          p1TextColor: _p1Color.textColor(AppTheme.isDark),
          p2Color: _p2Color.fill,
          p2TextColor: _p2Color.textColor(AppTheme.isDark),
          onPlayAgain: () {
            if (widget.gameMode == GameMode.online) {
              _supabase.broadcastRematchRequest();
              showDotBoxSnackBar(
                context,
                'Rematch proposed! Waiting for opponent to accept...',
                duration: const Duration(seconds: 4),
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
            Navigator.of(context).pop();
          },
        ),
      );
    });
  }

  void _undoMove() {
    if (_moveHistory.isEmpty || _isGameOver) return;
    if (widget.gameMode == GameMode.online) return;
    _sound.playUndoBlip();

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
        _lastPlayedLineKey =
            _moveHistory.isNotEmpty ? _moveHistory.last.line.key : null;
        _recentlyCapturedBoxKeys.clear();
        _justClaimedBox = false;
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
        _lastPlayedLineKey =
            _moveHistory.isNotEmpty ? _moveHistory.last.line.key : null;
        _recentlyCapturedBoxKeys.clear();
        _justClaimedBox = false;
        _previewLine = null;
        _hintLine = null;
      });
      _resetTurnTimer();
    }
  }

  void _giveHint() {
    if (widget.gameMode == GameMode.online ||
        _isBoardLocked ||
        _claimedLines.length ==
            2 * _effectiveGridSize * (_effectiveGridSize + 1)) {
      return;
    }
    final hint = AiEngine.chooseMove(
      gridSize: _effectiveGridSize,
      claimedLines: _claimedLines.keys.toSet(),
      difficulty: AiDifficulty.tactical,
    );
    if (hint != null) {
      _sound.playHintChime();
      setState(() {
        _hintLine = hint;
      });
      _hintTimer?.cancel();
      _hintTimer = Timer(const Duration(milliseconds: 1600), () {
        if (mounted) {
          setState(() {
            _hintLine = null;
          });
        }
      });
    }
  }

  Future<void> _showPauseMenuDialog() async {
    await showDialog<void>(
      context: context,
      barrierColor: AppTheme.overlay,
      builder: (ctx) => DotBoxDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Game Menu',
              style: AppTheme.displayStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              _headerTitle,
              style: AppTheme.bodyStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 22),
            DotBoxPrimaryButton(
              label: 'Resume',
              onPressed: () => Navigator.of(ctx).pop(),
              height: 52,
              fontSize: 18,
            ),
            if (widget.gameMode != GameMode.online) ...[
              const SizedBox(height: 10),
              DotBoxSecondaryButton(
                label: 'Restart',
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _resetMatch();
                },
                height: 50,
                fontSize: 18,
              ),
            ],
            const SizedBox(height: 10),
            DotBoxSecondaryButton(
              label: 'Settings',
              onPressed: () async {
                Navigator.of(ctx).pop();
                await SettingsSheet.show(context);
                if (mounted) {
                  setState(() {
                    if (widget.gameMode == GameMode.ai) {
                      final resolved = AppTheme.resolveMatchColors(
                          _settings.p1ColorId, 'coral');
                      _p1Color = resolved.p1;
                      _p2Color = resolved.p2;
                    } else if (widget.gameMode == GameMode.passAndPlay) {
                      final resolved = AppTheme.resolveMatchColors(
                          _settings.p1ColorId, _settings.p2ColorId);
                      _p1Color = resolved.p1;
                      _p2Color = resolved.p2;
                    }
                  });
                }
              },
              height: 50,
              fontSize: 18,
            ),
            const SizedBox(height: 10),
            DotBoxDestructiveButton(
              label: 'Leave match',
              outlined: true,
              onPressed: () async {
                Navigator.of(ctx).pop();
                if (_claimedLines.isEmpty || _isGameOver) {
                  if (widget.gameMode == GameMode.online) {
                    _supabase.leaveCurrentRoom();
                  }
                  if (mounted) Navigator.of(context).pop();
                  return;
                }
                final leave = await _showLeaveDialog();
                if (leave && mounted) {
                  Navigator.of(context).pop();
                }
              },
              height: 50,
              fontSize: 18,
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _showLeaveDialog() async {
    final isOnlineActive = widget.gameMode == GameMode.online &&
        _onlineMatchState == OnlineMatchState.playing &&
        !_isGameOver;

    final shouldLeave = await showDialog<bool>(
      context: context,
      barrierColor: AppTheme.overlay,
      builder: (ctx) => DotBoxDialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isOnlineActive ? 'Forfeit match?' : 'Leave match?',
              style: AppTheme.displayStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isOnlineActive
                  ? 'Leaving now will forfeit the game to your opponent.'
                  : 'Your match progress will be lost.',
              style: AppTheme.bodyStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            DotBoxDestructiveButton(
              label: isOnlineActive ? 'Forfeit & Leave' : 'Leave match',
              onPressed: () {
                if (isOnlineActive) {
                  _supabase.broadcastForfeit();
                  _supabase.leaveCurrentRoom();
                }
                Navigator.of(ctx).pop(true);
              },
              height: 52,
              fontSize: 18,
            ),
            const SizedBox(height: 10),
            DotBoxSecondaryButton(
              label: 'Stay',
              onPressed: () => Navigator.of(ctx).pop(false),
              height: 50,
              fontSize: 18,
            ),
          ],
        ),
      ),
    );
    return shouldLeave ?? false;
  }

  String get _headerTitle {
    switch (widget.gameMode) {
      case GameMode.ai:
        switch (widget.aiDifficulty) {
          case AiDifficulty.casual:
            return 'Casual AI';
          case AiDifficulty.tactical:
            return 'Tactical AI';
          case AiDifficulty.master:
            return 'Master AI';
        }
      case GameMode.passAndPlay:
        return 'Pass & Play';
      case GameMode.online:
        return _effectiveRoomCode != null
            ? 'Room $_effectiveRoomCode'
            : 'Quick Match';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p1Score = _capturedBoxes.values.where((p) => p == 1).length;
    final p2Score = _capturedBoxes.values.where((p) => p == 2).length;
    final totalBoxes = _effectiveGridSize * _effectiveGridSize;
    final boxesLeft = totalBoxes - _capturedBoxes.length;
    final totalLines = 2 * _effectiveGridSize * (_effectiveGridSize + 1);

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
                  // Header
                  _buildHeader(isOnlineLobby),

                  if (isOnlineLobby)
                    Expanded(child: _buildOnlineLobbyView())
                  else ...[
                    // Scoreboard
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.screenPaddingH,
                      ),
                      child: _buildScoreboard(
                        p1Score: p1Score,
                        p2Score: p2Score,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Status row + segmented progress strip
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.screenPaddingH,
                      ),
                      child: _buildStatusAndProgress(
                        boxesLeft: boxesLeft,
                        totalBoxes: totalBoxes,
                        totalLines: totalLines,
                      ),
                    ),

                    if (widget.gameMode == GameMode.online)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppTheme.screenPaddingH,
                          8,
                          AppTheme.screenPaddingH,
                          0,
                        ),
                        child: _buildOnlineStatusBanner(),
                      ),

                    // Board Panel
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTheme.screenPaddingH,
                            vertical: 14,
                          ),
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(
                                    AppTheme.radiusBoard),
                                border: Border.all(
                                  color: AppTheme.border,
                                  width: AppTheme.borderWidth,
                                ),
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onPanDown: (details) {
                                      _handleTouch(details.localPosition,
                                          constraints.biggest);
                                    },
                                    onPanUpdate: (details) {
                                      _handleTouch(details.localPosition,
                                          constraints.biggest);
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
                                      _handleTouch(details.localPosition,
                                          constraints.biggest);
                                      if (_previewLine != null) {
                                        _onLineSelected(_previewLine!);
                                      }
                                    },
                                    child: AnimatedBuilder(
                                      animation: Listenable.merge([
                                        _lineAnimController,
                                        _boxAnimController,
                                      ]),
                                      builder: (context, _) {
                                        return CustomPaint(
                                          size: constraints.biggest,
                                          painter: _BoardPainter(
                                            gridSize: _effectiveGridSize,
                                            claimedLines: _claimedLines,
                                            capturedBoxes: _capturedBoxes,
                                            previewLine: _previewLine,
                                            hintLine: _hintLine,
                                            lastPlayedLineKey:
                                                _lastPlayedLineKey,
                                            lineAnimProgress:
                                                _lineAnimController.value,
                                            recentlyCapturedBoxKeys:
                                                _recentlyCapturedBoxKeys,
                                            boxAnimProgress:
                                                _boxAnimController.value,
                                            activePlayer: _currentPlayer,
                                            p1Initial: _p1DisplayInitial,
                                            p2Initial: _p2DisplayInitial,
                                            p1Color: _p1Color.fill,
                                            p2Color: _p2Color.fill,
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Bottom Bar: Undo + Show hint (local & AI modes only)
                    if (widget.gameMode != GameMode.online)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppTheme.screenPaddingH,
                          4,
                          AppTheme.screenPaddingH,
                          AppTheme.screenPaddingBottom,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: DotBoxSecondaryButton(
                                label: 'Undo',
                                icon: Icons.undo_rounded,
                                height: 54,
                                fontSize: 18,
                                onPressed:
                                    _moveHistory.isNotEmpty && !_isBoardLocked
                                        ? _undoMove
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 6,
                              child: DotBoxPrimaryButton(
                                label: 'Show hint',
                                icon: Icons.lightbulb_outline_rounded,
                                height: 54,
                                fontSize: 18,
                                borderRadius: AppTheme.radiusBottomBtn,
                                onPressed: !_isBoardLocked ? _giveHint : null,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox(height: AppTheme.screenPaddingBottom),
                  ],
                ],
              ),
            ),

            // Victory Celebration Confetti Cannons (Center + Left + Right)
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  AppTheme.primaryYellow,
                  AppTheme.playerBlue,
                  AppTheme.aiCoral,
                  Color(0xFFFAFAFA),
                ],
                numberOfParticles: 45,
                maxBlastForce: 26,
                minBlastForce: 10,
                gravity: 0.22,
                emissionFrequency: 0.04,
              ),
            ),
            Align(
              alignment: Alignment.topLeft,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: math.pi / 4,
                shouldLoop: false,
                colors: const [
                  AppTheme.primaryYellow,
                  AppTheme.playerBlue,
                  AppTheme.aiCoral,
                ],
                numberOfParticles: 24,
                maxBlastForce: 28,
                minBlastForce: 12,
                gravity: 0.24,
                emissionFrequency: 0.05,
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirection: 3 * math.pi / 4,
                shouldLoop: false,
                colors: const [
                  AppTheme.primaryYellow,
                  AppTheme.playerBlue,
                  AppTheme.aiCoral,
                ],
                numberOfParticles: 24,
                maxBlastForce: 28,
                minBlastForce: 12,
                gravity: 0.24,
                emissionFrequency: 0.05,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isOnlineLobby) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.screenPaddingTop - 6,
        AppTheme.screenPaddingH,
        14,
      ),
      child: Row(
        children: [
          DotBoxIconButton(
            icon: Icons.chevron_left_rounded,
            semanticLabel: 'Back',
            onPressed: () async {
              if (_claimedLines.isEmpty || _isGameOver || isOnlineLobby) {
                if (widget.gameMode == GameMode.online) {
                  _supabase.leaveCurrentRoom();
                }
                Navigator.of(context).pop();
                return;
              }
              final navigator = Navigator.of(context);
              final leave = await _showLeaveDialog();
              if (leave && mounted) {
                navigator.pop();
              }
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _headerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.displayStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$_effectiveGridSize×$_effectiveGridSize board',
                  style: AppTheme.bodyStyle(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          DotBoxIconButton(
            icon: Icons.tune_rounded,
            semanticLabel: 'Match menu and settings',
            onPressed: _showPauseMenuDialog,
          ),
        ],
      ),
    );
  }

  Widget _buildScoreboard({
    required int p1Score,
    required int p2Score,
  }) {
    final isP1Active = _currentPlayer == 1 && !_isGameOver;
    final isP2Active = _currentPlayer == 2 && !_isGameOver;

    return Row(
      children: [
        Expanded(
          child: _buildPlayerScoreCard(
            name: _p1DisplayName,
            initial: _p1DisplayInitial,
            score: p1Score,
            isPlayer1: true,
            isAi: false,
            isActive: isP1Active,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildPlayerScoreCard(
            name: _p2DisplayName,
            initial: _p2DisplayInitial,
            score: p2Score,
            isPlayer1: false,
            isAi: widget.gameMode == GameMode.ai,
            isActive: isP2Active,
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerScoreCard({
    required String name,
    required String initial,
    required int score,
    required bool isPlayer1,
    required bool isAi,
    required bool isActive,
  }) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final colorOpt = isPlayer1 ? _p1Color : _p2Color;
    final accent = colorOpt.fill;
    final accentText = colorOpt.textColor(AppTheme.isDark);
    final activeBg = colorOpt.activeCardBg(AppTheme.isDark);

    final String statusTag;
    if (!isActive) {
      statusTag = 'WAITING';
    } else if (isAi) {
      statusTag = 'AI MOVE';
    } else if (widget.gameMode == GameMode.online) {
      final isMyCard = (isPlayer1 && _effectiveOnlineRole == OnlineRole.host) ||
          (!isPlayer1 && _effectiveOnlineRole == OnlineRole.join);
      statusTag = isMyCard ? 'YOUR MOVE' : 'THEIR MOVE';
    } else {
      statusTag = 'YOUR MOVE';
    }

    return AnimatedContainer(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isActive ? activeBg : AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: isActive ? accent : AppTheme.border,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DotBoxAvatar(
                initial: initial,
                isAi: isAi,
                isPlayer1: isPlayer1,
                fillColor: accent,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$score',
                style: AppTheme.displayStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w700,
                  color: accentText,
                  height: 1.0,
                  tabularFigures: true,
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  statusTag,
                  style: AppTheme.bodyStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 11 * 0.06,
                    color: accentText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusAndProgress({
    required int boxesLeft,
    required int totalBoxes,
    required int totalLines,
  }) {
    String chipText;
    if (_isGameOver) {
      chipText = 'Match finished';
    } else if (_justClaimedBox) {
      chipText = 'Box! Go again';
    } else if (widget.gameMode == GameMode.online) {
      final isMyTurn = (_effectiveOnlineRole == OnlineRole.host &&
              _currentPlayer == 1) ||
          (_effectiveOnlineRole == OnlineRole.join && _currentPlayer == 2);
      final activeName =
          _currentPlayer == 1 ? _p1DisplayName : _p2DisplayName;
      chipText = isMyTurn ? 'Your move' : "$activeName's move";
    } else if (widget.gameMode == GameMode.ai &&
        (_currentPlayer == 2 || _isAiThinking)) {
      chipText = 'AI thinking...';
    } else {
      final activeName =
          _currentPlayer == 1 ? _p1DisplayName : _p2DisplayName;
      chipText = "$activeName's move";
    }

    // Build ordered list of claimed box owners for the progress strip
    final owners = _capturedBoxes.values.toList();

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$boxesLeft ${boxesLeft == 1 ? 'box' : 'boxes'} left · ${_claimedLines.length} of $totalLines lines',
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  color: AppTheme.textMuted,
                ),
              ),
            ),
            if (_settings.turnTimerSeconds > 0 && !_isGameOver) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _timeRemaining <= 5
                      ? AppTheme.aiCoral
                      : AppTheme.surface2,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_timeRemaining}s',
                  style: AppTheme.bodyStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _timeRemaining <= 5
                        ? AppTheme.inkOnAccent
                        : AppTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _justClaimedBox && !_isGameOver
                    ? AppTheme.primaryYellow
                    : AppTheme.surface2,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                chipText,
                style: AppTheme.bodyStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _justClaimedBox && !_isGameOver
                      ? AppTheme.inkOnYellow
                      : AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Segmented progress strip: 1 segment per box
        Row(
          children: [
            for (int i = 0; i < totalBoxes; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: i < owners.length
                        ? (owners[i] == 1 ? _p1Color.fill : _p2Color.fill)
                        : AppTheme.border,
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusProgressSeg),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildOnlineStatusBanner() {
    if (!_isOpponentOnline) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(AppTheme.radiusInput),
          border: Border.all(
            color: AppTheme.aiCoral,
            width: AppTheme.borderWidth,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded,
                color: AppTheme.aiCoralText, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Opponent offline · Victory in ${_disconnectCountdown}s',
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.aiCoralText,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_connectionStatus == 'error' || _connectionStatus == 'disconnected') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(AppTheme.radiusInput),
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
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Connection lost. Reconnecting...',
                style: AppTheme.bodyStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  void _handleTouch(Offset touch, Size boardSize) {
    if (_isBoardLocked) return;

    final padding = boardSize.width * 0.08;
    final gridWidth = boardSize.width - (padding * 2);
    final step = gridWidth / _effectiveGridSize;

    LineKey? closest;
    double minDistance = math.max(24.0, step * 0.36);

    // 1. Horizontal lines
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
          dist = math.sqrt(
              math.pow(touch.dx - x1, 2) + math.pow(touch.dy - y, 2));
        } else {
          dist = math.sqrt(
              math.pow(touch.dx - x2, 2) + math.pow(touch.dy - y, 2));
        }

        if (dist < minDistance) {
          minDistance = dist;
          closest = LineKey(isHorizontal: true, row: r, col: c);
        }
      }
    }

    // 2. Vertical lines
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
          dist = math.sqrt(
              math.pow(touch.dx - x, 2) + math.pow(touch.dy - y1, 2));
        } else {
          dist = math.sqrt(
              math.pow(touch.dx - x, 2) + math.pow(touch.dy - y2, 2));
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
    final code = (_effectiveRoomCode ?? '----').padRight(4, '-');
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final blobAsset = isDark
        ? 'lib/assets/Idle_AI_Blob.json'
        : 'lib/assets/Idle_AI_Blob light mode.json';

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.screenPaddingH),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusDialog),
            border: Border.all(
              color: AppTheme.border,
              width: AppTheme.borderWidth,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_onlineMatchState == OnlineMatchState.searchingQuickMatch) ...[
                SizedBox(
                  width: 150,
                  height: 150,
                  child: Transform.scale(
                    scale: 1.45,
                    child: Lottie.asset(
                      blobAsset,
                      fit: BoxFit.contain,
                      repeat: true,
                      animate: !reduceMotion,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Finding opponent...',
                  style: AppTheme.displayStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _quickMatchExpandedToAny
                      ? 'No $_effectiveGridSize×$_effectiveGridSize match yet — expanding to any board size.'
                      : 'Matching $_effectiveGridSize×$_effectiveGridSize players first...',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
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
                    Text(
                      'Searching...',
                      style: AppTheme.bodyStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.surface2,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppTheme.border, width: 1.5),
                      ),
                      child: Text(
                        '${_quickMatchRemaining}s',
                        style: AppTheme.displayStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          tabularFigures: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius:
                      BorderRadius.circular(AppTheme.radiusProgressSeg),
                  child: LinearProgressIndicator(
                    value: (_quickMatchRemaining / 60.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppTheme.border,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.primaryYellow,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                DotBoxSecondaryButton(
                  label: 'Cancel',
                  onPressed: () {
                    _quickMatchTimer?.cancel();
                    _supabase.cancelQuickMatch();
                    Navigator.of(context).pop();
                  },
                  height: 52,
                  fontSize: 18,
                ),
              ] else if (_onlineMatchState ==
                  OnlineMatchState.quickMatchTimedOut) ...[
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTheme.aiCoral,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_search_rounded,
                    color: AppTheme.inkOnAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No opponent found',
                  style: AppTheme.displayStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'No players were in the queue right now. Try again or create a room code.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                DotBoxPrimaryButton(
                  label: 'Try again',
                  onPressed: _startQuickMatchSearch,
                  height: 52,
                  fontSize: 18,
                ),
                const SizedBox(height: 10),
                DotBoxSecondaryButton(
                  label: 'Back to Home',
                  onPressed: () {
                    _supabase.cancelQuickMatch();
                    Navigator.of(context).pop();
                  },
                  height: 50,
                  fontSize: 18,
                ),
              ] else if (_onlineMatchState ==
                  OnlineMatchState.waitingForOpponent) ...[
                SizedBox(
                  width: 150,
                  height: 150,
                  child: Transform.scale(
                    scale: 1.45,
                    child: Lottie.asset(
                      blobAsset,
                      fit: BoxFit.contain,
                      repeat: true,
                      animate: !reduceMotion,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Room $code',
                  style: AppTheme.displayStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    tabularFigures: true,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Share this code with your friend to start the match.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (int i = 0; i < 4; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Container(
                        width: 44,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(
                              AppTheme.radiusRoomCodeTile),
                          border: Border.all(
                            color: AppTheme.borderStrong,
                            width: AppTheme.borderWidth,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          code[i],
                          style: AppTheme.displayStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            tabularFigures: true,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    DotBoxIconButton(
                      icon: Icons.copy_rounded,
                      semanticLabel: 'Copy room code',
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: _effectiveRoomCode ?? ''));
                        showDotBoxSnackBar(context, 'Room code copied!');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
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
                    Text(
                      'Waiting for opponent...',
                      style: AppTheme.bodyStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: _hostWaitRemaining <= 15
                            ? AppTheme.aiCoral
                            : AppTheme.surface2,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _hostWaitRemaining <= 15
                              ? AppTheme.aiCoral
                              : AppTheme.border,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '${_hostWaitRemaining}s',
                        style: AppTheme.displayStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _hostWaitRemaining <= 15
                              ? AppTheme.inkOnAccent
                              : AppTheme.textPrimary,
                          tabularFigures: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius:
                      BorderRadius.circular(AppTheme.radiusProgressSeg),
                  child: LinearProgressIndicator(
                    value: (_hostWaitRemaining / 180.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppTheme.border,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _hostWaitRemaining <= 15
                          ? AppTheme.aiCoral
                          : AppTheme.primaryYellow,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                DotBoxSecondaryButton(
                  label: 'Cancel',
                  onPressed: () {
                    _hostWaitTimer?.cancel();
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  height: 52,
                  fontSize: 18,
                ),
              ] else if (_onlineMatchState == OnlineMatchState.connecting) ...[
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation(AppTheme.primaryYellow),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Connecting to room...',
                  style: AppTheme.displayStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Room $code',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 22),
                DotBoxSecondaryButton(
                  label: 'Cancel',
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  height: 50,
                  fontSize: 18,
                ),
              ] else if (_onlineMatchState == OnlineMatchState.ready) ...[
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTheme.primaryYellow,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: AppTheme.inkOnYellow,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Opponent connected!',
                  style: AppTheme.displayStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$_p1DisplayName vs $_p2DisplayName · $_effectiveGridSize×$_effectiveGridSize board',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ] else if (_onlineMatchState == OnlineMatchState.roomNotFound) ...[
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTheme.aiCoral,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.search_off_rounded,
                    color: AppTheme.inkOnAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Room not found',
                  style: AppTheme.displayStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'No active host found for code "$code". Check the code and try again.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                DotBoxPrimaryButton(
                  label: 'Back to Home',
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  height: 52,
                  fontSize: 18,
                ),
              ] else if (_onlineMatchState == OnlineMatchState.hostTimedOut) ...[
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTheme.aiCoral,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.timer_off_rounded,
                    color: AppTheme.inkOnAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Room expired',
                  style: AppTheme.displayStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'No opponent joined within 3 minutes.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                DotBoxPrimaryButton(
                  label: 'Back to Home',
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  height: 52,
                  fontSize: 18,
                ),
              ] else if (_onlineMatchState == OnlineMatchState.roomFull) ...[
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTheme.aiCoral,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.group_off_rounded,
                    color: AppTheme.inkOnAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Room is full',
                  style: AppTheme.displayStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Room "$code" already has 2 players in a match.',
                  style: AppTheme.bodyStyle(
                    fontSize: 14,
                    color: AppTheme.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                DotBoxPrimaryButton(
                  label: 'Back to Home',
                  onPressed: () {
                    _supabase.leaveCurrentRoom();
                    Navigator.of(context).pop();
                  },
                  height: 52,
                  fontSize: 18,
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
  final double lineAnimProgress;
  final Set<String> recentlyCapturedBoxKeys;
  final double boxAnimProgress;
  final int activePlayer;
  final String p1Initial;
  final String p2Initial;
  final Color p1Color;
  final Color p2Color;

  _BoardPainter({
    required this.gridSize,
    required this.claimedLines,
    required this.capturedBoxes,
    required this.previewLine,
    required this.hintLine,
    required this.lastPlayedLineKey,
    required this.lineAnimProgress,
    required this.recentlyCapturedBoxKeys,
    required this.boxAnimProgress,
    required this.activePlayer,
    required this.p1Initial,
    required this.p2Initial,
    required this.p1Color,
    required this.p2Color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final padding = size.width * 0.08;
    final gridWidth = size.width - (padding * 2);
    final step = gridWidth / gridSize;

    Offset getDotPos(int r, int c) {
      return Offset(padding + c * step, padding + r * step);
    }

    final lineStrokeWidth = gridSize == 3 ? 9.0 : (gridSize == 4 ? 7.5 : 6.5);
    final dotRadius = gridSize == 3 ? 7.0 : (gridSize == 4 ? 6.0 : 5.0);

    // 1. Draw Captured Boxes (inset rounded square in owner's color + initial)
    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        final boxKey = '${r}_$c';
        if (capturedBoxes.containsKey(boxKey)) {
          final player = capturedBoxes[boxKey]!;
          final isP1 = player == 1;
          final isRecent = recentlyCapturedBoxKeys.contains(boxKey);
          final scale = isRecent
              ? (0.8 + 0.2 * Curves.easeOutBack.transform(boxAnimProgress))
              : 1.0;

          final topLeft = getDotPos(r, c);
          final inset = step * 0.13;
          final center =
              Offset(topLeft.dx + step / 2, topLeft.dy + step / 2);
          final boxSize = (step - inset * 2) * scale;
          final boxRect = Rect.fromCenter(
            center: center,
            width: boxSize,
            height: boxSize,
          );

          final fillPaint = Paint()
            ..color = isP1 ? p1Color : p2Color
            ..style = PaintingStyle.fill;

          canvas.drawRRect(
            RRect.fromRectAndRadius(
                boxRect, Radius.circular((boxSize * 0.2).clamp(6.0, 14.0))),
            fillPaint,
          );

          // Owner initial in Fredoka 30/700 (scaled for larger boards)
          final initial = isP1 ? p1Initial : p2Initial;
          final fontSize = (step * 0.40 * scale).clamp(13.0, 30.0);
          final textPainter = TextPainter(
            text: TextSpan(
              text: initial,
              style: AppTheme.displayStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: AppTheme.inkOnAccent,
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

          // Subtle "+1" float on newly captured box
          if (isRecent && boxAnimProgress < 1.0) {
            final plusAlpha = (1.0 - boxAnimProgress).clamp(0.0, 1.0);
            final plusPainter = TextPainter(
              text: TextSpan(
                text: '+1',
                style: AppTheme.displayStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryYellow.withValues(alpha: plusAlpha),
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            plusPainter.paint(
              canvas,
              Offset(
                center.dx - plusPainter.width / 2,
                boxRect.top - 14 * boxAnimProgress - 6,
              ),
            );
          }
        }
      }
    }

    // 2. Draw Unclaimed Edges as round dotted lines in gridDots color
    final undrawnDotPaint = Paint()
      ..color = AppTheme.gridDots
      ..style = PaintingStyle.fill;

    for (int r = 0; r <= gridSize; r++) {
      for (int c = 0; c < gridSize; c++) {
        final key = 'h_${r}_$c';
        if (!claimedLines.containsKey(key)) {
          _drawDottedEdge(
            canvas,
            getDotPos(r, c),
            getDotPos(r, c + 1),
            undrawnDotPaint,
            dotRadius: 2.0,
            spacing: (step / 6).clamp(6.0, 11.0),
          );
        }
      }
    }

    for (int r = 0; r < gridSize; r++) {
      for (int c = 0; c <= gridSize; c++) {
        final key = 'v_${r}_$c';
        if (!claimedLines.containsKey(key)) {
          _drawDottedEdge(
            canvas,
            getDotPos(r, c),
            getDotPos(r + 1, c),
            undrawnDotPaint,
            dotRadius: 2.0,
            spacing: (step / 6).clamp(6.0, 11.0),
          );
        }
      }
    }

    // 3. Draw Hint Edge if active (dotted light-blue suggested edge)
    if (hintLine != null && !claimedLines.containsKey(hintLine!.key)) {
      final hintPaint = Paint()
        ..color = AppTheme.playerBlueText
        ..style = PaintingStyle.fill;

      final p1 = getDotPos(hintLine!.row, hintLine!.col);
      final p2 = hintLine!.isHorizontal
          ? getDotPos(hintLine!.row, hintLine!.col + 1)
          : getDotPos(hintLine!.row + 1, hintLine!.col);

      _drawDottedEdge(
        canvas,
        p1,
        p2,
        hintPaint,
        dotRadius: 3.2,
        spacing: 10.0,
      );
    }

    // 4. Draw Touch Preview Line
    if (previewLine != null && !claimedLines.containsKey(previewLine!.key)) {
      final previewColor =
          (activePlayer == 1 ? p1Color : p2Color).withValues(alpha: 0.45);
      final previewPaint = Paint()
        ..color = previewColor
        ..strokeWidth = lineStrokeWidth
        ..strokeCap = StrokeCap.round;

      final p1 = getDotPos(previewLine!.row, previewLine!.col);
      final p2 = previewLine!.isHorizontal
          ? getDotPos(previewLine!.row, previewLine!.col + 1)
          : getDotPos(previewLine!.row + 1, previewLine!.col);

      canvas.drawLine(p1, p2, previewPaint);
    }

    // 5. Draw Claimed Edges (9px round-cap lines)
    claimedLines.forEach((key, player) {
      final parsed = LineKey.parse(key);
      final playerColor = player == 1 ? p1Color : p2Color;

      final p1 = getDotPos(parsed.row, parsed.col);
      final p2 = parsed.isHorizontal
          ? getDotPos(parsed.row, parsed.col + 1)
          : getDotPos(parsed.row + 1, parsed.col);

      final isLast = key == lastPlayedLineKey;
      final t = isLast ? lineAnimProgress : 1.0;
      final end = Offset.lerp(p1, p2, t) ?? p2;

      final linePaint = Paint()
        ..color = playerColor
        ..strokeWidth = lineStrokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, end, linePaint);
    });

    // 6. Draw Grid Dots (r=7 in text color)
    final dotPointPaint = Paint()
      ..color = AppTheme.textPrimary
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
    while (current < distance - spacing * 0.45) {
      final t = current / distance;
      final pos = Offset(p1.dx + dx * t, p1.dy + dy * t);
      canvas.drawCircle(pos, dotRadius, paint);
      current += spacing;
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}
