import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  bool _isMuted = false;
  bool get isMuted => _isMuted;

  final List<AudioPlayer> _tapPool = [
    AudioPlayer(),
    AudioPlayer(),
    AudioPlayer(),
  ];
  int _poolIndex = 0;
  final AudioPlayer _player = AudioPlayer();

  // Cache pre-synthesized WAV bytes for instant zero-latency playback
  Uint8List? _lineTapWav;
  Uint8List? _timerTickWav;
  Uint8List? _emojiWav;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isMuted = prefs.getBool('sound_muted') ?? false;

    for (final p in _tapPool) {
      try {
        await p.setReleaseMode(ReleaseMode.stop);
      } catch (_) {}
    }

    try {
      await _player.setReleaseMode(ReleaseMode.stop);
    } catch (_) {}

    // Pre-cache punchy 75ms acoustic tap pop
    _lineTapWav = _generateSweepWav(
      startFreq: 680,
      endFreq: 860,
      durationMs: 75,
      exponentialDecay: true,
    );
    _timerTickWav = _generateToneWav(
      freq: 440,
      durationMs: 30,
      decay: true,
    );
    _emojiWav = _generateDoubleToneWav(
      freq1: 480,
      freq2: 740,
      durationMs: 90,
    );

    // Warm up the primary tap player so the first user tap is instantly heard
    try {
      if (_lineTapWav != null) {
        await _tapPool[0].setSource(BytesSource(_lineTapWav!));
      }
    } catch (_) {}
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

  // 1. Line Tap Sound (Punchy percussive pop with round-robin player pool + selectionClick)
  Future<void> playLineTap() async {
    HapticFeedback.selectionClick();
    if (_isMuted) return;
    _lineTapWav ??= _generateSweepWav(
      startFreq: 680,
      endFreq: 860,
      durationMs: 75,
      exponentialDecay: true,
    );
    _playTapWav(_lineTapWav!);
  }

  void _playTapWav(Uint8List wavBytes) {
    if (_isMuted) return;
    try {
      final player = _tapPool[_poolIndex];
      _poolIndex = (_poolIndex + 1) % _tapPool.length;
      player.play(BytesSource(wavBytes), mode: PlayerMode.mediaPlayer).catchError((e) {
        debugPrint('Audio tap play notice: $e');
      });
    } catch (e) {
      debugPrint('Audio tap engine notice: $e');
    }
  }

  // 2. Box Capture Sound (Ascending two-note major interval C5 -> E5 over 140ms)
  Future<void> playBoxCapture({int comboCount = 1}) async {
    HapticFeedback.mediumImpact();
    if (_isMuted) return;
    // Pitch up slightly on multi-box combos
    final pitchFactor = 1.0 + (comboCount - 1) * 0.12;
    final wav = _generateIntervalWav(
      freq1: 523.25 * pitchFactor, // C5
      freq2: 659.25 * pitchFactor, // E5
      durationMs: 140,
    );
    _playWav(wav);
  }

  // 3. Emoji Reaction Sound (Playful bubbly double-tone 480Hz -> 740Hz over 90ms)
  Future<void> playEmojiReaction() async {
    HapticFeedback.lightImpact();
    if (_isMuted) return;
    _emojiWav ??= _generateDoubleToneWav(
      freq1: 480,
      freq2: 740,
      durationMs: 90,
    );
    _playWav(_emojiWav!);
  }

  // 4. Timer Tick Sound (Soft wooden clock tick 440Hz over 25ms)
  Future<void> playTimerTick() async {
    if (_isMuted) return;
    _timerTickWav ??= _generateToneWav(
      freq: 440,
      durationMs: 25,
      decay: true,
    );
    _playWav(_timerTickWav!);
  }

  // 5. Match End Sound (Fanfare C5 - E5 - G5 - C6 over 450ms or 2-note resolution chord on tie)
  Future<void> playMatchEnd({
    required bool isTie,
    required bool player1Won,
  }) async {
    HapticFeedback.heavyImpact();
    if (_isMuted) return;

    final Uint8List wav;
    if (isTie) {
      // Balanced 2-note chord: C5 (523.25Hz) + G4 (392.0Hz)
      wav = _generateChordWav(
        freqs: [392.0, 523.25],
        durationMs: 400,
      );
    } else {
      // Celebratory 4-note arpeggio fanfare: C5 (523.25), E5 (659.25), G5 (783.99), C6 (1046.50)
      wav = _generateArpeggioWav(
        notes: [523.25, 659.25, 783.99, 1046.50],
        durationMs: 450,
      );
    }
    _playWav(wav);
  }

  void _playWav(Uint8List wavBytes) {
    if (_isMuted) return;
    try {
      _player.play(BytesSource(wavBytes), mode: PlayerMode.mediaPlayer).catchError((e) {
        debugPrint('Audio play notice: $e');
      });
    } catch (e) {
      debugPrint('Audio engine notice: $e');
    }
  }

  // --- WAV Byte Synthesis (44.1kHz 16-bit Mono PCM) ---

  static Uint8List _buildWavHeader(int dataLength, int sampleRate) {
    final buffer = ByteData(44);
    // RIFF identifier
    buffer.setUint8(0, 0x52); // 'R'
    buffer.setUint8(1, 0x49); // 'I'
    buffer.setUint8(2, 0x46); // 'F'
    buffer.setUint8(3, 0x46); // 'F'
    // File length - 8
    buffer.setUint32(4, 36 + dataLength, Endian.little);
    // WAVE identifier
    buffer.setUint8(8, 0x57);  // 'W'
    buffer.setUint8(9, 0x41);  // 'A'
    buffer.setUint8(10, 0x56); // 'V'
    buffer.setUint8(11, 0x45); // 'E'
    // 'fmt ' chunk
    buffer.setUint8(12, 0x66); // 'f'
    buffer.setUint8(13, 0x6D); // 'm'
    buffer.setUint8(14, 0x74); // 't'
    buffer.setUint8(15, 0x20); // ' '
    // Subchunk1Size (16 for PCM)
    buffer.setUint32(16, 16, Endian.little);
    // AudioFormat (1 = PCM)
    buffer.setUint16(20, 1, Endian.little);
    // NumChannels (1 = Mono)
    buffer.setUint16(22, 1, Endian.little);
    // SampleRate
    buffer.setUint32(24, sampleRate, Endian.little);
    // ByteRate (SampleRate * NumChannels * BitsPerSample/8)
    buffer.setUint32(28, sampleRate * 1 * 2, Endian.little);
    // BlockAlign (NumChannels * BitsPerSample/8)
    buffer.setUint16(32, 2, Endian.little);
    // BitsPerSample
    buffer.setUint16(34, 16, Endian.little);
    // 'data' chunk
    buffer.setUint8(36, 0x64); // 'd'
    buffer.setUint8(37, 0x61); // 'a'
    buffer.setUint8(38, 0x74); // 't'
    buffer.setUint8(39, 0x61); // 'a'
    // Subchunk2Size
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

      double envelope = 1.0;
      if (exponentialDecay) {
        envelope = math.exp(-2.8 * t);
      } else {
        envelope = 1.0 - t;
      }

      final sample = (math.sin(phase) * envelope * 28000).clamp(-32767, 32767).toInt();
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
      final sample = (math.sin(2 * math.pi * freq * (i / sampleRate)) * envelope * 26000)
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
      final sample = (math.sin(2 * math.pi * freq * (i / sampleRate)) * envelope * 28000)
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
        sampleVal = math.sin(2 * math.pi * freq1 * (i / sampleRate)) * env * 26000;
      } else {
        final t = (i - splitIndex) / (numSamples - splitIndex);
        final env = math.exp(-2.5 * t);
        sampleVal = math.sin(2 * math.pi * freq2 * (i / sampleRate)) * env * 28000;
      }
      data.setInt16(i * 2, sampleVal.clamp(-32767, 32767).toInt(), Endian.little);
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
      final sample = (math.sin(2 * math.pi * freq * (i / sampleRate)) * env * 28000)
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
      final sample = (sum / freqs.length * env * 26000).clamp(-32767, 32767).toInt();
      data.setInt16(i * 2, sample, Endian.little);
    }

    final header = _buildWavHeader(numSamples * 2, sampleRate);
    final fullWav = Uint8List(header.length + data.lengthInBytes);
    fullWav.setRange(0, header.length, header);
    fullWav.setRange(header.length, fullWav.length, data.buffer.asUint8List());
    return fullWav;
  }
}

