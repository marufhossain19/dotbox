import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/game_models.dart';

class OnlineMatchConfig {
  final int gridSize;
  final String hostName;
  final String hostInitial;
  final String joinerName;
  final String joinerInitial;
  final String hostColorId;
  final String joinerColorId;

  const OnlineMatchConfig({
    required this.gridSize,
    required this.hostName,
    required this.hostInitial,
    required this.joinerName,
    required this.joinerInitial,
    this.hostColorId = 'blue',
    this.joinerColorId = 'coral',
  });
}

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  // Production-embedded credentials
  static const String _defaultUrl = 'https://ddpizzukpfvmpzqgncxq.supabase.co';
  static const String _defaultAnonKey =
      'sb_publishable__7iR0RAnn4tg85ihcv2xJw_XH_XYBLm';

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  RealtimeChannel? _currentChannel;
  String? _currentRoomCode;
  String? get currentRoomCode => _currentRoomCode;

  Timer? _joinVerificationTimer;
  RealtimeChannel? _quickMatchChannel;
  Timer? _quickMatchTimer;
  Timer? _quickMatchFallbackTimer;

  // Callbacks
  Function(String lineKey, int player)? onRemoteMove;
  Function(OnlineMatchConfig config)? onMatchReady;
  Function(int gridSize)? onRemoteRestart;
  Function(bool isOnline)? onOpponentPresenceChanged;
  Function(String status)? onConnectionStatusChanged;
  VoidCallback? onRoomNotFound;
  VoidCallback? onRoomFull;
  VoidCallback? onRematchRequested;
  Function(int gridSize)? onRematchAccepted;
  VoidCallback? onOpponentForfeit;

  Future<bool> initialize() async {
    if (_isInitialized) return true;

    const envUrl = String.fromEnvironment('SUPABASE_URL');
    const envKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    final url = envUrl.isNotEmpty ? envUrl : _defaultUrl;
    final key = envKey.isNotEmpty ? envKey : _defaultAnonKey;

    try {
      await Supabase.initialize(
        url: url,
        // ignore: deprecated_member_use
        anonKey: key,
      );
      _isInitialized = true;
      return true;
    } catch (e) {
      debugPrint('Supabase init notice: $e');
      if (e.toString().contains('already initialized')) {
        _isInitialized = true;
        return true;
      }
      return false;
    }
  }

  Future<void> joinRoom({
    required String roomCode,
    required String playerName,
    required String playerInitial,
    String playerColorId = 'blue',
    required String role, // 'host' or 'join'
    required int gridSize,
  }) async {
    await leaveCurrentRoom();
    _currentRoomCode = roomCode;

    if (!_isInitialized) {
      final success = await initialize();
      if (!success) {
        onConnectionStatusChanged?.call('error');
        return;
      }
    }

    try {
      onConnectionStatusChanged?.call('connecting');
      final client = Supabase.instance.client;
      final channelName = 'room:$roomCode';
      final channel = client.channel(
        channelName,
        opts: const RealtimeChannelConfig(ack: true),
      );

      bool matchStarted = false;

      Map<String, dynamic> extractData(Map<String, dynamic> payload) {
        if (payload['payload'] is Map<String, dynamic>) {
          return payload['payload'] as Map<String, dynamic>;
        }
        return payload;
      }

      // 1. Listen for moves
      channel.onBroadcast(event: 'move', callback: (payload) {
        final data = extractData(payload);
        final lineKey = data['lineKey'] as String?;
        final player = data['player'] as int? ?? 1;
        if (lineKey != null) {
          onRemoteMove?.call(lineKey, player);
        }
      });

      // 2. Listen for room config from Host
      channel.onBroadcast(event: 'room_config', callback: (payload) {
        final data = extractData(payload);
        final hostGridSize = data['gridSize'] as int? ?? gridSize;
        final hostName = data['hostName'] as String? ?? 'Host';
        final hostInitial = data['hostInitial'] as String? ?? 'A';
        final hostColorId = data['hostColorId'] as String? ?? 'blue';

        if (role == 'join') {
          _joinVerificationTimer?.cancel();
          if (!matchStarted) {
            matchStarted = true;
            onMatchReady?.call(OnlineMatchConfig(
              gridSize: hostGridSize,
              hostName: hostName,
              hostInitial: hostInitial,
              joinerName: playerName,
              joinerInitial: playerInitial,
              hostColorId: hostColorId,
              joinerColorId: playerColorId,
            ));
            // Acknowledge to Host
            broadcastJoinerReady(
              joinerName: playerName,
              joinerInitial: playerInitial,
              joinerColorId: playerColorId,
            );
          }
        }
      });

      // 3. Listen for joiner acknowledgment
      channel.onBroadcast(event: 'joiner_ready', callback: (payload) {
        final data = extractData(payload);
        final joinerName = data['joinerName'] as String? ?? 'Player 2';
        final joinerInitial = data['joinerInitial'] as String? ?? 'B';
        final joinerColorId = data['joinerColorId'] as String? ?? 'coral';

        if (role == 'host' && !matchStarted) {
          matchStarted = true;
          onMatchReady?.call(OnlineMatchConfig(
            gridSize: gridSize,
            hostName: playerName,
            hostInitial: playerInitial,
            joinerName: joinerName,
            joinerInitial: joinerInitial,
            hostColorId: playerColorId,
            joinerColorId: joinerColorId,
          ));
        }
      });

      // 4. Rematch requests & accepts
      channel.onBroadcast(event: 'rematch_request', callback: (_) {
        onRematchRequested?.call();
      });

      channel.onBroadcast(event: 'rematch_accept', callback: (payload) {
        final data = extractData(payload);
        final newSize = data['gridSize'] as int? ?? gridSize;
        onRematchAccepted?.call(newSize);
      });

      // 5. Forfeit
      channel.onBroadcast(event: 'forfeit', callback: (_) {
        onOpponentForfeit?.call();
      });

      // 6. Presence synchronization & discovery
      channel.onPresenceSync((_) {
        final presenceStates = channel.presenceState();
        int hostCount = 0;
        int joinCount = 0;
        Map<String, dynamic>? hostPresence;
        Map<String, dynamic>? joinerPresence;

        for (final state in presenceStates) {
          for (final presence in state.presences) {
            final pRole = presence.payload['role'] as String?;
            if (pRole == 'host') {
              hostCount++;
              hostPresence = presence.payload;
            } else if (pRole == 'join') {
              joinCount++;
              joinerPresence = presence.payload;
            }
          }
        }

        // Room full check (>2 participants)
        if (role == 'join' && (hostCount + joinCount) > 2) {
          _joinVerificationTimer?.cancel();
          onRoomFull?.call();
          return;
        }

        // Host discovers Joiner
        if (role == 'host' && joinerPresence != null) {
          onOpponentPresenceChanged?.call(true);
          // Broadcast config immediately to ensure joiner gets grid size
          broadcastRoomConfig(
            gridSize: gridSize,
            hostName: playerName,
            hostInitial: playerInitial,
            hostColorId: playerColorId,
          );

          if (!matchStarted) {
            matchStarted = true;
            onMatchReady?.call(OnlineMatchConfig(
              gridSize: gridSize,
              hostName: playerName,
              hostInitial: playerInitial,
              joinerName: joinerPresence['name'] as String? ?? 'Player 2',
              joinerInitial: joinerPresence['initial'] as String? ?? 'B',
              hostColorId: playerColorId,
              joinerColorId:
                  joinerPresence['colorId'] as String? ?? 'coral',
            ));
          }
        }

        // Joiner discovers Host
        if (role == 'join' && hostPresence != null) {
          _joinVerificationTimer?.cancel();
          onOpponentPresenceChanged?.call(true);
          final hostGridSize = hostPresence['gridSize'] as int? ?? gridSize;
          final hostName = hostPresence['name'] as String? ?? 'Host';
          final hostInitial = hostPresence['initial'] as String? ?? 'A';
          final hostColorId = hostPresence['colorId'] as String? ?? 'blue';

          if (!matchStarted) {
            matchStarted = true;
            onMatchReady?.call(OnlineMatchConfig(
              gridSize: hostGridSize,
              hostName: hostName,
              hostInitial: hostInitial,
              joinerName: playerName,
              joinerInitial: playerInitial,
              hostColorId: hostColorId,
              joinerColorId: playerColorId,
            ));
            broadcastJoinerReady(
              joinerName: playerName,
              joinerInitial: playerInitial,
              joinerColorId: playerColorId,
            );
          }
        }
      });

      channel.onPresenceJoin((payload) {
        for (final presence in payload.newPresences) {
          final pRole = presence.payload['role'] as String?;
          if (pRole != null && pRole != role) {
            onOpponentPresenceChanged?.call(true);
            if (role == 'host') {
              broadcastRoomConfig(
                gridSize: gridSize,
                hostName: playerName,
                hostInitial: playerInitial,
                hostColorId: playerColorId,
              );
            }
            break;
          }
        }
      });

      channel.onPresenceLeave((payload) {
        for (final presence in payload.leftPresences) {
          final pRole = presence.payload['role'] as String?;
          if (pRole != null && pRole != role) {
            onOpponentPresenceChanged?.call(false);
            break;
          }
        }
      });

      // 7. Subscribe to channel
      channel.subscribe((status, error) async {
        if (error != null) {
          debugPrint('Channel subscription error: $error');
          onConnectionStatusChanged?.call('error');
          return;
        }

        if (status == RealtimeSubscribeStatus.subscribed) {
          onConnectionStatusChanged?.call('connected');

          // Track our presence in this room
          await channel.track({
            'name': playerName,
            'initial': playerInitial,
            'colorId': playerColorId,
            'role': role,
            'gridSize': gridSize,
            'online': true,
            'joinedAt': DateTime.now().toIso8601String(),
          });

          // If Host, broadcast room config periodically or on join
          if (role == 'host') {
            await broadcastRoomConfig(
              gridSize: gridSize,
              hostName: playerName,
              hostInitial: playerInitial,
              hostColorId: playerColorId,
            );
          } else {
            // Joiner starts a 6-second timeout to find host
            _joinVerificationTimer?.cancel();
            _joinVerificationTimer = Timer(const Duration(seconds: 6), () {
              if (!matchStarted) {
                onRoomNotFound?.call();
              }
            });
          }
        } else if (status == RealtimeSubscribeStatus.closed ||
            status == RealtimeSubscribeStatus.timedOut) {
          onConnectionStatusChanged?.call('disconnected');
        }
      });

      _currentChannel = channel;
    } catch (e) {
      debugPrint('Error subscribing to room: $e');
      onConnectionStatusChanged?.call('error');
    }
  }

  Future<void> broadcastMove({
    required String lineKey,
    required int player,
  }) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'move',
        payload: {
          'lineKey': lineKey,
          'player': player,
        },
      );
    } catch (e) {
      debugPrint('Failed to broadcast move: $e');
    }
  }

  Future<void> broadcastRoomConfig({
    required int gridSize,
    required String hostName,
    required String hostInitial,
    String hostColorId = 'blue',
  }) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'room_config',
        payload: {
          'gridSize': gridSize,
          'hostName': hostName,
          'hostInitial': hostInitial,
          'hostColorId': hostColorId,
        },
      );
    } catch (e) {
      debugPrint('Failed to broadcast room config: $e');
    }
  }

  Future<void> broadcastJoinerReady({
    required String joinerName,
    required String joinerInitial,
    String joinerColorId = 'coral',
  }) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'joiner_ready',
        payload: {
          'joinerName': joinerName,
          'joinerInitial': joinerInitial,
          'joinerColorId': joinerColorId,
        },
      );
    } catch (e) {
      debugPrint('Failed to broadcast joiner ready: $e');
    }
  }

  Future<void> broadcastRematchRequest() async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'rematch_request',
        payload: {'timestamp': DateTime.now().millisecondsSinceEpoch},
      );
    } catch (e) {
      debugPrint('Failed to broadcast rematch request: $e');
    }
  }

  Future<void> broadcastRematchAccept({required int gridSize}) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'rematch_accept',
        payload: {'gridSize': gridSize},
      );
    } catch (e) {
      debugPrint('Failed to broadcast rematch accept: $e');
    }
  }

  Future<void> broadcastForfeit() async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'forfeit',
        payload: {'reason': 'left'},
      );
    } catch (e) {
      debugPrint('Failed to broadcast forfeit: $e');
    }
  }

  Future<void> leaveCurrentRoom() async {
    _joinVerificationTimer?.cancel();
    _joinVerificationTimer = null;
    if (_currentChannel != null) {
      try {
        await _currentChannel!.untrack();
        await Supabase.instance.client.removeChannel(_currentChannel!);
      } catch (_) {}
      _currentChannel = null;
      _currentRoomCode = null;
    }
  }

  /// Joins the public Quick Match queue:
  /// - 0..15s: only matches players with the same [gridSize]
  /// - 15..60s: expands to any waiting player if no same-size match was found
  Future<void> findQuickMatch({
    required String playerName,
    required String playerInitial,
    required int gridSize,
    required void Function(String roomCode, OnlineRole assignedRole) onMatched,
    required VoidCallback onTimeout,
    VoidCallback? onExpandedToAnySize,
    VoidCallback? onError,
  }) async {
    await cancelQuickMatch();
    await leaveCurrentRoom();

    if (!_isInitialized) {
      final success = await initialize();
      if (!success) {
        onError?.call();
        return;
      }
    }

    try {
      final client = Supabase.instance.client;
      final myId =
          '${DateTime.now().microsecondsSinceEpoch}_${math.Random().nextInt(99999)}';
      bool matched = false;
      bool allowAnySize = false;

      final channel = client.channel(
        'lobby:quick_match',
        opts: const RealtimeChannelConfig(ack: true),
      );

      Map<String, dynamic> extractData(Map<String, dynamic> payload) {
        if (payload['payload'] is Map<String, dynamic>) {
          return payload['payload'] as Map<String, dynamic>;
        }
        return payload;
      }

      Future<void> tryPairFromPresence() async {
        if (matched) return;
        final states = channel.presenceState();
        final sameSizePeers = <String>[];
        final anySizePeers = <String>[];

        for (final state in states) {
          for (final presence in state.presences) {
            final pid = presence.payload['id'] as String?;
            final pSize = presence.payload['gridSize'] as int?;
            if (pid != null && pid != myId) {
              if (pSize == gridSize) {
                sameSizePeers.add(pid);
              }
              anySizePeers.add(pid);
            }
          }
        }

        final candidates =
            sameSizePeers.isNotEmpty ? sameSizePeers : (allowAnySize ? anySizePeers : <String>[]);
        if (candidates.isEmpty) return;

        candidates.sort();
        final peerId = candidates.first;
        // Deterministic tie-breaker: smaller ID acts as Host and initiates pairing
        if (myId.compareTo(peerId) < 0) {
          matched = true;
          final roomCode = (1000 + math.Random().nextInt(9000)).toString();
          try {
            await channel.sendBroadcastMessage(
              event: 'pair',
              payload: {
                'targetId': peerId,
                'roomCode': roomCode,
              },
            );
          } catch (_) {}
          await Future.delayed(const Duration(milliseconds: 150));
          await cancelQuickMatch();
          onMatched(roomCode, OnlineRole.host);
        }
      }

      channel.onBroadcast(
        event: 'pair',
        callback: (payload) async {
          if (matched) return;
          final data = extractData(payload);
          final targetId = data['targetId'] as String?;
          final roomCode = data['roomCode'] as String?;
          if (targetId == myId && roomCode != null) {
            matched = true;
            await cancelQuickMatch();
            onMatched(roomCode, OnlineRole.join);
          }
        },
      );

      channel.onPresenceSync((_) async {
        await tryPairFromPresence();
      });

      channel.subscribe((status, error) async {
        if (error != null) {
          debugPrint('Quick match subscription error: $error');
          if (!matched) {
            await cancelQuickMatch();
            onError?.call();
          }
          return;
        }

        if (status == RealtimeSubscribeStatus.subscribed) {
          await channel.track({
            'id': myId,
            'name': playerName,
            'initial': playerInitial,
            'gridSize': gridSize,
          });

          _quickMatchFallbackTimer?.cancel();
          _quickMatchFallbackTimer = Timer(const Duration(seconds: 15), () async {
            if (!matched) {
              allowAnySize = true;
              onExpandedToAnySize?.call();
              await tryPairFromPresence();
            }
          });

          _quickMatchTimer?.cancel();
          _quickMatchTimer = Timer(const Duration(seconds: 60), () async {
            if (!matched) {
              await cancelQuickMatch();
              onTimeout();
            }
          });
        }
      });

      _quickMatchChannel = channel;
    } catch (e) {
      debugPrint('Quick match error: $e');
      await cancelQuickMatch();
      onError?.call();
    }
  }

  Future<void> cancelQuickMatch() async {
    _quickMatchFallbackTimer?.cancel();
    _quickMatchFallbackTimer = null;
    _quickMatchTimer?.cancel();
    _quickMatchTimer = null;
    if (_quickMatchChannel != null) {
      try {
        await _quickMatchChannel!.untrack();
        await Supabase.instance.client.removeChannel(_quickMatchChannel!);
      } catch (_) {}
      _quickMatchChannel = null;
    }
  }
}
