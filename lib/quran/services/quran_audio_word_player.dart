import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../models/quran_models.dart';
import 'quran_audio_cache_manager.dart';
import 'quran_audio_helpers.dart';

/// Handles individual tapped-word pronunciation playback & local caching.
class QuranWordAudioPlayer {
  final QuranAudioCacheManager cache;
  final VoidCallback onChanged;
  final Future<void> Function() onEnsureMainPaused;
  final void Function(String message) onError;

  AudioPlayer? _wordPlayer;
  StreamSubscription<void>? _wordCompleteSub;
  ({int surah, int ayah, int wordIndex})? _speakingWord;
  bool _isWordLoading = false;

  QuranWordAudioPlayer({
    required this.cache,
    required this.onChanged,
    required this.onEnsureMainPaused,
    required this.onError,
  });

  ({int surah, int ayah, int wordIndex})? get speakingWord => _speakingWord;
  bool get isWordLoading => _isWordLoading;

  static AudioContext buildPlaybackAudioContext() => AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: true,
          contentType: AndroidContentType.speech,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
        ),
      );

  Future<void> ensureInitialized() async {
    if (_wordPlayer != null) return;
    _wordPlayer = AudioPlayer();
    await _wordPlayer!.setAudioContext(buildPlaybackAudioContext());
    _wordCompleteSub = _wordPlayer!.onPlayerComplete.listen((_) {
      _speakingWord = null;
      _isWordLoading = false;
      onChanged();
    });
  }

  Future<bool> playWord({
    required int surah,
    required int ayah,
    required int wordIndex,
    required bool isTajweed,
  }) async {
    final spokenPos = QuranWordTokenHelper.toSpokenWordPosition1Based(
      surah,
      ayah,
      wordIndex,
      isTajweed: isTajweed,
    );
    if (spokenPos == null) return false;

    await ensureInitialized();
    await onEnsureMainPaused();

    _speakingWord = (surah: surah, ayah: ayah, wordIndex: wordIndex);
    _isWordLoading = true;
    onChanged();

    try {
      final localFile = await cache.localWordFile(surah, ayah, spokenPos);
      final cached = await cache.ensureDownloadedFile(
        url: QuranReciter.wordAudioUrl(surah, ayah, spokenPos),
        destination: localFile,
      );
      await _wordPlayer!.stop();
      await _wordPlayer!.play(DeviceFileSource(cached.path));
      _isWordLoading = false;
      onChanged();
      return true;
    } catch (e) {
      _speakingWord = null;
      _isWordLoading = false;
      onError(cache.friendlyNetworkError(e));
      onChanged();
      return false;
    }
  }

  Future<void> stop() async {
    await _wordPlayer?.stop();
    _speakingWord = null;
    _isWordLoading = false;
  }

  void dispose() {
    _wordCompleteSub?.cancel();
    _wordPlayer?.dispose();
  }

  static int? estimateWordIndex({
    required Duration position,
    required Duration duration,
    required int renderedWordCount,
  }) {
    if (renderedWordCount <= 0 || duration.inMilliseconds <= 0) return null;
    final ratio =
        (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 0.999);
    return (ratio * renderedWordCount).floor();
  }
}


/// Wraps the main verse [AudioPlayer] and its lifecycle subscriptions.
class QuranAyahPlayerHost {
  AudioPlayer? player;
  StreamSubscription<void>? _completeSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  Timer? delayTimer;

  void scheduleDelay(Duration delay, VoidCallback onFire) {
    delayTimer?.cancel();
    delayTimer = Timer(delay, onFire);
  }

  void cancelDelay() => delayTimer?.cancel();

  Future<void> ensureInitialized({
    required VoidCallback onComplete,
    required void Function(Duration pos) onPosition,
    required void Function(Duration dur) onDuration,
  }) async {
    if (player != null) return;
    player = AudioPlayer();
    await player!.setAudioContext(
      QuranWordAudioPlayer.buildPlaybackAudioContext(),
    );
    _completeSub = player!.onPlayerComplete.listen((_) => onComplete());
    _positionSub = player!.onPositionChanged.listen(onPosition);
    _durationSub = player!.onDurationChanged.listen(onDuration);
  }

  Future<void> playSource(Source source, {required double speed}) async {
    await player!.stop();
    await player!.setPlaybackRate(speed);
    await player!.play(source);
  }

  Future<void> setSpeed(double speed) async {
    if (player == null) return;
    try {
      await player!.setPlaybackRate(speed);
    } catch (_) {}
  }

  Future<void> stopSafe() async {
    try {
      await player?.stop();
    } catch (_) {}
  }

  void dispose() {
    delayTimer?.cancel();
    _completeSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    player?.dispose();
  }
}
