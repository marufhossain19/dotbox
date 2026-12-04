import 'dart:io';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'settings_service.dart';

enum _SfxId {
  primaryTap,
  secondaryTap,
  iconTick,
  selectBlip,
  switchSnap,
  hintChime,
  undoBlip,
  coinToss,
  errorBuzz,
  timerTick,
  emojiPop,
  boxCapture,
  gameStart,
  matchWin,
  matchTie,
}

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  static const int _sfxCacheVersion = 2;

  bool _isMuted = false;
  bool get isMuted => _isMuted;

  bool _isPreloaded = false;
  bool get isPreloaded => _isPreloaded;

  bool _hasCachedOnDevice = false;
  bool get hasCachedOnDevice => _hasCachedOnDevice;

  final List<AudioPlayer> _tapPool = [
    AudioPlayer(),
    AudioPlayer(),
    AudioPlayer(),
  ];
  int _poolIndex = 0;

  final Map<_SfxId, AudioPlayer> _sfxPlayers = {};
  final Map<_SfxId, String> _sfxPaths = {};
  String? _lineTapPath;

  final AudioPlayer _comboPlayer = AudioPlayer();

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isMuted = prefs.getBool('sound_muted') ?? false;
    _hasCachedOnDevice =
        (prefs.getInt('sfx_cache_version') ?? 0) == _sfxCacheVersion;
  }

  /// Installs synthesized WAV SFX files to device storage (on first launch)
  /// and pre-warms low-latency AudioPlayers so taps have zero startup delay.
  Future<void> preloadAll({void Function(double progress)? onProgress}) async {
    if (_isPreloaded) {
      onProgress?.call(1.0);
      return;
    }

    final dir = await _getSfxDirectory();
    final prefs = await SharedPreferences.getInstance();
    final needsWrite =
        (prefs.getInt('sfx_cache_version') ?? 0) != _sfxCacheVersion;

    final specs = <({String file, Uint8List Function() build, _SfxId? id, bool isLineTap})>[
      (
        file: 'line_tap.wav',
        id: null,
        isLineTap: true,
        build: () => _generateSweepWav(
              startFreq: 680,
              endFreq: 860,
              durationMs: 65,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'primary_tap.wav',
        id: _SfxId.primaryTap,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 520,
              endFreq: 780,
              durationMs: 55,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'secondary_tap.wav',
        id: _SfxId.secondaryTap,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 380,
              endFreq: 300,
              durationMs: 50,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'icon_tick.wav',
        id: _SfxId.iconTick,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 900,
              endFreq: 620,
              durationMs: 32,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'select_blip.wav',
        id: _SfxId.selectBlip,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 580,
              endFreq: 720,
              durationMs: 45,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'switch_snap.wav',
        id: _SfxId.switchSnap,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 460,
              endFreq: 640,
              durationMs: 40,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'hint_chime.wav',
        id: _SfxId.hintChime,
        isLineTap: false,
        build: () => _generateIntervalWav(
              freq1: 659.25,
              freq2: 880.0,
              durationMs: 110,
            ),
      ),
      (
        file: 'undo_blip.wav',
        id: _SfxId.undoBlip,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 640,
              endFreq: 360,
              durationMs: 75,
              exponentialDecay: true,
            ),
      ),
      (
        file: 'coin_toss.wav',
        id: _SfxId.coinToss,
        isLineTap: false,
        build: () => _generateDoubleToneWav(
              freq1: 740,
              freq2: 980,
              durationMs: 100,
            ),
      ),
      (
        file: 'error_buzz.wav',
        id: _SfxId.errorBuzz,
        isLineTap: false,
        build: () => _generateSweepWav(
              startFreq: 220,
              endFreq: 160,
              durationMs: 110,
              exponentialDecay: false,
            ),
      ),
      (
        file: 'timer_tick.wav',
        id: _SfxId.timerTick,
        isLineTap: false,
        build: () => _generateToneWav(freq: 440, durationMs: 25, decay: true),
      ),
      (
        file: 'emoji_pop.wav',
        id: _SfxId.emojiPop,
        isLineTap: false,
        build: () => _generateDoubleToneWav(
              freq1: 480,
              freq2: 740,
              durationMs: 90,
            ),
      ),
      (
        file: 'box_capture.wav',
        id: _SfxId.boxCapture,
        isLineTap: false,
        build: () => _generateIntervalWav(
              freq1: 523.25,
              freq2: 659.25,
              durationMs: 140,
            ),
      ),
      (
        file: 'game_start.wav',
        id: _SfxId.gameStart,
        isLineTap: false,
        build: () => _generateArpeggioWav(
              notes: const [523.25, 659.25, 783.99],
              durationMs: 210,
            ),
      ),
      (
        file: 'match_win.wav',
        id: _SfxId.matchWin,
        isLineTap: false,
        build: () => _generateArpeggioWav(
              notes: const [523.25, 659.25, 783.99, 1046.50],
              durationMs: 450,
            ),
      ),
      (
        file: 'match_tie.wav',
        id: _SfxId.matchTie,
        isLineTap: false,
        build: () => _generateChordWav(
              freqs: const [392.0, 523.25],
              durationMs: 400,
            ),
      ),
    ];

    final total = specs.length;
    for (int i = 0; i < total; i++) {
      final spec = specs[i];
      final filePath = '${dir.path}${Platform.pathSeparator}${spec.file}';
      final file = File(filePath);

      if (needsWrite || !await file.exists()) {
        try {
          await file.writeAsBytes(spec.build(), flush: true);
        } catch (e) {
          debugPrint('SFX write notice (${spec.file}): $e');
        }
      }

      if (spec.isLineTap) {
        _lineTapPath = filePath;
        for (final p in _tapPool) {
          await _warmPlayer(p, filePath, lowLatency: true);
        }
      } else if (spec.id != null) {
        final player = AudioPlayer();
        final isLong = spec.id == _SfxId.matchWin || spec.id == _SfxId.matchTie;
        await _warmPlayer(player, filePath, lowLatency: !isLong);
        _sfxPlayers[spec.id!] = player;
        _sfxPaths[spec.id!] = filePath;
      }

      onProgress?.call((i + 1) / total);
    }

    try {
      await _comboPlayer.setReleaseMode(ReleaseMode.stop);
    } catch (_) {}

    await prefs.setInt('sfx_cache_version', _sfxCacheVersion);
    _hasCachedOnDevice = true;
    _isPreloaded = true;
  }

  Future<Directory> _getSfxDirectory() async {
    try {
      final base = await getApplicationSupportDirectory();
      final sfxDir = Directory('${base.path}${Platform.pathSeparator}dotbox_sfx');
      if (!await sfxDir.exists()) {
        await sfxDir.create(recursive: true);
      }
      return sfxDir;
    } catch (_) {
      final sfxDir = Directory(
          '${Directory.systemTemp.path}${Platform.pathSeparator}dotbox_sfx');
      if (!await sfxDir.exists()) {
        await sfxDir.create(recursive: true);
      }
      return sfxDir;
    }
  }

  Future<void> _warmPlayer(
    AudioPlayer player,
    String filePath, {
    required bool lowLatency,
  }) async {
    try {
      await player.setPlayerMode(
        lowLatency ? PlayerMode.lowLatency : PlayerMode.mediaPlayer,
      );
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(DeviceFileSource(filePath));
    } catch (e) {
      debugPrint('Audio warm notice: $e');
    }
  }

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sound_muted', _isMuted);
  }

  Future<void> setMute(bool muted) async {
    _isMuted = muted;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sound_muted', _isMuted);
  }

  // --- UI Interaction Sounds ---

  void playPrimaryTap() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _playCached(_SfxId.primaryTap);
  }

  void playSecondaryTap() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _playCached(_SfxId.secondaryTap);
  }

  void playIconTick() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _playCached(_SfxId.iconTick);
  }

  void playSelectBlip() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _playCached(_SfxId.selectBlip);
  }

  void playSwitchSnap() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _playCached(_SfxId.switchSnap);
  }

  void playHintChime() {
    _playCached(_SfxId.hintChime);
  }

  void playUndoBlip() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _playCached(_SfxId.undoBlip);
  }

  void playCoinToss() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _playCached(_SfxId.coinToss);
  }

  void playErrorBuzz() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.heavyImpact();
    }
    _playCached(_SfxId.errorBuzz);
  }

  void playGameStart() {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    _playCached(_SfxId.gameStart);
  }

  // --- Gameplay Sounds ---

  Future<void> playLineTap() async {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    if (_isMuted) return;
    final path = _lineTapPath;
    if (path != null) {
      try {
        final player = _tapPool[_poolIndex];
        _poolIndex = (_poolIndex + 1) % _tapPool.length;
        await player.stop();
        await player.play(DeviceFileSource(path));
      } catch (e) {
        debugPrint('Audio tap play notice: $e');
      }
    }
  }

  Future<void> playBoxCapture({int comboCount = 1}) async {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (_isMuted) return;
    if (comboCount <= 1) {
      _playCached(_SfxId.boxCapture);
    } else {
      final pitchFactor = 1.0 + (comboCount - 1) * 0.12;
      final wav = _generateIntervalWav(
        freq1: 523.25 * pitchFactor,
        freq2: 659.25 * pitchFactor,
        durationMs: 140,
      );
      try {
        await _comboPlayer.play(BytesSource(wav));
      } catch (e) {
        debugPrint('Audio combo notice: $e');
      }
    }
  }

  Future<void> playEmojiReaction() async {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    _playCached(_SfxId.emojiPop);
  }

  Future<void> playTimerTick() async {
    _playCached(_SfxId.timerTick);
  }

  Future<void> playMatchEnd({
    required bool isTie,
    required bool player1Won,
  }) async {
    if (SettingsService().hapticsEnabled) {
      HapticFeedback.heavyImpact();
    }
    _playCached(isTie ? _SfxId.matchTie : _SfxId.matchWin);
  }

  void _playCached(_SfxId id) {
    if (_isMuted) return;
    final player = _sfxPlayers[id];
    final path = _sfxPaths[id];
    if (player == null || path == null) return;
    try {
      player.stop().then((_) => player.play(DeviceFileSource(path))).catchError(
        (e) {
          debugPrint('Audio play notice ($id): $e');
        },
      );
    } catch (e) {
      debugPrint('Audio engine notice ($id): $e');
    }
  }

  // --- WAV Byte Synthesis (44.1kHz 16-bit Mono PCM) ---

  static Uint8List _buildWavHeader(int dataLength, int sampleRate) {
    final buffer = ByteData(44);
    buffer.setUint8(0, 0x52); // 'R'
    buffer.setUint8(1, 0x49); // 'I'
    buffer.setUint8(2, 0x46); // 'F'
    buffer.setUint8(3, 0x46); // 'F'
    buffer.setUint32(4, 36 + dataLength, Endian.little);
    buffer.setUint8(8, 0x57); // 'W'
    buffer.setUint8(9, 0x41); // 'A'
    buffer.setUint8(10, 0x56); // 'V'
    buffer.setUint8(11, 0x45); // 'E'
    buffer.setUint8(12, 0x66); // 'f'
    buffer.setUint8(13, 0x6D); // 'm'
    buffer.setUint8(14, 0x74); // 't'
    buffer.setUint8(15, 0x20); // ' '
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little);
    buffer.setUint16(22, 1, Endian.little);
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    buffer.setUint8(36, 0x64); // 'd'
    buffer.setUint8(37, 0x61); // 'a'
    buffer.setUint8(38, 0x74); // 't'
    buffer.setUint8(39, 0x61); // 'a'
    buffer.setUint32(40, dataLength, Endian.little);
    return buffer.buffer.asUint8List();
  }

  static Uint8List _generateSweepWav({
    required double startFreq,
    required double endFreq,
    required int durationMs,
    bool exponentialDecay = false,
  }) {
    const sampleRate = 44100;
    final numSamples = (sampleRate * (durationMs / 1000.0)).round();
    final data = ByteData(numSamples * 2);

    double phase = 0.0;
    for (int i = 0; i < numSamples; i++) {
      final t = i / numSamples;
      final currentFreq = startFreq + (endFreq - startFreq) * t;
      phase += 2 * math.pi * currentFreq / sampleRate;
      final envelope = exponentialDecay ? math.exp(-2.8 * t) : (1.0 - t);
      final sample =
          (math.sin(phase) * envelope * 28000).clamp(-32767, 32767).toInt();
      data.setInt16(i * 2, sample, Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }

  static Uint8List _generateToneWav({
    required double freq,
    required int durationMs,
    bool decay = true,
  }) {
    const sampleRate = 44100;
    final numSamples = (sampleRate * (durationMs / 1000.0)).round();
    final data = ByteData(numSamples * 2);

    for (int i = 0; i < numSamples; i++) {
      final t = i / numSamples;
      final envelope = decay ? math.exp(-6.0 * t) : 1.0;
      final sample =
          (math.sin(2 * math.pi * freq * (i / sampleRate)) * envelope * 26000)
              .clamp(-32767, 32767)
              .toInt();
      data.setInt16(i * 2, sample, Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }

  static Uint8List _generateDoubleToneWav({
    required double freq1,
    required double freq2,
    required int durationMs,
  }) {
    const sampleRate = 44100;
    final numSamples = (sampleRate * (durationMs / 1000.0)).round();
    final halfSamples = numSamples ~/ 2;
    final data = ByteData(numSamples * 2);

    for (int i = 0; i < numSamples; i++) {
      final isFirst = i < halfSamples;
      final freq = isFirst ? freq1 : freq2;
      final localT = (i % halfSamples) / halfSamples;
      final envelope = math.sin(math.pi * localT);
      final sample =
          (math.sin(2 * math.pi * freq * (i / sampleRate)) * envelope * 28000)
              .clamp(-32767, 32767)
              .toInt();
      data.setInt16(i * 2, sample, Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }

  static Uint8List _generateIntervalWav({
    required double freq1,
    required double freq2,
    required int durationMs,
  }) {
    const sampleRate = 44100;
    final numSamples = (sampleRate * (durationMs / 1000.0)).round();
    final splitIndex = (numSamples * 0.45).round();
    final data = ByteData(numSamples * 2);

    for (int i = 0; i < numSamples; i++) {
      final double sampleVal;
      if (i < splitIndex) {
        final t = i / splitIndex;
        final env = math.sin(math.pi * t);
        sampleVal =
            math.sin(2 * math.pi * freq1 * (i / sampleRate)) * env * 26000;
      } else {
        final t = (i - splitIndex) / (numSamples - splitIndex);
        final env = math.exp(-2.5 * t);
        sampleVal =
            math.sin(2 * math.pi * freq2 * (i / sampleRate)) * env * 28000;
      }
      data.setInt16(
          i * 2, sampleVal.clamp(-32767, 32767).toInt(), Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }

  static Uint8List _generateArpeggioWav({
    required List<double> notes,
    required int durationMs,
  }) {
    const sampleRate = 44100;
    final numSamples = (sampleRate * (durationMs / 1000.0)).round();
    final segmentSamples = numSamples ~/ notes.length;
    final data = ByteData(numSamples * 2);

    for (int i = 0; i < numSamples; i++) {
      final noteIndex = (i ~/ segmentSamples).clamp(0, notes.length - 1);
      final freq = notes[noteIndex];
      final isLast = noteIndex == notes.length - 1;
      final localSample = i - (noteIndex * segmentSamples);
      final localT = isLast
          ? localSample / (numSamples - (noteIndex * segmentSamples))
          : localSample / segmentSamples;

      final env = isLast ? math.exp(-1.8 * localT) : (1.0 - localT * 0.3);
      final sample =
          (math.sin(2 * math.pi * freq * (i / sampleRate)) * env * 28000)
              .clamp(-32767, 32767)
              .toInt();
      data.setInt16(i * 2, sample, Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }

  static Uint8List _generateChordWav({
    required List<double> freqs,
    required int durationMs,
  }) {
    const sampleRate = 44100;
    final numSamples = (sampleRate * (durationMs / 1000.0)).round();
    final data = ByteData(numSamples * 2);

    for (int i = 0; i < numSamples; i++) {
      final t = i / numSamples;
      final env = math.exp(-2.2 * t);
      double sum = 0.0;
      for (final f in freqs) {
        sum += math.sin(2 * math.pi * f * (i / sampleRate));
      }
      final sample =
          (sum / freqs.length * env * 26000).clamp(-32767, 32767).toInt();
      data.setInt16(i * 2, sample, Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }
}
