import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import 'quran_audio_cache_manager.dart';
import 'quran_audio_helpers.dart';
import 'quran_audio_word_player.dart';
import 'quran_word_timing_service.dart';

export 'quran_audio_helpers.dart';

class QuranAudioService extends ChangeNotifier {
  QuranAudioService._();

  static final QuranAudioService instance = QuranAudioService._();

  final QuranAyahPlayerHost _ayahHost = QuranAyahPlayerHost();
  late final QuranWordAudioPlayer _wordAudio = QuranWordAudioPlayer(
    cache: _cache,
    onChanged: notifyListeners,
    onEnsureMainPaused: () async {
      if (_isPlaying) {
        await _ayahHost.player?.pause();
        _isPlaying = false;
        _isPaused = true;
      }
    },
    onError: (msg) => _errorMessage = msg,
  );

  late final QuranAudioCacheManager _cache = QuranAudioCacheManager(onChanged: notifyListeners);

  QuranReciter _reciter = QuranReciter.all.first;
  double _playbackSpeed = 1.0;
  int _ayahRepeatCount = 1;
  int _rangeRepeatCount = 1; // 0 = infinite loop
  int _interAyahPauseSeconds = 0;
  QuranRepeatScope _repeatScope = QuranRepeatScope.continuous;
  QuranReviewMode _reviewMode = QuranReviewMode.off;

  QuranAyahRange _activeRange = QuranAyahRange.fullQuran();
  int? _activeSurah;
  int? _activeAyah;
  int? _activeWordIndex;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  bool _isPlaying = false;
  bool _isPaused = false;
  bool _isBuffering = false;
  bool _isWaitingTestDelay = false;
  String? _errorMessage;

  int _currentAyahIteration = 1;
  int _currentRangeIteration = 1;
  int _playbackSessionToken = 0;
  bool _singleAyahTestMode = false;
  VoidCallback? _singleAyahTestCallback;

  /// Invoked whenever active recitation moves to a new `(surah, ayah)`.
  void Function(int surah, int ayah)? onActiveAyahChanged;

  QuranReciter get reciter => _reciter;
  double get playbackSpeed => _playbackSpeed;
  int get ayahRepeatCount => _ayahRepeatCount;
  int get rangeRepeatCount => _rangeRepeatCount;
  int get interAyahPauseSeconds => _interAyahPauseSeconds;
  QuranRepeatScope get repeatScope => _repeatScope;
  QuranReviewMode get reviewMode => _reviewMode;
  QuranAyahRange get activeRange => _activeRange;

  int? get activeSurah => _activeSurah;
  int? get activeAyah => _activeAyah;
  int? get activeWordIndex => _activeWordIndex;
  Duration get position => _position;
  Duration get duration => _duration;

  bool get isPlaying => _isPlaying;
  bool get isPaused => _isPaused;
  bool get isBuffering => _isBuffering;
  bool get isWaitingTestDelay => _isWaitingTestDelay;
  bool get isSingleAyahTestMode => _singleAyahTestMode;
  bool get hasActiveSession =>
      _isPlaying || _isPaused || _isBuffering || _isWaitingTestDelay;
  String? get errorMessage => _errorMessage;

  int get currentAyahIteration => _currentAyahIteration;
  int get currentRangeIteration => _currentRangeIteration;

  ({int surah, int ayah, int wordIndex})? get speakingWord => _wordAudio.speakingWord;
  bool get isWordLoading => _wordAudio.isWordLoading;
  QuranAudioDownloadProgress? get downloadProgress => _cache.downloadProgress;

  /// Syncs persisted reader settings into the audio engine without interrupting
  /// active playback unless the reciter or speed changed.
  Future<void> applyReaderSettings(QuranReaderSettings settings) async {
    final nextReciter = settings.reciter;
    final reciterChanged = nextReciter.id != _reciter.id;
    final speedChanged = settings.playbackSpeed != _playbackSpeed;

    _reciter = nextReciter;
    _playbackSpeed = settings.playbackSpeed;
    _ayahRepeatCount = settings.ayahRepeatCount;
    _rangeRepeatCount = settings.rangeRepeatCount;
    _interAyahPauseSeconds = settings.interAyahPauseSeconds;
    _repeatScope = settings.repeatScope;
    _reviewMode = settings.reviewMode;

    if (speedChanged) await _ayahHost.setSpeed(_playbackSpeed);

    if (reciterChanged && _isPlaying && _activeSurah != null && _activeAyah != null) {
      await playFromAyah(
        surah: _activeSurah!,
        ayah: _activeAyah!,
        currentPage: getPageNumber(_activeSurah!, _activeAyah!),
        isTajweed: settings.isTajweed,
      );
      return;
    }

    notifyListeners();
  }

  Future<void> _ensurePlayers() async {
    await _ayahHost.ensureInitialized(
      onComplete: _handleAyahCompleted,
      onPosition: (pos) {
        _position = pos;
        _updateEstimatedWordIndex();
      },
      onDuration: (dur) => _duration = dur,
    );
    await _wordAudio.ensureInitialized();
  }

  bool _currentIsTajweed = false;
  int _currentAyahRenderedWordCount = 0;

  void _updateEstimatedWordIndex() {
    if (!_isPlaying || _activeSurah == null || _activeAyah == null) return;
    final idx = QuranWordTimingService.instance.resolveWordIndexWithFallback(
      reciterId: _reciter.id,
      surah: _activeSurah!,
      ayah: _activeAyah!,
      position: _position,
      duration: _duration,
      renderedWordCount: _currentAyahRenderedWordCount,
      isTajweed: _currentIsTajweed,
      fallbackEstimate: QuranWordAudioPlayer.estimateWordIndex,
    );
    if (idx != null && idx != _activeWordIndex) {
      _activeWordIndex = idx;
      notifyListeners();
    }
  }
  // ─── Offline Cache & Batch Downloads ──────────────────────────────────────

  Future<bool> isSurahDownloaded(int surahNumber, {String? reciterId}) =>
      _cache.isSurahDownloaded(surahNumber, defaultReciterId: _reciter.id, reciterId: reciterId);

  Future<bool> isPageDownloaded(int pageNumber, {String? reciterId}) =>
      _cache.isPageDownloaded(pageNumber, defaultReciterId: _reciter.id, reciterId: reciterId);

  Future<bool> downloadSurah(int surahNumber, {QuranReciter? reciterOverride, String? surahNameAr}) =>
      _cache.downloadSurah(surahNumber, reciter: reciterOverride ?? _reciter, surahNameAr: surahNameAr);

  Future<bool> downloadPage(int pageNumber, {QuranReciter? reciterOverride}) =>
      _cache.downloadPage(pageNumber, reciter: reciterOverride ?? _reciter);

  void cancelDownload() => _cache.cancelDownload();
  // ─── Playback Controls ─────────────────────────────────────────────────────

  Future<void> playFromAyah({
    required int surah,
    required int ayah,
    required int currentPage,
    bool isTajweed = false,
    QuranAyahRange? customRange,
  }) async {
    await _ensurePlayers();
    final token = _bumpSession();

    _currentIsTajweed = isTajweed;
    _errorMessage = null;
    if (customRange != null) {
      _repeatScope = QuranRepeatScope.customRange;
    }
    _activeRange = QuranAudioRangeHelper.resolveRangeForStart(
      repeatScope: _repeatScope,
      surah: surah,
      ayah: ayah,
      currentPage: currentPage,
      customRange: customRange,
    );
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;

    await _startAyahInternal(
      surah: surah, ayah: ayah, sessionToken: token, applyTestDelayIfConfigured: _reviewMode == QuranReviewMode.testBeforeAudio,
    );
  }

  /// Plays ONLY a single completed ayah for voice-first «اختبر ثم اسمع» mode,
  /// invoking [onCompleted] cleanly once finished without auto-advancing.
  Future<void> playSingleAyah({
    required int surah,
    required int ayah,
    required bool isTajweed,
    VoidCallback? onCompleted,
  }) async {
    await _ensurePlayers();
    final token = _bumpSession(singleTest: true, onCompleted: onCompleted);
    _currentIsTajweed = isTajweed;
    _errorMessage = null;
    _activeRange = QuranAyahRange.singleAyah(surah, ayah);
    _currentAyahIteration = 1;
    _currentRangeIteration = 1;

    await _startAyahInternal(
      surah: surah, ayah: ayah, sessionToken: token, applyTestDelayIfConfigured: false,
    );
  }

  Future<void> _startAyahInternal({
    required int surah,
    required int ayah,
    required int sessionToken,
    required bool applyTestDelayIfConfigured,
  }) async {
    if (sessionToken != _playbackSessionToken) return;

    _activeSurah = surah;
    _activeAyah = ayah;
    _activeWordIndex = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _errorMessage = null;
    _currentAyahRenderedWordCount = QuranWordTokenHelper.getRenderedWordChunks(
      surah,
      ayah,
      isTajweed: _currentIsTajweed,
    ).length;

    if (applyTestDelayIfConfigured &&
        _reviewMode == QuranReviewMode.testBeforeAudio) {
      // Give the memorizer a silent self-recitation window BEFORE revealing & playing!
      await _ayahHost.stopSafe();
      _isWaitingTestDelay = true;
      _isPlaying = false;
      _isPaused = false;
      _isBuffering = false;
      notifyListeners();

      final waitSeconds = (_currentAyahRenderedWordCount * 0.45).clamp(2.5, 7.0);
      _ayahHost.scheduleDelay(
        Duration(milliseconds: (waitSeconds * 1000).round()),
        () {
          if (sessionToken != _playbackSessionToken) return;
          _isWaitingTestDelay = false;
          unawaited(_startAyahInternal(
            surah: surah, ayah: ayah, sessionToken: sessionToken, applyTestDelayIfConfigured: false,
          ));
        },
      );
      return;
    }

    _isWaitingTestDelay = false;
    _isBuffering = true;
    _isPaused = false;
    // Notify listener immediately so Review Mode reveals the ayah right as recitation begins
    // and Mushaf auto-turns page if needed!
    onActiveAyahChanged?.call(surah, ayah);
    notifyListeners();

    try {
      unawaited(QuranWordTimingService.instance.ensureLoaded(_reciter.id));
      final audioSource = await _cache.resolveAyahSource(_reciter, surah, ayah);

      if (sessionToken != _playbackSessionToken) return;

      await _ayahHost.playSource(audioSource, speed: _playbackSpeed);

      _isBuffering = false;
      _isPlaying = true;
      _isPaused = false;
      _activeWordIndex = 0;
      notifyListeners();

      // Prefetch the next ayah silently in the background for zero-latency transitions!
      final next = QuranAudioRangeHelper.peekNextAyah(_activeRange, surah, ayah);
      if (next != null) {
        unawaited(_cache.prefetchAyahSilently(_reciter, next.$1, next.$2));
      }
    } catch (e) {
      if (sessionToken != _playbackSessionToken) return;
      _isBuffering = false;
      _isPlaying = false;
      _isPaused = false;
      _errorMessage = _cache.friendlyNetworkError(e);
      final wasSingleTest = _singleAyahTestMode;
      final cb = _singleAyahTestCallback;
      _singleAyahTestMode = false;
      _singleAyahTestCallback = null;
      notifyListeners();
      if (wasSingleTest && cb != null) {
        cb();
      }
    }
  }

  int _bumpSession({bool singleTest = false, VoidCallback? onCompleted}) {
    _ayahHost.cancelDelay();
    _singleAyahTestMode = singleTest;
    _singleAyahTestCallback = onCompleted;
    return ++_playbackSessionToken;
  }

  void _clearTransportFlags() {
    _isPlaying = false;
    _isPaused = false;
    _isBuffering = false;
    _isWaitingTestDelay = false;
    _activeWordIndex = null;
    notifyListeners();
  }

  void _handleAyahCompleted() {
    final surah = _activeSurah;
    final ayah = _activeAyah;
    if (surah == null || ayah == null) return;

    final decision = QuranAudioCompletionPlanner.decide(
      singleAyahTestMode: _singleAyahTestMode,
      currentAyahIteration: _currentAyahIteration,
      ayahRepeatCount: _ayahRepeatCount,
      currentRangeIteration: _currentRangeIteration,
      rangeRepeatCount: _rangeRepeatCount,
      repeatScope: _repeatScope,
      reviewMode: _reviewMode,
      activeRange: _activeRange,
      surah: surah,
      ayah: ayah,
    );

    if (decision.action == QuranCompletionAction.singleTestFinished) {
      final cb = _singleAyahTestCallback;
      _singleAyahTestMode = false;
      _singleAyahTestCallback = null;
_clearTransportFlags();
      cb?.call();
      return;
    }

    _currentAyahIteration = decision.nextAyahIteration;
    _currentRangeIteration = decision.nextRangeIteration;

    if (decision.action == QuranCompletionAction.finished) {
_clearTransportFlags();
      return;
    }

    _scheduleAyahTransition(
      surah: decision.targetSurah!,
      ayah: decision.targetAyah!,
      sessionToken: _playbackSessionToken,
      applyTestDelayIfConfigured: decision.applyTestDelay,
    );
  }

  void _scheduleAyahTransition({
    required int surah,
    required int ayah,
    required int sessionToken,
    required bool applyTestDelayIfConfigured,
  }) {
    if (_interAyahPauseSeconds > 0 && !applyTestDelayIfConfigured) {
      _isPlaying = false;
      _isBuffering = false;
      _activeWordIndex = null;
      notifyListeners();
      _ayahHost.scheduleDelay(
        Duration(seconds: _interAyahPauseSeconds),
        () {
          if (sessionToken != _playbackSessionToken) return;
          unawaited(_startAyahInternal(
            surah: surah, ayah: ayah, sessionToken: sessionToken, applyTestDelayIfConfigured: false,
          ));
        },
      );
      return;
    }

    unawaited(
      _startAyahInternal(
        surah: surah,
        ayah: ayah,
        sessionToken: sessionToken,
        applyTestDelayIfConfigured: applyTestDelayIfConfigured,
      ),
    );
  }

  Future<void> togglePlayPause({
    required int fallbackSurah,
    required int fallbackAyah,
    required int currentPage,
    bool isTajweed = false,
  }) async {
    await _ensurePlayers();
    if (_isWaitingTestDelay) {
      // Skip remaining test delay and play immediately!
      _ayahHost.cancelDelay();
      _isWaitingTestDelay = false;
      if (_activeSurah != null && _activeAyah != null) {
        await _startAyahInternal(
          surah: _activeSurah!,
          ayah: _activeAyah!,
          sessionToken: _playbackSessionToken,
          applyTestDelayIfConfigured: false,
        );
      }
      return;
    }

    if (_isPlaying) {
      await _ayahHost.player?.pause();
      _isPlaying = false;
      _isPaused = true;
      notifyListeners();
      return;
    }

    if (_isPaused && _activeSurah != null && _activeAyah != null) {
      _errorMessage = null;
      await _ayahHost.player?.resume();
      _isPlaying = true;
      _isPaused = false;
      notifyListeners();
      return;
    }

    await playFromAyah(
      surah: _activeSurah ?? fallbackSurah,
      ayah: _activeAyah ?? fallbackAyah,
      currentPage: currentPage,
      isTajweed: isTajweed,
    );
  }

  Future<void> _skipTo((int, int)? target, bool applyTestDelay) async {
    if (target == null) return;
    final token = _bumpSession();
    _currentAyahIteration = 1;
    await _startAyahInternal(
      surah: target.$1, ayah: target.$2, sessionToken: token, applyTestDelayIfConfigured: applyTestDelay,
    );
  }

  Future<void> skipToNextAyah() async {
    if (_activeSurah == null || _activeAyah == null) return;
    await _skipTo(
      QuranAudioRangeHelper.peekNextAyah(_activeRange, _activeSurah!, _activeAyah!),
      _reviewMode == QuranReviewMode.testBeforeAudio,
    );
  }

  Future<void> skipToPreviousAyah() async {
    if (_activeSurah == null || _activeAyah == null) return;
    await _skipTo(
      QuranAudioRangeHelper.peekPreviousAyah(_activeRange, _activeSurah!, _activeAyah!),
      false,
    );
  }

  Future<void> stop() async {
    _bumpSession();
    await _ayahHost.stopSafe();
    _activeSurah = null;
    _activeAyah = null;
    _errorMessage = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    _clearTransportFlags();
  }
  // ─── Single Word Pronunciation (نطق الكلمة باللمس) ─────────────────────────

  Future<bool> playWord({
    required int surah, required int ayah, required int wordIndex, required bool isTajweed,
  }) =>
      _wordAudio.playWord(surah: surah, ayah: ayah, wordIndex: wordIndex, isTajweed: isTajweed);

  @override
  void dispose() {
    _ayahHost.dispose();
    _wordAudio.dispose();
    super.dispose();
  }
}
