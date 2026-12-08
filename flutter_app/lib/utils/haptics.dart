import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Subtle native tactile haptics & synthesized warm tone feedback matching src/utils/haptics.ts.
class SoundEffects {
  SoundEffects._();

  static final SoundEffects instance = SoundEffects._();

  AudioPlayer? _player;

  AudioPlayer? _ensurePlayer() {
    if (_player != null) return _player;
    try {
      _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    } catch (_) {
      _player = null;
    }
    return _player;
  }

  Future<void> playTap() async {
    try {
      await HapticFeedback.selectionClick();
      await _playToneBytes(_synthesizeSweepWav(
        startHz: 600,
        endHz: 300,
        durationMs: 45,
        peakGain: 0.04,
      ));
    } catch (_) {
      // Ignore audio failure
    }
  }

  Future<void> playSend() async {
    try {
      await HapticFeedback.lightImpact();
      await _playToneBytes(_synthesizeSweepWav(
        startHz: 440,
        endHz: 880,
        durationMs: 95,
        peakGain: 0.06,
      ));
    } catch (_) {
      // Ignore audio failure
    }
  }

  Future<void> playChime() async {
    try {
      await HapticFeedback.mediumImpact();
      await _playToneBytes(_synthesizeChimeWav(
        frequencies: const [523.25, 659.25, 783.99],
        stepOffsetMs: 80,
        noteDurationMs: 360,
        peakGain: 0.05,
      ));
    } catch (_) {
      // Ignore audio failure
    }
  }

  Future<void> playStar() async {
    try {
      await HapticFeedback.lightImpact();
      await _playToneBytes(_synthesizeSweepWav(
        startHz: 800,
        endHz: 1200,
        durationMs: 120,
        peakGain: 0.05,
        triangle: true,
      ));
    } catch (_) {
      // Ignore audio failure
    }
  }

  Future<void> _playToneBytes(Uint8List wavBytes) async {
    try {
      final player = _ensurePlayer();
      if (player == null) return;
      await player.play(BytesSource(wavBytes), volume: 1.0);
    } catch (_) {
      // Audio playback non-fatal in headless or muted environments
    }
  }

  Uint8List _synthesizeSweepWav({
    required double startHz,
    required double endHz,
    required int durationMs,
    required double peakGain,
    bool triangle = false,
  }) {
    const sampleRate = 22050;
    final totalSamples = (sampleRate * durationMs / 1000).round();
    final samples = Int16List(totalSamples);
    double phase = 0;

    for (var i = 0; i < totalSamples; i++) {
      final t = i / totalSamples;
      final freq = startHz * math.pow(endHz / startHz, t);
      phase += 2 * math.pi * freq / sampleRate;
      final env = peakGain * math.pow(0.025, t);
      final raw = triangle
          ? (2 / math.pi) * math.asin(math.sin(phase))
          : math.sin(phase);
      samples[i] = (raw * env * 32767).clamp(-32767, 32767).toInt();
    }

    return _encodePcm16Wav(samples, sampleRate);
  }

  Uint8List _synthesizeChimeWav({
    required List<double> frequencies,
    required int stepOffsetMs,
    required int noteDurationMs,
    required double peakGain,
  }) {
    const sampleRate = 22050;
    final totalMs = ((frequencies.length - 1) * stepOffsetMs) + noteDurationMs;
    final totalSamples = (sampleRate * totalMs / 1000).round();
    final mix = Float64List(totalSamples);

    for (var idx = 0; idx < frequencies.length; idx++) {
      final freq = frequencies[idx];
      final startSample = (sampleRate * idx * stepOffsetMs / 1000).round();
      final noteSamples = (sampleRate * noteDurationMs / 1000).round();

      for (var n = 0; n < noteSamples; n++) {
        final pos = startSample + n;
        if (pos >= totalSamples) break;
        final t = n / noteSamples;
        final env = peakGain * math.pow(0.02, t);
        mix[pos] += math.sin(2 * math.pi * freq * n / sampleRate) * env;
      }
    }

    final pcm = Int16List(totalSamples);
    for (var i = 0; i < totalSamples; i++) {
      pcm[i] = (mix[i] * 32767).clamp(-32767, 32767).toInt();
    }
    return _encodePcm16Wav(pcm, sampleRate);
  }

  Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final buffer = ByteData(44 + dataSize);

    void writeAscii(int offset, String str) {
      for (var i = 0; i < str.length; i++) {
        buffer.setUint8(offset + i, str.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // PCM header size
    buffer.setUint16(20, 1, Endian.little); // PCM format
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    buffer.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      buffer.setInt16(44 + i * 2, samples[i], Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}

final sounds = SoundEffects.instance;
