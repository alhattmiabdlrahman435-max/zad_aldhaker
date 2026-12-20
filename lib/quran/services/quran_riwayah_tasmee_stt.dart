import 'dart:async';
import 'package:speech_to_text/speech_to_text.dart';
import '../models/quran_riwayah_mushaf_models.dart';
import 'quran_hifz_analytics_store.dart';
import 'quran_qiraat_store.dart';
import 'quran_recitation_matcher.dart';
import 'quran_review_controller.dart';

/// Continuous Android/iOS speech-to-text helper for non-Hafs Riwayah Tasmee.
/// Automatically restarts listening after brief pauses while the user intends
/// to keep reciting, preventing silent mic lockouts mid-page.
class RiwayahSpeechListener {
  final SpeechToText _stt = SpeechToText();
  bool _initialized = false;
  bool _isListening = false;
  bool _userWantsListening = false;
  Timer? _restartTimer;
  bool _disposed = false;

  bool get isListening => _isListening || _userWantsListening;
  bool get userWantsListening => _userWantsListening;

  Future<bool> start({
    required bool Function() canContinue,
    required void Function(String words, double confidence) onTranscript,
    required void Function(String? status) onStatusChanged,
  }) async {
    _userWantsListening = true;
    _restartTimer?.cancel();
    if (!_initialized) {
      try {
        _initialized = await _stt.initialize(
          onStatus: (s) {
            if (s == 'done' || s == 'notListening') {
              _isListening = false;
              if (_userWantsListening && canContinue() && !_disposed) {
                _scheduleRestart(
                  delayMs: 350,
                  canContinue: canContinue,
                  onTranscript: onTranscript,
                  onStatusChanged: onStatusChanged,
                );
              }
              onStatusChanged(null);
            }
          },
          onError: (_) {
            _isListening = false;
            if (_userWantsListening && canContinue() && !_disposed) {
              _scheduleRestart(
                delayMs: 700,
                canContinue: canContinue,
                onTranscript: onTranscript,
                onStatusChanged: onStatusChanged,
              );
              onStatusChanged(null);
            } else {
              onStatusChanged('تعذر التقاط الصوت — تأكد من إذن الميكروفون.');
            }
          },
        );
      } catch (_) {
        _initialized = false;
      }
    }
    if (!_initialized) {
      _userWantsListening = false;
      onStatusChanged('خدمة التعرف الصوتي غير متاحة على هذا الجهاز.');
      return false;
    }
    return _listenOnce(
      canContinue: canContinue,
      onTranscript: onTranscript,
      onStatusChanged: onStatusChanged,
    );
  }

  void _scheduleRestart({
    required int delayMs,
    required bool Function() canContinue,
    required void Function(String words, double confidence) onTranscript,
    required void Function(String? status) onStatusChanged,
  }) {
    _restartTimer?.cancel();
    _restartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_userWantsListening && canContinue() && !_disposed) {
        unawaited(
          _listenOnce(
            canContinue: canContinue,
            onTranscript: onTranscript,
            onStatusChanged: onStatusChanged,
          ),
        );
      }
    });
  }

  Future<bool> _listenOnce({
    required bool Function() canContinue,
    required void Function(String words, double confidence) onTranscript,
    required void Function(String? status) onStatusChanged,
  }) async {
    if (!canContinue() || _disposed) return false;
    _isListening = true;
    onStatusChanged(null);
    await _stt.listen(
      listenOptions: SpeechListenOptions(
        localeId: 'ar_SA',
        partialResults: true,
        cancelOnError: false,
        listenMode: ListenMode.dictation,
      ),
      onResult: (result) {
        final conf = result.hasConfidenceRating ? result.confidence : 0.78;
        onTranscript(result.recognizedWords, conf);
      },
    );
    return true;
  }

  Future<void> stop({bool keepUserIntent = false}) async {
    _restartTimer?.cancel();
    if (!keepUserIntent) _userWantsListening = false;
    try {
      await _stt.stop();
    } catch (_) {}
    _isListening = false;
  }

  void dispose() {
    _disposed = true;
    _restartTimer?.cancel();
    unawaited(stop());
  }

  static bool matchesDocumentedRawiVariant(
    RiwayahMushafMeta? meta,
    RiwayahAyah ayah,
    String spokenNorm,
  ) {
    if (meta == null) return false;
    final spots = QuranQiraatStore.instance.getAyahSpots(
      ayah.surah,
      ayah.primaryHafsAyah,
      rawiId: meta.rawiId,
    );
    for (final spot in spots) {
      for (final v in spot.variants) {
        for (final tok in QuranRecitationMatcher.tokenize(v.readingText)) {
          if (QuranRecitationMatcher.wordsMatch(spokenNorm, tok)) return true;
        }
      }
    }
    return false;
  }

  static void recordVerifiedMistake({
    required RiwayahMushafMeta meta,
    required RiwayahAyah ayah,
    required RecitationMistakeDetected outcome,
    required double confidence,
  }) {
    unawaited(
      QuranHifzAnalyticsStore.instance.recordMistake(
        QuranRecitationMistake(
          surah: ayah.surah,
          ayah: ayah.number,
          wordIndex: outcome.wordIdx,
          expectedText: outcome.expectedText,
          spokenText: outcome.spokenText,
          isAyahStartError: outcome.isAyahStartError,
          errorTitle: 'خطأ تسميع (${meta.rawiNameAr})',
        ),
        confidence: confidence,
        riwayahId: meta.mushafId,
        pageNumberOverride: ayah.pageNumber,
      ),
    );
  }
}
