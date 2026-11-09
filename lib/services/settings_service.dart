import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'sound_service.dart';

class SettingsService extends ChangeNotifier {
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  String _p1Name = 'Player 1';
  String _p2Name = 'Player 2';
  String _p1Initial = 'A';
  String _p2Initial = 'B';
  int _turnTimerSeconds = 0; // 0 = Off, 15, 30
  bool _hasCompletedOnboarding = false;
  bool _isDarkMode = false;

  String get p1Name => _p1Name.trim().isEmpty ? 'Player 1' : _p1Name.trim();
  String get p2Name => _p2Name.trim().isEmpty ? 'Player 2' : _p2Name.trim();
  String get p1Initial => _p1Initial.trim().isEmpty ? 'A' : _p1Initial.trim().toUpperCase();
  String get p2Initial => _p2Initial.trim().isEmpty ? 'B' : _p2Initial.trim().toUpperCase();
  int get turnTimerSeconds => _turnTimerSeconds;
  bool get isSoundMuted => SoundService().isMuted;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get isDarkMode => _isDarkMode;

  bool get hasInitialCollision => p1Initial == p2Initial;

  String resolvedInitial(int player) {
    if (hasInitialCollision) {
      return player == 1 ? 'P1' : 'P2';
    }
    return player == 1 ? p1Initial : p2Initial;
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _p1Name = prefs.getString('p1_name') ?? 'Player 1';
    _p2Name = prefs.getString('p2_name') ?? 'Player 2';
    _p1Initial = prefs.getString('p1_initial') ?? 'A';
    _p2Initial = prefs.getString('p2_initial') ?? 'B';
    _turnTimerSeconds = prefs.getInt('turn_timer_sec') ?? 0;
    _hasCompletedOnboarding = prefs.getBool('has_completed_onboarding') ?? false;
    _isDarkMode = prefs.getBool('is_dark_mode') ?? false;
    notifyListeners();
  }

  Future<void> setDarkMode(bool isDark) async {
    _isDarkMode = isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', _isDarkMode);
    notifyListeners();
  }

  Future<void> toggleDarkMode() async {
    await setDarkMode(!_isDarkMode);
  }

  Future<void> completeOnboarding(String name) async {
    final cleanName = name.trim().isEmpty ? 'Player 1' : name.trim();
    _p1Name = cleanName;
    _p1Initial = cleanName.isNotEmpty ? cleanName[0].toUpperCase() : 'A';
    _hasCompletedOnboarding = true;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('p1_name', _p1Name);
    await prefs.setString('p1_initial', _p1Initial);
    await prefs.setBool('has_completed_onboarding', true);
    notifyListeners();
  }

  Future<void> setPlayer1Profile(String name, String initial) async {
    _p1Name = name.trim().isEmpty ? 'Player 1' : name.trim();
    final cleanInit = initial.trim().toUpperCase();
    _p1Initial = cleanInit.isEmpty ? 'A' : cleanInit[0];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('p1_name', _p1Name);
    await prefs.setString('p1_initial', _p1Initial);
    notifyListeners();
  }

  Future<void> setPlayer2Profile(String name, String initial) async {
    _p2Name = name.trim().isEmpty ? 'Player 2' : name.trim();
    final cleanInit = initial.trim().toUpperCase();
    _p2Initial = cleanInit.isEmpty ? 'B' : cleanInit[0];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('p2_name', _p2Name);
    await prefs.setString('p2_initial', _p2Initial);
    notifyListeners();
  }

  Future<void> setTurnTimerSeconds(int seconds) async {
    _turnTimerSeconds = seconds;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('turn_timer_sec', _turnTimerSeconds);
    notifyListeners();
  }

  Future<void> toggleSound() async {
    await SoundService().toggleMute();
    notifyListeners();
  }
}
