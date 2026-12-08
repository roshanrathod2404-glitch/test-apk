import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../models/app_types.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/security.dart';

const List<double> _kDefaultWaveformBars = [
  30,
  50,
  80,
  60,
  95,
  100,
  75,
  45,
  85,
  90,
  60,
  40,
  70,
  50,
  30,
];

/// Inline voice note player with interactive waveform seekbar and speed cycle
/// (1x / 1.5x / 2x) matching src/components/VoiceMessagePlayer.tsx.
class VoiceMessagePlayer extends StatefulWidget {
  final SharedMedia media;
  final bool isMe;

  const VoiceMessagePlayer({
    super.key,
    required this.media,
    required this.isMe,
  });

  @override
  State<VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<VoiceMessagePlayer> {
  AudioPlayer? _player;
  final List<StreamSubscription<dynamic>> _subs = [];

  bool _isPlaying = false;
  double _playbackTime = 0;
  late double _duration;
  double _playbackSpeed = 1.0;

  @override
  void initState() {
    super.initState();
    _duration = (widget.media.durationSec ?? 0).toDouble();
  }

  @override
  void didUpdateWidget(covariant VoiceMessagePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.url != widget.media.url) {
      unawaited(_stopAndReset());
    }
    if (oldWidget.media.durationSec != widget.media.durationSec &&
        _duration <= 0) {
      _duration = (widget.media.durationSec ?? 0).toDouble();
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _stopAndReset() async {
    try {
      await _player?.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isPlaying = false;
      _playbackTime = 0;
    });
  }

  AudioPlayer _ensurePlayer() {
    if (_player != null) return _player!;
    final p = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    _subs.add(
      p.onDurationChanged.listen((d) {
        final sec = d.inMilliseconds / 1000.0;
        if (sec > 0 && mounted) {
          setState(() => _duration = sec);
        }
      }),
    );
    _subs.add(
      p.onPositionChanged.listen((pos) {
        if (mounted) {
          setState(() => _playbackTime = pos.inMilliseconds / 1000.0);
        }
      }),
    );
    _subs.add(
      p.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() {
            _isPlaying = false;
            _playbackTime = 0;
          });
        }
      }),
    );
    _player = p;
    return p;
  }

  Source? _buildAudioSource(String safeUrl) {
    if (safeUrl.isEmpty) return null;
    if (safeUrl.toLowerCase().startsWith('data:audio/')) {
      final commaIdx = safeUrl.indexOf('base64,');
      if (commaIdx == -1) return null;
      try {
        final b64 =
            safeUrl.substring(commaIdx + 7).replaceAll(RegExp(r'\s+'), '');
        final Uint8List bytes = base64Decode(b64);
        return BytesSource(bytes);
      } catch (_) {
        return null;
      }
    }
    return UrlSource(safeUrl);
  }

  Future<void> _togglePlay(String safeUrl) async {
    if (safeUrl.isEmpty) return;
    sounds.playTap();
    final player = _ensurePlayer();
    if (_isPlaying) {
      await player.pause();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }

    try {
      await player.setPlaybackRate(_playbackSpeed);
      if (_playbackTime > 0 && player.state == PlayerState.paused) {
        await player.resume();
      } else {
        final src = _buildAudioSource(safeUrl);
        if (src == null) return;
        await player.play(src);
        await player.setPlaybackRate(_playbackSpeed);
      }
      if (mounted) setState(() => _isPlaying = true);
    } catch (_) {
      if (mounted) setState(() => _isPlaying = false);
    }
  }

  Future<void> _cycleSpeed() async {
    sounds.playTap();
    final next = _playbackSpeed == 1.0
        ? 1.5
        : (_playbackSpeed == 1.5 ? 2.0 : 1.0);
    setState(() => _playbackSpeed = next);
    try {
      await _player?.setPlaybackRate(next);
    } catch (_) {}
  }

  Future<void> _seekToRatio(double ratio, double safeDuration) async {
    final targetSec = ratio.clamp(0.0, 1.0) * safeDuration;
    setState(() => _playbackTime = targetSec);
    try {
      await _player?.seek(Duration(milliseconds: (targetSec * 1000).round()));
    } catch (_) {}
  }

  String _formatSec(double sec) {
    final total = sec.floor();
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s < 10 ? '0' : ''}$s';
  }

  @override
  Widget build(BuildContext context) {
    final safeAudioUrl =
        sanitizeMediaUrl(widget.media.url, MediaUrlContext.audio);
    final hasValidAudio = safeAudioUrl.isNotEmpty;
    final bars = (widget.media.waveform != null &&
            widget.media.waveform!.isNotEmpty)
        ? widget.media.waveform!
        : _kDefaultWaveformBars;

    final fallbackDur = (widget.media.durationSec ?? 0).toDouble();
    final safeDuration = math.max(1.0, _duration > 0 ? _duration : fallbackDur);
    final progressPercent =
        ((_playbackTime / safeDuration) * 100.0).clamp(0.0, 100.0);

    final speedText = _playbackSpeed == 1.5 ? '1.5x' : '${_playbackSpeed.toInt()}x';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 210),
        child: Row(
          children: [
            InkWell(
              onTap: hasValidAudio ? () => _togglePlay(safeAudioUrl) : null,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !hasValidAudio
                      ? const Color.fromRGBO(45, 35, 33, 0.60)
                      : (widget.isMe
                          ? AppColors.accentPrimary
                          : AppColors.cardElevated),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.25),
                      blurRadius: 6,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 20,
                  color: hasValidAudio
                      ? AppColors.textPrimary
                      : const Color.fromRGBO(143, 121, 114, 0.60),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final totalWidth = math.max(1.0, constraints.maxWidth);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: hasValidAudio
                            ? (details) => _seekToRatio(
                                  details.localPosition.dx / totalWidth,
                                  safeDuration,
                                )
                            : null,
                        child: Opacity(
                          opacity: hasValidAudio ? 1.0 : 0.5,
                          child: SizedBox(
                            height: 28,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: List.generate(bars.length, (idx) {
                                final barPercent = (idx / bars.length) * 100.0;
                                final isPassed = barPercent <= progressPercent;
                                final heightPx =
                                    ((bars[idx] / 100.0) * 24.0).clamp(6.0, 24.0);
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  width: 3,
                                  height: heightPx,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: isPassed
                                        ? AppColors.textPrimary
                                        : (widget.isMe
                                            ? const Color.fromRGBO(
                                                145,
                                                107,
                                                96,
                                                0.50,
                                              )
                                            : AppColors.cardElevated),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        hasValidAudio
                            ? _formatSec(
                                _playbackTime > 0
                                    ? _playbackTime
                                    : safeDuration,
                              )
                            : 'Audio unavailable',
                        style: const TextStyle(
                          fontSize: 10,
                          fontFamily: 'monospace',
                          color: AppColors.accentLight,
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.mic_none_rounded,
                            size: 11,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 2),
                          const Text(
                            'Voice',
                            style: TextStyle(
                              fontSize: 9,
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (hasValidAudio) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: _cycleSpeed,
                              borderRadius: BorderRadius.circular(4),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color.fromRGBO(0, 0, 0, 0.25),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  speedText,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
