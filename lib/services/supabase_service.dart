import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  // Production-embedded credentials
  static const String _defaultUrl = 'https://ddpizzukpfvmpzqgncxq.supabase.co';
  static const String _defaultAnonKey = 'sb_publishable__7iR0RAnn4tg85ihcv2xJw_XH_XYBLm';

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  RealtimeChannel? _currentChannel;
  String? _currentRoomCode;
  String? get currentRoomCode => _currentRoomCode;

  Function(String lineKey, int player)? onRemoteMove;
  Function(int gridSize)? onRemoteRestart;
  Function(bool isOnline)? onOpponentPresenceChanged;
  Function(String status)? onConnectionStatusChanged;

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
    required String role, // 'host' or 'join'
  }) async {
    await leaveCurrentRoom();
    _currentRoomCode = roomCode;

    if (!_isInitialized) {
      final success = await initialize();
      if (!success) return;
    }

    try {
      final client = Supabase.instance.client;
      final channelName = 'room:$roomCode';
      final channel = client.channel(channelName);

      // Listen for moves
      channel.onBroadcast(event: 'move', callback: (payload) {
        final lineKey = payload['lineKey'] as String?;
        final player = payload['player'] as int? ?? 1;
        if (lineKey != null) {
          onRemoteMove?.call(lineKey, player);
        }
      });

      // Listen for game restarts
      channel.onBroadcast(event: 'restart', callback: (payload) {
        final size = payload['gridSize'] as int? ?? 3;
        onRemoteRestart?.call(size);
      });

      // Presence tracking for opponent connection & offline detection
      channel.onPresenceSync((_) {
        final presenceStates = channel.presenceState();
        bool foundOpponent = false;
        for (final state in presenceStates) {
          for (final presence in state.presences) {
            final pRole = presence.payload['role'] as String?;
            if (pRole != null && pRole != role) {
              foundOpponent = true;
              break;
            }
          }
          if (foundOpponent) break;
        }
        onOpponentPresenceChanged?.call(foundOpponent);
      });

      channel.onPresenceJoin((payload) {
        for (final presence in payload.newPresences) {
          final pRole = presence.payload['role'] as String?;
          if (pRole != null && pRole != role) {
            onOpponentPresenceChanged?.call(true);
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

      channel.subscribe((status, error) async {
        if (error != null) {
          debugPrint('Channel error: $error');
          onConnectionStatusChanged?.call('error');
        }
        if (status == RealtimeSubscribeStatus.subscribed) {
          onConnectionStatusChanged?.call('connected');
          // Track our own presence in the room
          await channel.track({
            'name': playerName,
            'role': role,
            'online': true,
            'joinedAt': DateTime.now().toIso8601String(),
          });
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
    required String p1Name,
    required String p2Name,
    required String p1Initial,
    required String p2Initial,
  }) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'move',
        payload: {
          'lineKey': lineKey,
          'player': player,
          'p1Name': p1Name,
          'p2Name': p2Name,
          'p1Initial': p1Initial,
          'p2Initial': p2Initial,
        },
      );
    } catch (e) {
      debugPrint('Failed to broadcast move: $e');
    }
  }

  Future<void> broadcastRestart({required int gridSize}) async {
    if (_currentChannel == null) return;
    try {
      await _currentChannel!.sendBroadcastMessage(
        event: 'restart',
        payload: {
          'gridSize': gridSize,
        },
      );
    } catch (e) {
      debugPrint('Failed to broadcast restart: $e');
    }
  }

  Future<void> leaveCurrentRoom() async {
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
