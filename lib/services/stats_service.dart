import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_models.dart';

class StatsService extends ChangeNotifier {
  static final StatsService _instance = StatsService._internal();
  factory StatsService() => _instance;
  StatsService._internal();

  int _gamesPlayed = 0;
  int _wins = 0;
  int _losses = 0;
  int _draws = 0;
  int _totalBoxesCaptured = 0;
  int _currentStreak = 0;
  int _bestStreak = 0;

  int _casualPlayed = 0;
  int _casualWins = 0;
  int _tacticalPlayed = 0;
  int _tacticalWins = 0;
  int _masterPlayed = 0;
  int _masterWins = 0;

  int get gamesPlayed => _gamesPlayed;
  int get wins => _wins;
  int get losses => _losses;
  int get draws => _draws;
  int get totalBoxesCaptured => _totalBoxesCaptured;
  int get currentStreak => _currentStreak;
  int get bestStreak => _bestStreak;

  int get casualPlayed => _casualPlayed;
  int get casualWins => _casualWins;
  int get tacticalPlayed => _tacticalPlayed;
  int get tacticalWins => _tacticalWins;
  int get masterPlayed => _masterPlayed;
  int get masterWins => _masterWins;

  int get winRatePercent {
    if (_gamesPlayed == 0) return 0;
    return ((_wins / _gamesPlayed) * 100).round();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _gamesPlayed = prefs.getInt('stats_games_played') ?? 0;
    _wins = prefs.getInt('stats_wins') ?? 0;
    _losses = prefs.getInt('stats_losses') ?? 0;
    _draws = prefs.getInt('stats_draws') ?? 0;
    _totalBoxesCaptured = prefs.getInt('stats_boxes_captured') ?? 0;
    _currentStreak = prefs.getInt('stats_current_streak') ?? 0;
    _bestStreak = prefs.getInt('stats_best_streak') ?? 0;

    _casualPlayed = prefs.getInt('stats_casual_played') ?? 0;
    _casualWins = prefs.getInt('stats_casual_wins') ?? 0;
    _tacticalPlayed = prefs.getInt('stats_tactical_played') ?? 0;
    _tacticalWins = prefs.getInt('stats_tactical_wins') ?? 0;
    _masterPlayed = prefs.getInt('stats_master_played') ?? 0;
    _masterWins = prefs.getInt('stats_master_wins') ?? 0;
    notifyListeners();
  }

  Future<void> recordMatch({
    required GameMode mode,
    AiDifficulty? difficulty,
    required int p1Score,
    required int p2Score,
    bool isLocalP1 = true,
  }) async {
    final myScore = isLocalP1 ? p1Score : p2Score;
    final oppScore = isLocalP1 ? p2Score : p1Score;

    _gamesPlayed++;
    _totalBoxesCaptured += myScore;

    final isDraw = myScore == oppScore;
    final didWin = myScore > oppScore;

    if (isDraw) {
      _draws++;
    } else if (didWin) {
      _wins++;
      _currentStreak++;
      if (_currentStreak > _bestStreak) {
        _bestStreak = _currentStreak;
      }
    } else {
      _losses++;
      _currentStreak = 0;
    }

    if (mode == GameMode.ai && difficulty != null) {
      switch (difficulty) {
        case AiDifficulty.casual:
          _casualPlayed++;
          if (didWin) _casualWins++;
        case AiDifficulty.tactical:
          _tacticalPlayed++;
          if (didWin) _tacticalWins++;
        case AiDifficulty.master:
          _masterPlayed++;
          if (didWin) _masterWins++;
      }
    }

    await _persist();
    notifyListeners();
  }

  Future<void> resetStats() async {
    _gamesPlayed = 0;
    _wins = 0;
    _losses = 0;
    _draws = 0;
    _totalBoxesCaptured = 0;
    _currentStreak = 0;
    _bestStreak = 0;
    _casualPlayed = 0;
    _casualWins = 0;
    _tacticalPlayed = 0;
    _tacticalWins = 0;
    _masterPlayed = 0;
    _masterWins = 0;

    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('stats_games_played', _gamesPlayed);
    await prefs.setInt('stats_wins', _wins);
    await prefs.setInt('stats_losses', _losses);
    await prefs.setInt('stats_draws', _draws);
    await prefs.setInt('stats_boxes_captured', _totalBoxesCaptured);
    await prefs.setInt('stats_current_streak', _currentStreak);
    await prefs.setInt('stats_best_streak', _bestStreak);

    await prefs.setInt('stats_casual_played', _casualPlayed);
    await prefs.setInt('stats_casual_wins', _casualWins);
    await prefs.setInt('stats_tactical_played', _tacticalPlayed);
    await prefs.setInt('stats_tactical_wins', _tacticalWins);
    await prefs.setInt('stats_master_played', _masterPlayed);
    await prefs.setInt('stats_master_wins', _masterWins);
  }
}
