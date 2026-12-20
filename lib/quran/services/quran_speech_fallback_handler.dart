import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'quran_recitation_matcher.dart';
import 'quran_review_controller.dart';
import 'quran_voice_page_state.dart';

/// Handles Android native speech recognition and `speech_to_text` fallback.
class QuranSpeechFallbackHandler {
  static const MethodChannel androidSpeechChannel = MethodChannel(
    'com.zadaldhaker.app/quran_speech',
  );
  static const EventChannel androidSpeechEvents = EventChannel(
    'com.zadaldhaker.app/quran_speech_events',
  );

  static bool get useNativeAndroidBridge =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final QuranVoicePageState state;
  final SpeechToText speech = SpeechToText();
  StreamSubscription<dynamic>? _androidEventSub;
  int _processedWordsInPass = 0;
  int _consecutiveErrors = 0;
  int _consecutiveNoSpeech = 0;
  DateTime? _lastMismatchAt;
  String? _lastMismatchWord;
  Timer? _restartTimer;

  QuranSpeechFallbackHandler({required this.state});

  bool get _useNativeAndroidBridge => useNativeAndroidBridge;
  MethodChannel get _androidSpeechChannel => androidSpeechChannel;
  EventChannel get _androidSpeechEvents => androidSpeechEvents;
  SpeechToText get _speech => speech;

  void resetPassState() {
    _processedWordsInPass = 0;
    _consecutiveErrors = 0;
    _consecutiveNoSpeech = 0;
    _lastMismatchAt = null;
    _lastMismatchWord = null;
    _restartTimer?.cancel();
  }

  Future<void> triggerErrorVibration() async {
    if (useNativeAndroidBridge) {
      try {
        await androidSpeechChannel.invokeMethod<void>('vibrateError');
        return;
      } catch (_) {}
    }
    await HapticFeedback.heavyImpact();
  }

  Future<void> stop() async {
    _restartTimer?.cancel();
    try {
      if (useNativeAndroidBridge) {
        await androidSpeechChannel.invokeMethod<void>('stopListening');
      } else {
        await speech.stop();
      }
    } catch (_) {}
  }

  void dispose() {
    _restartTimer?.cancel();
    _androidEventSub?.cancel();
    if (useNativeAndroidBridge) {
      unawaited(androidSpeechChannel.invokeMethod<void>('cancel'));
    } else {
      speech.cancel();
    }
  }

  Future<String> resolveArabicLocaleId() async {
    try {
      final locales = await _speech.locales();
      for (final preferred in ['ar_SA', 'ar-SA', 'ar_EG', 'ar-EG', 'ar']) {
        final found = locales.where(
          (l) => l.localeId.toLowerCase().startsWith(preferred.toLowerCase()),
        );
        if (found.isNotEmpty) return found.first.localeId;
      }
      final anyAr = locales.where(
        (l) => l.localeId.toLowerCase().startsWith('ar'),
      );
      if (anyAr.isNotEmpty) return anyAr.first.localeId;
    } catch (_) {}
    return 'ar_SA';
  }

  Future<void> beginListenPass() async {
    if (!state.shouldKeepListening || !state.isAvailable) return;
    _processedWordsInPass = 0;
    try {
      if (_useNativeAndroidBridge) {
        await _androidSpeechChannel.invokeMethod<bool>('startListening', {
          'locale': 'ar-SA',
          'preferOffline': false,
        });
        state.isListening = true;
        state.errorMessage = null;
        state.notify();
        return;
      }

      await _speech.listen(
        onResult: handleResult,
        onSoundLevelChange: (lvl) {
          state.soundLevelNotifier.value = lvl;
        },
        listenOptions: SpeechListenOptions(
          localeId: state.selectedLocaleId ?? 'ar_SA',
          listenFor: const Duration(minutes: 5),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
      state.isListening = true;
      state.errorMessage = null;
      state.notify();
    } catch (_) {
      state.isListening = false;
      state.notify();
    }
  }

  void ensureAndroidEventSubscription() {
    _androidEventSub ??= _androidSpeechEvents.receiveBroadcastStream().listen(
      _handleAndroidEvent,
      onError: (_) {},
    );
  }

  void _handleAndroidEvent(dynamic rawEvent) {
    if (rawEvent is! Map) return;
    final type = rawEvent['type']?.toString() ?? '';

    switch (type) {
      case 'ready':
        _consecutiveErrors = 0;
        state.isListening = true;
        state.errorMessage = null;
        state.notify();
        break;
      case 'rms':
        final db = (rawEvent['db'] as num?)?.toDouble() ?? 0.0;
        state.soundLevelNotifier.value = db;
        break;
      case 'partial':
        _consecutiveErrors = 0;
        _consecutiveNoSpeech = 0;
        final text = rawEvent['text']?.toString() ?? '';
        _processTranscript(text, isFinal: false);
        break;
      case 'final':
        _consecutiveErrors = 0;
        _consecutiveNoSpeech = 0;
        final text = rawEvent['text']?.toString() ?? '';
        _processTranscript(text, isFinal: true);
        break;
      case 'status':
        final status = rawEvent['status']?.toString() ?? '';
        if (status == 'listening') {
          state.isListening = true;
          state.notify();
        } else if (status == 'stopped') {
          state.isListening = false;
          state.notify();
          if (state.shouldKeepListening) {
            _scheduleAutoRestart(delayMs: 120);
          }
        }
        break;
      case 'error':
        state.isListening = false;
        final name = rawEvent['name']?.toString() ?? '';
        final permanent = rawEvent['permanent'] == true;
        _handleAndroidError(name, permanent: permanent);
        break;
    }
  }

  void _handleAndroidError(String name, {required bool permanent}) {
    if (!state.shouldKeepListening) {
      state.notify();
      return;
    }

    if (name == 'error_insufficient_permissions') {
      state.shouldKeepListening = false;
      state.errorMessage = 'يرجى السماح بصلاحية الميكروفون من إعدادات التطبيق.';
      state.notify();
      return;
    }

    if (permanent ||
        name == 'error_language_not_supported' ||
        name == 'error_language_unavailable') {
      state.shouldKeepListening = false;
      state.errorMessage =
          'خدمة التعرف على الصوت بالعربية غير متاحة حالياً — تأكد من تفعيل تطبيق Google أو تنزيل اللغة العربية.';
      state.notify();
      return;
    }

    if (name == 'error_no_match' || name == 'error_speech_timeout') {
      _consecutiveNoSpeech++;
      final delayMs = _consecutiveNoSpeech <= 2
          ? 250
          : (_consecutiveNoSpeech <= 5 ? 600 : 1200);
      state.notify();
      _scheduleAutoRestart(delayMs: delayMs);
      return;
    }

    _consecutiveErrors++;
    if (_consecutiveErrors >= 3) {
      state.shouldKeepListening = false;
      state.errorMessage =
          (name == 'error_network' || name == 'error_network_timeout')
          ? 'تعذر الاتصال بخدمة التعرف على الصوت — تحقق من اتصال الإنترنت.'
          : 'توقف التعرف على الصوت مؤقتاً ($name) — أعد المحاولة.';
      state.notify();
      return;
    }

    state.notify();
    _scheduleAutoRestart(delayMs: 650 * _consecutiveErrors);
  }

  void handleResult(SpeechRecognitionResult result) {
    _processTranscript(result.recognizedWords, isFinal: result.finalResult);
  }

  @visibleForTesting
  void processTranscriptForTest(String rawText, {bool isFinal = true}) =>
      _processTranscript(rawText, isFinal: isFinal);

  void _processTranscript(String rawText, {required bool isFinal}) {
    final raw = rawText.trim();
    if (raw.isEmpty) return;

    final searchCb = state.voiceSearchCallback;
    if (searchCb != null) {
      state.transcriptNotifier.value = raw;
      searchCb(raw, isFinal);
      return;
    }

    final tokens = QuranRecitationMatcher.tokenize(raw);
    if (tokens.isEmpty) return;

    // Update only the lightweight transcript notifier (no full Mushaf rebuild!)
    state.transcriptNotifier.value = tokens.length > 6
        ? tokens.sublist(tokens.length - 6).join(' ')
        : raw;

    if (tokens.length < _processedWordsInPass) {
      _processedWordsInPass = (tokens.length - 1).clamp(0, tokens.length);
    }

    int tIdx = _processedWordsInPass;
    while (tIdx < tokens.length) {
      if (state.cursorAyahIdx >= state.pageAyahs.length) break;

      final spokenWord = tokens[tIdx];
      final nextSpoken = (tIdx + 1 < tokens.length) ? tokens[tIdx + 1] : null;
      final isConfirmedToken = isFinal || tIdx < tokens.length - 1;

      // Require at least 2 confirmed mismatched words at ayah start (so we never
      // flash the first word of an ayah prematurely on a partial STT blip).
      final atAyahStart = state.cursorWordIdx == 0;
      bool allowMistake = atAyahStart
          ? (isFinal || tIdx < tokens.length - 2)
          : isConfirmedToken;

      if (!allowMistake && !atAyahStart) {
        final now = DateTime.now();
        if (_lastMismatchWord == spokenWord &&
            _lastMismatchAt != null &&
            now.difference(_lastMismatchAt!).inMilliseconds >= 380) {
          allowMistake = true;
        } else if (_lastMismatchWord != spokenWord) {
          _lastMismatchWord = spokenWord;
          _lastMismatchAt = now;
        }
      }

      final outcome = QuranRecitationMatcher.evaluateWord(
        spokenWord: spokenWord,
        nextSpokenWord: nextSpoken,
        pageNormalizedAyahWords: state.pageNormalizedWords,
        pageReadableAyahWords: state.pageReadableWords,
        cursorAyahIdx: state.cursorAyahIdx,
        cursorWordIdx: state.cursorWordIdx,
        allowMistakeReport: allowMistake,
      );

      if (outcome is RecitationWordMatched) {
        _lastMismatchWord = null;
        _lastMismatchAt = null;
        _processedWordsInPass = tIdx + outcome.consumedSpokenCount;
        tIdx = _processedWordsInPass;

        final matchedPair = state.pageAyahs[outcome.ayahIdx];
        final totalWords = state.pageNormalizedWords[outcome.ayahIdx].length;
        final isLastOnPage =
            outcome.ayahCompleted && outcome.ayahIdx == state.pageAyahs.length - 1;

        if (outcome.ayahCompleted && !state.singleAyahVoiceGate) {
          state.cursorAyahIdx = (outcome.ayahIdx + 1).clamp(0, state.pageAyahs.length);
          state.cursorWordIdx = 0;
        } else {
          state.cursorAyahIdx = outcome.ayahIdx;
          state.cursorWordIdx = outcome.ayahCompleted
              ? totalWords
              : outcome.newWordIdx;
        }

        state.onWordRecited?.call(
          matchedPair.$1,
          matchedPair.$2,
          outcome.newWordIdx,
          totalWords,
          isLastOnPage,
        );
        final seq = state.allocateSequenceId(state.sessionGeneration);
        if (seq != null) {
          state.markSequenceApplied(state.sessionGeneration, seq);
          state.recordTrackedWordSnapshot(
            sessionGen: state.sessionGeneration,
            seqId: seq,
            eventState: 'locked',
            surah: matchedPair.$1,
            ayah: matchedPair.$2,
            wordIndex: (outcome.newWordIdx - 1).clamp(0, totalWords - 1),
            confidence: 0.85,
            activeMistake: null,
          );
        }
      } else if (outcome is RecitationMistakeDetected) {
        _processedWordsInPass = tIdx + 1;
        tIdx = _processedWordsInPass;
        final pair = state.pageAyahs[outcome.ayahIdx];
        if (state.trackingOnlyNoMistakes) {
          final totalWords = state.pageNormalizedWords[outcome.ayahIdx].length;
          final revealed = (outcome.wordIdx + 1).clamp(1, totalWords);
          final ayahCompleted = revealed >= totalWords;
          final isLastOnPage =
              ayahCompleted && outcome.ayahIdx == state.pageAyahs.length - 1;
          if (ayahCompleted) {
            state.cursorAyahIdx = (outcome.ayahIdx + 1).clamp(0, state.pageAyahs.length);
            state.cursorWordIdx = 0;
          } else {
            state.cursorAyahIdx = outcome.ayahIdx;
            state.cursorWordIdx = revealed;
          }
          state.onWordRecited?.call(
            pair.$1,
            pair.$2,
            revealed,
            totalWords,
            isLastOnPage,
          );
          final seq = state.allocateSequenceId(state.sessionGeneration);
          if (seq != null) {
            state.markSequenceApplied(state.sessionGeneration, seq);
            state.recordTrackedWordSnapshot(
              sessionGen: state.sessionGeneration,
              seqId: seq,
              eventState: 'locked',
              surah: pair.$1,
              ayah: pair.$2,
              wordIndex: (revealed - 1).clamp(0, totalWords - 1),
              confidence: 0.75,
              activeMistake: null,
            );
          }
        } else {
          state.onMistake?.call(
            QuranRecitationMistake(
              surah: pair.$1,
              ayah: pair.$2,
              wordIndex: outcome.wordIdx,
              expectedText: outcome.expectedText,
              spokenText: outcome.spokenText,
              isAyahStartError: outcome.isAyahStartError,
            ),
          );
        }
      } else {
        // Non-confirmed partial token: wait for next partial/final update
        tIdx++;
      }
    }
  }

  void handleStatus(String status) {
    if (status == 'listening') {
      state.isListening = true;
      state.notify();
      return;
    }
    if (status == 'notListening' || status == 'done') {
      state.isListening = false;
      state.notify();
      if (state.shouldKeepListening) {
        _scheduleAutoRestart(delayMs: 80);
      }
    }
  }

  void handleError(SpeechRecognitionError error) {
    state.isListening = false;
    if (state.shouldKeepListening && !error.permanent) {
      _scheduleAutoRestart(delayMs: 120);
      return;
    }
    if (error.errorMsg == 'error_permission') {
      state.shouldKeepListening = false;
      state.errorMessage = 'يرجى السماح بصلاحية الميكروفون من إعدادات التطبيق.';
    } else if (state.shouldKeepListening) {
      _scheduleAutoRestart(delayMs: 350);
    }
    state.notify();
  }

  void _scheduleAutoRestart({int delayMs = 150}) {
    _restartTimer?.cancel();
    _restartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!state.shouldKeepListening) return;
      if (_useNativeAndroidBridge) {
        if (!state.isListening) {
          unawaited(beginListenPass());
        }
      } else if (!_speech.isListening) {
        unawaited(beginListenPass());
      }
    });
  }

}
