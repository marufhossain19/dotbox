import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_models.dart';
import 'sound_service.dart';

class SettingsService extends ChangeNotifier {
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  String _p1Name = 'Player 1';
  String _p2Name = 'Player 2';
  String _p1Initial = 'A';
  String _p2Initial = 'B';
  String _p1ColorId = 'blue';
  String _p2ColorId = 'coral';
  int _turnTimerSeconds = 0; // 0 = Off, 15, 30
  bool _hasCompletedOnboarding = false;
  ThemeMode _themeMode = ThemeMode.dark;
  bool _hapticsEnabled = true;
  AiDifficulty _defaultDifficulty = AiDifficulty.tactical;
  int _defaultBoardSize = 3;

  String get p1Name => _p1Name.trim().isEmpty ? 'Player 1' : _p1Name.trim();
  String get p2Name => _p2Name.trim().isEmpty ? 'Player 2' : _p2Name.trim();
  String get p1Initial => _p1Initial.trim().isEmpty ? 'A' : _p1Initial.trim().toUpperCase();
  String get p2Initial => _p2Initial.trim().isEmpty ? 'B' : _p2Initial.trim().toUpperCase();
  String get p1ColorId => _p1ColorId;
  String get p2ColorId => _p2ColorId;
  int get turnTimerSeconds => _turnTimerSeconds;
  bool get isSoundMuted => SoundService().isMuted;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  ThemeMode get themeMode => _themeMode;
  bool get hapticsEnabled => _hapticsEnabled;
  AiDifficulty get defaultDifficulty => _defaultDifficulty;
  int get defaultBoardSize => _defaultBoardSize;

  bool get isDarkMode {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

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
    _p1ColorId = prefs.getString('p1_color_id') ?? 'blue';
    _p2ColorId = prefs.getString('p2_color_id') ?? 'coral';
    _turnTimerSeconds = prefs.getInt('turn_timer_sec') ?? 0;
    _hasCompletedOnboarding = prefs.getBool('has_completed_onboarding') ?? false;
    _hapticsEnabled = prefs.getBool('haptics_enabled') ?? true;

    final diffIdx = prefs.getInt('default_difficulty');
    if (diffIdx != null && diffIdx >= 0 && diffIdx < AiDifficulty.values.length) {
      _defaultDifficulty = AiDifficulty.values[diffIdx];
    }

    final boardSize = prefs.getInt('default_board_size');
    if (boardSize != null && (boardSize == 3 || boardSize == 4 || boardSize == 5)) {
      _defaultBoardSize = boardSize;
    }

    final savedThemeMode = prefs.getString('theme_mode');
    if (savedThemeMode == 'light') {
      _themeMode = ThemeMode.light;
    } else if (savedThemeMode == 'system') {
      _themeMode = ThemeMode.system;
    } else if (savedThemeMode == 'dark') {
      _themeMode = ThemeMode.dark;
    } else {
      // Default is Dark (true black)
      _themeMode = ThemeMode.dark;
    }
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    final value = mode == ThemeMode.light
        ? 'light'
        : (mode == ThemeMode.system ? 'system' : 'dark');
    await prefs.setString('theme_mode', value);
    notifyListeners();
  }

  Future<void> setDarkMode(bool isDark) async {
    await setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> toggleDarkMode() async {
    await setThemeMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('haptics_enabled', _hapticsEnabled);
    notifyListeners();
  }

  Future<void> setDefaultDifficulty(AiDifficulty difficulty) async {
    _defaultDifficulty = difficulty;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_difficulty', difficulty.index);
    notifyListeners();
  }

  Future<void> setDefaultBoardSize(int size) async {
    _defaultBoardSize = size;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('default_board_size', size);
    notifyListeners();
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

  Future<void> setPlayer1Color(String colorId) async {
    _p1ColorId = colorId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('p1_color_id', _p1ColorId);
    notifyListeners();
  }

  Future<void> setPlayer2Color(String colorId) async {
    _p2ColorId = colorId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('p2_color_id', _p2ColorId);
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
