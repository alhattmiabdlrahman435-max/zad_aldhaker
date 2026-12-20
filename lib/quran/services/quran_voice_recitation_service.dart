import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/recitation_tracking_snapshot.dart';
import 'quran_review_controller.dart';
import 'quran_tilawa_metrics.dart';
import 'quran_speech_fallback_handler.dart';
import 'quran_tilawa_session_handler.dart';
import 'quran_voice_page_state.dart';

export 'quran_recitation_matcher.dart';

/// Real-time, low-latency microphone listener for user-voice Quran recitation
/// tracking (`تسميع بصوتك — كلمة بكلمة مع تنبيه الأخطاء`).
class QuranVoiceRecitationService extends ChangeNotifier {
  QuranVoiceRecitationService._();

  static final QuranVoiceRecitationService instance =
      QuranVoiceRecitationService._();

  late final QuranVoicePageState _state = QuranVoicePageState(
    notify: notifyListeners,
  );
  late final QuranTilawaSessionHandler _tilawa = QuranTilawaSessionHandler(
    state: _state,
  );
  late final QuranSpeechFallbackHandler _speech = QuranSpeechFallbackHandler(
    state: _state,
  );

  QuranVoicePageState get state => _state;

  ValueNotifier<double> get soundLevelNotifier => _state.soundLevelNotifier;
  ValueNotifier<String> get transcriptNotifier => _state.transcriptNotifier;
  ValueNotifier<List<(int surah, int ayah)>> get ambiguousCandidatesNotifier =>
      _state.ambiguousCandidatesNotifier;
  ValueNotifier<RecitationTrackingSnapshot> get trackingSnapshotNotifier =>
      _state.trackingSnapshotNotifier;
  QuranTilawaMetrics get tilawaMetrics => _tilawa.metrics;
  QuranTrackingDiagnostics get trackingDiagnostics =>
      _tilawa.metrics.diagnostics;

  void Function(int page, int surah, int ayah)?
  get onLocationChangedOutsidePage => _state.onLocationChangedOutsidePage;
  set onLocationChangedOutsidePage(
    void Function(int page, int surah, int ayah)? value,
  ) => _state.onLocationChangedOutsidePage = value;

  void Function(
    int surah,
    int ayah,
    int revealedWordsCount,
    int totalWordsInAyah,
    bool isLastOnPage,
  )?
  get onWordRecited => _state.onWordRecited;
  set onWordRecited(
    void Function(int, int, int, int, bool)? value,
  ) =>
      _state.onWordRecited = value;

  void Function(QuranRecitationMistake mistake)? get onMistake =>
      _state.onMistake;
  set onMistake(void Function(QuranRecitationMistake mistake)? value) =>
      _state.onMistake = value;

  void Function(int surah, int ayah, int wordIndex)? get onMistakeResolved =>
      _state.onMistakeResolved;
  set onMistakeResolved(
    void Function(int surah, int ayah, int wordIndex)? value,
  ) =>
      _state.onMistakeResolved = value;

  void Function(int surah, int ayah, int wordIndex)? get onCursorMoved =>
      _state.onCursorMoved;
  set onCursorMoved(void Function(int surah, int ayah, int wordIndex)? value) =>
      _state.onCursorMoved = value;

  bool get isListening => _state.isListening;
  bool get isInitializing => _state.isInitializing;
  bool get isActive => _state.shouldKeepListening;
  String get lastTranscript => _state.transcriptNotifier.value;
  String? get errorMessage => _state.errorMessage;
  int get currentPage => _state.currentPage;
  bool get currentIsTajweed => _state.isTajweed;

  void bindToPage(
    int pageNumber, {
    int startAyahIdx = 0,
    int startWordIdx = 0,
    bool isTajweed = false,
  }) {
    state.loadPageContext(
      pageNumber,
      startAyahIdx: startAyahIdx,
      startWordIdx: startWordIdx,
      isTajweed: isTajweed,
    );
    _speech.resetPassState();
    state.notify();

    if (state.shouldKeepListening &&
        state.usingTilawa &&
        !state.trackingOnlyNoMistakes) {
      unawaited(_tilawa.startSessionForCurrentCursor());
    }
  }

  void syncCursorToAyah(int surah, int ayah, {int wordIdx = 0}) {
    final idx = state.pageAyahs.indexWhere((e) => e.$1 == surah && e.$2 == ayah);
    if (idx < 0) return;
    state.cursorAyahIdx = idx;
    state.cursorWordIdx = wordIdx;
    _tilawa.clearLocks();
    _speech.resetPassState();
  }

  Future<bool> startListening({
    required int pageNumber,
    int startAyahIdx = 0,
    int startWordIdx = 0,
    bool isTajweed = false,
  }) async {
    bindToPage(
      pageNumber,
      startAyahIdx: startAyahIdx,
      startWordIdx: startWordIdx,
      isTajweed: isTajweed,
    );
    state.shouldKeepListening = true;
    state.errorMessage = null;
    _speech.resetPassState();
    state.transcriptNotifier.value = '';
    state.isInitializing = true;
    state.notify();

    try {
      // 1) Primary path: Tilawa on-device streaming Quran engine (no system beep, ~70ms latency)
      final tilawaStarted = await _tilawa.tryStart();
      if (tilawaStarted) {
        return true;
      }

      // 2) Fallback path: silent native Android SpeechRecognizer / speech_to_text
      state.usingTilawa = false;
      if (QuranSpeechFallbackHandler.useNativeAndroidBridge) {
        _speech.ensureAndroidEventSubscription();
        final ok =
            await QuranSpeechFallbackHandler.androidSpeechChannel.invokeMethod<bool>('initialize') ??
            false;
        state.isAvailable = ok;
        if (!ok) {
          state.isInitializing = false;
          state.shouldKeepListening = false;
          state.errorMessage =
              'تعذر تفعيل التعرف على الصوت — تأكد من منح صلاحية الميكروفون وتوفر خدمة الصوت على الجهاز.';
          state.notify();
          return false;
        }
        state.isInitializing = false;
        await _speech.beginListenPass();
        return true;
      }

      if (!state.isAvailable) {
        state.isAvailable = await _speech.speech.initialize(
          onStatus: _speech.handleStatus,
          onError: _speech.handleError,
        );
      }

      if (!state.isAvailable) {
        state.isInitializing = false;
        state.shouldKeepListening = false;
        state.errorMessage =
            'تعذر تفعيل التعرف على الصوت — تأكد من منح صلاحية الميكروفون وتوفر خدمة الصوت على الجهاز.';
        state.notify();
        return false;
      }

      state.selectedLocaleId ??= await _speech.resolveArabicLocaleId();
      state.isInitializing = false;
      await _speech.beginListenPass();
      return true;
    } catch (_) {
      state.isInitializing = false;
      state.shouldKeepListening = false;
      state.errorMessage = 'تعذر تشغيل الميكروفون للتسميع الصوتي.';
      state.notify();
      return false;
    }
  }


  void setSingleAyahGate(bool enabled) {
    if (state.singleAyahVoiceGate == enabled) return;
    state.singleAyahVoiceGate = enabled;
    if (state.shouldKeepListening && state.usingTilawa) {
      unawaited(_tilawa.startSessionForCurrentCursor());
    }
  }

  void setTrackingOnlyNoMistakes(bool enabled) {
    if (state.trackingOnlyNoMistakes == enabled) return;
    state.trackingOnlyNoMistakes = enabled;
    if (enabled) {
      _tilawa.clearLocks();
    }
    if (state.shouldKeepListening && state.usingTilawa) {
      unawaited(_tilawa.startSessionForCurrentCursor());
    }
  }

  void setStrictHoldOnMistake(bool strict) {
    final changed = state.strictHoldOnMistake != strict;
    state.strictHoldOnMistake = strict;
    if (!strict) {
      _tilawa.clearLocks();
    }
    if (changed && state.shouldKeepListening && state.usingTilawa) {
      unawaited(_tilawa.startSessionForCurrentCursor());
    }
  }

  /// Switches between the fast Lite (25 MB) and Full (68 MB) Tilawa model.
  Future<void> setHighAccuracyModel(bool highAccuracy) async {
    if (state.useHighAccuracyModel == highAccuracy) return;
    state.useHighAccuracyModel = highAccuracy;
    if (state.shouldKeepListening && state.usingTilawa) {
      await stopListening();
    }
    await _tilawa.resetModelForTierSwitch();
  }

  /// Pre-loads the offline Tilawa ONNX model & index in the background so
  /// tapping the mic starts listening immediately with zero cold-start delay.
  Future<void> warmUp({bool? highAccuracy}) async {
    if (highAccuracy != null && state.useHighAccuracyModel != highAccuracy) {
      await setHighAccuracyModel(highAccuracy);
    }
    await _tilawa.ensureInitialized(silent: true);
  }


  Future<void> triggerErrorVibration() => _speech.triggerErrorVibration();

  /// Starts a lightweight Arabic speech capture for Voice-to-Ayah search
  /// without activating full recitation scoring (`voice_search_controller`).
  Future<bool> startVoiceSearchCapture(
    void Function(String text, bool isFinal) onTranscript, {
    void Function(
      int surah,
      int ayah,
      bool isConfident,
      List<(int, int)> candidates,
    )?
    onOfflineAyahMatch,
  }) async {
    await stopListening();
    state.voiceSearchCallback = onTranscript;
    state.usingTilawa = false;
    state.shouldKeepListening = true;
    state.errorMessage = null;
    state.transcriptNotifier.value = '';
    state.isInitializing = true;
    state.notify();

    if (onOfflineAyahMatch != null) {
      final startedTilawa = await _tilawa.startFreeRecitationSearch(
        onOfflineAyahMatch,
      );
      if (startedTilawa) return true;
    }

    try {
      if (QuranSpeechFallbackHandler.useNativeAndroidBridge) {
        _speech.ensureAndroidEventSubscription();
        final ok =
            await QuranSpeechFallbackHandler.androidSpeechChannel.invokeMethod<bool>('initialize') ??
            false;
        state.isAvailable = ok;
        state.isInitializing = false;
        if (!ok) {
          state.shouldKeepListening = false;
          state.voiceSearchCallback = null;
          state.notify();
          return false;
        }
        await _speech.beginListenPass();
        return true;
      }

      if (!state.isAvailable) {
        state.isAvailable = await _speech.speech.initialize(
          onStatus: _speech.handleStatus,
          onError: _speech.handleError,
        );
      }
      state.isInitializing = false;
      if (!state.isAvailable) {
        state.shouldKeepListening = false;
        state.voiceSearchCallback = null;
        state.notify();
        return false;
      }
      state.selectedLocaleId ??= await _speech.resolveArabicLocaleId();
      await _speech.beginListenPass();
      return true;
    } catch (_) {
      state.isInitializing = false;
      state.shouldKeepListening = false;
      state.voiceSearchCallback = null;
      state.notify();
      return false;
    }
  }

  Future<void> stopVoiceSearchCapture() async {
    state.voiceSearchCallback = null;
    await stopListening();
  }

  Future<void> pauseListening() async {
    state.shouldKeepListening = false;
    state.isListening = false;
    state.soundLevelNotifier.value = 0.0;
    try {
      if (state.usingTilawa) {
        await _tilawa.stopSessionOnly(nextState: RecitationTrackingState.paused);
      } else {
        state.invalidateSessionGeneration(state: RecitationTrackingState.paused);
        await _speech.stop();
      }
    } catch (_) {}
    state.notify();
  }

  Future<bool> resumeListening() => startListening(
    pageNumber: state.currentPage,
    startAyahIdx: state.cursorAyahIdx,
    startWordIdx: state.cursorWordIdx,
    isTajweed: state.isTajweed,
  );

  Future<void> stopListening() async {
    state.voiceSearchCallback = null;
    state.shouldKeepListening = false;
    state.isListening = false;
    state.isInitializing = false;
    state.soundLevelNotifier.value = 0.0;
    state.transcriptNotifier.value = '';
    try {
      if (state.usingTilawa) {
        await _tilawa.stopSessionOnly(nextState: RecitationTrackingState.stopped);
      } else if (QuranSpeechFallbackHandler.useNativeAndroidBridge) {
        state.invalidateSessionGeneration(state: RecitationTrackingState.stopped);
        await QuranSpeechFallbackHandler.androidSpeechChannel.invokeMethod<void>('stopListening');
      } else {
        state.invalidateSessionGeneration(state: RecitationTrackingState.stopped);
        await _speech.stop();
      }
    } catch (_) {}
    state.notify();
  }

  @override
  void dispose() {
    _tilawa.dispose();
    _speech.dispose();
    _state.dispose();
    super.dispose();
  }
}
