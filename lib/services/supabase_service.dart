import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OnlineMatchConfig {
  final int gridSize;
  final String hostName;
  final String hostInitial;
  final String joinerName;
  final String joinerInitial;

  const OnlineMatchConfig({
    required this.gridSize,
    required this.hostName,
    required this.hostInitial,
    required this.joinerName,
    required this.joinerInitial,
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
            ));
            // Acknowledge to Host
            broadcastJoinerReady(
              joinerName: playerName,
              joinerInitial: playerInitial,
            );
          }
        }
      });

      // 3. Listen for joiner acknowledgment
      channel.onBroadcast(event: 'joiner_ready', callback: (payload) {
        final data = extractData(payload);
        final joinerName = data['joinerName'] as String? ?? 'Player 2';
        final joinerInitial = data['joinerInitial'] as String? ?? 'B';

        if (role == 'host' && !matchStarted) {
          matchStarted = true;
          onMatchReady?.call(OnlineMatchConfig(
            gridSize: gridSize,
            hostName: playerName,
            hostInitial: playerInitial,
            joinerName: joinerName,
            joinerInitial: joinerInitial,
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
          );

          if (!matchStarted) {
            matchStarted = true;
            onMatchReady?.call(OnlineMatchConfig(
              gridSize: gridSize,
              hostName: playerName,
              hostInitial: playerInitial,
              joinerName: joinerPresence['name'] as String? ?? 'Player 2',
              joinerInitial: joinerPresence['initial'] as String? ?? 'B',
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

          if (!matchStarted) {
            matchStarted = true;
            onMatchReady?.call(OnlineMatchConfig(
              gridSize: hostGridSize,
              hostName: hostName,
              hostInitial: hostInitial,
              joinerName: playerName,
              joinerInitial: playerInitial,
            ));
            broadcastJoinerReady(
              joinerName: playerName,
              joinerInitial: playerInitial,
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
  }) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'room_config',
        payload: {
          'gridSize': gridSize,
          'hostName': hostName,
          'hostInitial': hostInitial,
        },
      );
    } catch (e) {
      debugPrint('Failed to broadcast room config: $e');
    }
  }

  Future<void> broadcastJoinerReady({
    required String joinerName,
    required String joinerInitial,
  }) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'joiner_ready',
        payload: {
          'joinerName': joinerName,
          'joinerInitial': joinerInitial,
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
}
