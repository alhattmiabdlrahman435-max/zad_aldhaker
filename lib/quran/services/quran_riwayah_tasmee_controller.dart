import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/quran_models.dart';
import '../models/quran_riwayah_mushaf_models.dart';
import 'quran_hifz_analytics_store.dart';
import 'quran_recitation_matcher.dart';
import 'quran_riwayah_mushaf_store.dart';
import 'quran_riwayah_tasmee_checkpoint.dart';
import 'quran_riwayah_tasmee_stt.dart';
import 'quran_storage_service.dart';

export 'quran_riwayah_tasmee_checkpoint.dart'
    show RiwayahEvalFeedback, RiwayahEvalStatus;

/// Independent Tasmee, Memorization Review, and Word-Aware Voice Tracking
/// controller for non-Hafs Riwayat.
/// - Tracks skipped words, repeated words, mistakes, long pauses, and word peek.
/// - Persists session checkpoints per `mushafId` so users resume after restart.
/// - Keeps protected Hafs controllers 100% untouched.
class QuranRiwayahTasmeeController extends ChangeNotifier {
  static final QuranRiwayahTasmeeController instance =
      QuranRiwayahTasmeeController();

  final RiwayahSpeechListener _speech = RiwayahSpeechListener();
  Timer? _pauseTimer;

  RiwayahMushafMeta? _meta;
  int _pageNumber = 1;
  List<RiwayahAyah> _pageAyahs = const [];
  List<List<String>> _normWords = const [];
  List<List<String>> _readableWords = const [];

  bool _isActive = false;
  bool _disposed = false;
  bool _awaitingTestAudio = false;
  bool _hideAyahs = true;
  int _stateVersion = 0;
  QuranReviewMode _reviewMode = QuranReviewMode.off;
  bool _longPauseDetected = false;
  int _cursorAyahIdx = 0;
  int _cursorWordIdx = 0;
  int _peekedWordsInAyah = 0;
  int _processedSpokenCount = 0;
  String? _lastTailToken;
  int _mistakesCount = 0;
  int _skippedWordsCount = 0;
  int _repeatedWordsCount = 0;
  int _uncertainCount = 0;
  final Set<String> _revealedKeys = <String>{};
  final Set<int> _skippedIndicesInAyah = <int>{};
  final Set<int> _mistakenIndicesInAyah = <int>{};
  RiwayahEvalFeedback? _lastFeedback;
  String? _statusMessage;

  void Function(int nextPage)? onAutoTurnPage;
  void Function(RiwayahAyah completedAyah)? onTestAyahCompletedForAudio;

  bool get isActive => _isActive;
  bool get isListening => _speech.isListening;
  bool get awaitingTestAudio => _awaitingTestAudio;
  bool get hideAyahs => _hideAyahs;
  int get stateVersion => _stateVersion;
  QuranReviewMode get reviewMode => _reviewMode;
  RiwayahMushafMeta? get activeMeta => _meta;
  bool get longPauseDetected => _longPauseDetected;
  int get pageNumber => _pageNumber;
  int get cursorAyahIndex => _cursorAyahIdx;
  int get cursorWordIndex => _cursorWordIdx;
  int get peekedWordsInAyah => _peekedWordsInAyah;
  int get mistakesCount => _mistakesCount;
  int get skippedWordsCount => _skippedWordsCount;
  int get repeatedWordsCount => _repeatedWordsCount;
  int get uncertainCount => _uncertainCount;
  int get totalPageAyahs => _pageAyahs.length;
  int get revealedCount => _revealedKeys.length;
  Set<String> get revealedAyahKeys => Set.unmodifiable(_revealedKeys);
  Set<int> get skippedIndicesInAyah => Set.unmodifiable(_skippedIndicesInAyah);
  Set<int> get mistakenIndicesInAyah => Set.unmodifiable(_mistakenIndicesInAyah);
  RiwayahEvalFeedback? get lastFeedback => _lastFeedback;
  String? get statusMessage => _statusMessage;

  ({int surah, int ayah})? get activeCursorAyah {
    if (!_isActive || _cursorAyahIdx < 0 || _cursorAyahIdx >= _pageAyahs.length) {
      return null;
    }
    final a = _pageAyahs[_cursorAyahIdx];
    return (surah: a.surah, ayah: a.number);
  }

  List<String> get activeAyahWords {
    if (!_isActive ||
        _cursorAyahIdx < 0 ||
        _cursorAyahIdx >= _readableWords.length) {
      return const [];
    }
    return _readableWords[_cursorAyahIdx];
  }

  /// Number of words in the active ayah that may be displayed right now:
  /// full ayah when visible/revealed, or progressive recited+peeked prefix when masked.
  int get visibleWordCountInActiveAyah {
    final words = activeAyahWords;
    if (words.isEmpty) return 0;
    final cur = activeCursorAyah;
    if (!_hideAyahs ||
        (cur != null && _revealedKeys.contains('${cur.surah}:${cur.ayah}'))) {
      return words.length;
    }
    return (_cursorWordIdx + _peekedWordsInAyah).clamp(0, words.length);
  }

  void _notifySafe() {
    _stateVersion++;
    if (!_disposed) notifyListeners();
  }

  void _resetPauseTimer() {
    _pauseTimer?.cancel();
    _longPauseDetected = false;
    if (_speech.isListening) {
      _pauseTimer = Timer(const Duration(seconds: 6), () {
        if (_speech.isListening && !_disposed) {
          _longPauseDetected = true;
          _statusMessage = 'توقف طويل — يمكنك الاستكمال أو كشف كلمة واحدة.';
          _notifySafe();
        }
      });
    }
  }

  void bindPage(
    RiwayahMushafMeta meta,
    int pageNumber, {
    bool? hideAyahs,
    QuranReviewMode? mode,
    List<RiwayahAyah>? ayahsOverride,
    bool persistCheckpoint = true,
  }) {
    _meta = meta;
    _pageNumber = pageNumber;
    if (mode != null) _reviewMode = mode;
    if (hideAyahs != null) _hideAyahs = hideAyahs;
    if (_reviewMode == QuranReviewMode.off) {
      _reviewMode = _hideAyahs
          ? QuranReviewMode.revealWithUserVoice
          : QuranReviewMode.voiceFollowOnly;
    }
    _pageAyahs = ayahsOverride ??
        QuranRiwayahMushafStore.instance.getPageAyahs(pageNumber);
    final aligned = _pageAyahs
        .map((a) => RiwayahAyahWordAligner.align(a.text))
        .toList(growable: false);
    _normWords = aligned.map((e) => e.normalized).toList(growable: false);
    _readableWords = aligned.map((e) => e.readable).toList(growable: false);
    _cursorAyahIdx = 0;
    _cursorWordIdx = 0;
    _peekedWordsInAyah = 0;
    _processedSpokenCount = 0;
    _lastTailToken = null;
    _awaitingTestAudio = false;
    _longPauseDetected = false;
    _revealedKeys.clear();
    _skippedIndicesInAyah.clear();
    _mistakenIndicesInAyah.clear();
    _lastFeedback = null;
    _isActive = true;
    if (persistCheckpoint) unawaited(saveCheckpoint());
    _notifySafe();
  }

  void setHideAyahs(bool hide) {
    if (_hideAyahs == hide) return;
    _hideAyahs = hide;
    unawaited(saveCheckpoint());
    _notifySafe();
  }

  /// Reveals one additional word of the current ayah without unmasking the rest.
  String? peekNextWord() {
    final words = activeAyahWords;
    if (words.isEmpty) return null;
    final nextIdx = (_cursorWordIdx + _peekedWordsInAyah).clamp(0, words.length - 1);
    _peekedWordsInAyah = (_peekedWordsInAyah + 1).clamp(1, words.length);
    final word = words[nextIdx];
    _statusMessage = 'تلميح كلمة: «$word»';
    unawaited(saveCheckpoint());
    _notifySafe();
    return word;
  }

  void revealSpecificAyah(int surah, int ayah, {bool moveCursor = false}) {
    if (!_isActive) return;
    _revealedKeys.add('$surah:$ayah');
    if (moveCursor) {
      final idx = _pageAyahs.indexWhere((a) => a.surah == surah && a.number == ayah);
      if (idx >= 0) {
        _cursorAyahIdx = idx;
        _cursorWordIdx = 0;
        _peekedWordsInAyah = 0;
        _skippedIndicesInAyah.clear();
        _mistakenIndicesInAyah.clear();
      }
    }
    unawaited(saveCheckpoint());
    _notifySafe();
  }

  void resetCurrentPage() {
    if (!_isActive || _meta == null) return;
    bindPage(_meta!, _pageNumber, hideAyahs: _hideAyahs, mode: _reviewMode);
  }

  void peekNextAyah() {
    if (_pageAyahs.isEmpty) return;
    final a = _pageAyahs[_cursorAyahIdx.clamp(0, _pageAyahs.length - 1)];
    _revealedKeys.add('${a.surah}:${a.number}');
    unawaited(saveCheckpoint());
    _notifySafe();
  }

  void previousAyah() { if (_isActive && _cursorAyahIdx > 0) _moveAyahCursor(_cursorAyahIdx - 1); }
  void nextAyah() { if (_isActive && _cursorAyahIdx + 1 < _pageAyahs.length) _moveAyahCursor(_cursorAyahIdx + 1); }

  void _moveAyahCursor(int nextIdx) {
    _cursorAyahIdx = nextIdx;
    _cursorWordIdx = 0;
    _peekedWordsInAyah = 0;
    _skippedIndicesInAyah.clear();
    _mistakenIndicesInAyah.clear();
    unawaited(saveCheckpoint());
    _notifySafe();
  }

  Future<bool> startListening() async {
    if (!_isActive || _meta == null || _pageAyahs.isEmpty) return false;
    _awaitingTestAudio = false;
    _processedSpokenCount = 0;
    _lastTailToken = null;
    _statusMessage = 'يستمع لتلاوة ${_meta!.rawiNameAr}...';
    final ok = await _speech.start(
      canContinue: () => _isActive && !_awaitingTestAudio && !_disposed,
      onTranscript: (words, conf) => processTranscript(words, confidence: conf),
      onStatusChanged: (err) {
        if (err != null) {
          _statusMessage = err;
        } else if (_speech.isListening && _meta != null) {
          _processedSpokenCount = 0;
          _lastTailToken = null;
          _statusMessage = 'يستمع لتلاوة ${_meta!.rawiNameAr}...';
          _resetPauseTimer();
        }
        _notifySafe();
      },
    );
    if (ok) _resetPauseTimer();
    _notifySafe();
    return ok;
  }

  Future<void> stopListening({bool keepUserIntent = false}) async {
    _pauseTimer?.cancel();
    await _speech.stop(keepUserIntent: keepUserIntent);
    _longPauseDetected = false;
    if (!keepUserIntent) _statusMessage = null;
    _notifySafe();
  }

  Future<void> resumeAfterTestAudio() async {
    if (!_isActive || !_awaitingTestAudio) return;
    _awaitingTestAudio = false;
    _cursorAyahIdx++;
    _cursorWordIdx = 0;
    _peekedWordsInAyah = 0;
    _skippedIndicesInAyah.clear();
    _mistakenIndicesInAyah.clear();
    if (_cursorAyahIdx >= _pageAyahs.length && _meta != null && _pageNumber < _meta!.totalPages) {
      onAutoTurnPage?.call(_pageNumber + 1);
    }
    _notifySafe();
    if (_speech.userWantsListening && _reviewMode.usesVoiceMic) await startListening();
  }

  @visibleForTesting
  void processTranscript(String transcript, {double confidence = 0.85}) {
    if (!_isActive || _pageAyahs.isEmpty || _awaitingTestAudio) return;
    final tokens = QuranRecitationMatcher.tokenize(transcript);
    if (tokens.isEmpty) return;
    if (tokens.length < _processedSpokenCount) {
      _processedSpokenCount = 0;
      _lastTailToken = null;
    }
    int startIdx = _processedSpokenCount;
    if (tokens.length == _processedSpokenCount) {
      if (tokens.last == _lastTailToken) return;
      startIdx = (tokens.length - 1).clamp(0, tokens.length);
    }

    final allowMistakes = _reviewMode != QuranReviewMode.voiceFollowOnly;
    _resetPauseTimer();
    int i = startIdx;
    while (i < tokens.length && _cursorAyahIdx < _pageAyahs.length && !_awaitingTestAudio) {
      final spoken = tokens[i];
      final nextSpoken = (i + 1 < tokens.length) ? tokens[i + 1] : null;
      final currentAyah = _pageAyahs[_cursorAyahIdx];
      final ayahWords = _normWords[_cursorAyahIdx];

      if (_cursorWordIdx > 0 &&
          _cursorWordIdx - 1 < ayahWords.length &&
          QuranRecitationMatcher.wordsMatch(spoken, ayahWords[_cursorWordIdx - 1])) {
        _repeatedWordsCount++;
        _lastFeedback = RiwayahEvalFeedback(
          status: RiwayahEvalStatus.repeated, surah: currentAyah.surah,
          ayah: currentAyah.number, expectedText: '', spokenText: spoken,
          messageAr: 'تكرار كلمة سابقة — استكمل القراءة.',
        );
        i++;
        continue;
      }

      // 1. Standard Riwayah-text alignment
      final prevWordIdx = _cursorWordIdx;
      final outcome = QuranRecitationMatcher.evaluateWord(
        spokenWord: spoken,
        nextSpokenWord: nextSpoken,
        pageNormalizedAyahWords: _normWords,
        pageReadableAyahWords: _readableWords,
        cursorAyahIdx: _cursorAyahIdx,
        cursorWordIdx: _cursorWordIdx,
        allowMistakeReport: allowMistakes,
      );

      if (outcome is RecitationWordMatched) {
        final skipped = (outcome.ayahIdx == _cursorAyahIdx)
            ? (outcome.newWordIdx - 1 - prevWordIdx)
            : 0;
        if (skipped > 0) {
          _skippedWordsCount += skipped;
          for (int k = prevWordIdx; k < outcome.newWordIdx - 1; k++) {
            _skippedIndicesInAyah.add(k);
          }
        }
        _advanceMatched(outcome, hadSkipped: skipped > 0);
        i += outcome.consumedSpokenCount;
        continue;
      }

      // 2. Check documented Qiraat variants for this Rawi before flagging mistake
      if (RiwayahSpeechListener.matchesDocumentedRawiVariant(
        _meta,
        currentAyah,
        spoken,
      )) {
        final nextWord = _cursorWordIdx + 1;
        _advanceMatched(
          RecitationWordMatched(
            ayahIdx: _cursorAyahIdx,
            newWordIdx: nextWord,
            ayahCompleted: nextWord >= ayahWords.length,
          ),
        );
        i++;
        continue;
      }

      if (outcome is RecitationMistakeDetected) {
        if (confidence < 0.72) {
          _uncertainCount++;
          _lastFeedback = RiwayahEvalFeedback(
            status: RiwayahEvalStatus.uncertain, surah: currentAyah.surah,
            ayah: currentAyah.number, expectedText: outcome.expectedText,
            spokenText: outcome.spokenText,
            messageAr: 'موضع غير مؤكد صوتياً — أعد القراءة بوضوح (لم يُسجّل كخطأ).',
          );
        } else {
          _mistakesCount++;
          _mistakenIndicesInAyah.add(outcome.wordIdx);
          _lastFeedback = RiwayahEvalFeedback(
            status: RiwayahEvalStatus.genuineMistake, surah: currentAyah.surah,
            ayah: currentAyah.number, expectedText: outcome.expectedText,
            spokenText: outcome.spokenText,
            messageAr: 'ملاحظة تسميع (${_meta?.rawiNameAr ?? ''}): المتوقع «${outcome.expectedText}»',
          );
          if (_meta != null) {
            RiwayahSpeechListener.recordVerifiedMistake(
              meta: _meta!,
              ayah: currentAyah,
              outcome: outcome,
              confidence: confidence,
            );
          }
        }
      }
      i++;
    }
    _processedSpokenCount = tokens.length;
    _lastTailToken = tokens.last;
    unawaited(saveCheckpoint());
    _notifySafe();
  }

  void _advanceMatched(RecitationWordMatched matched, {bool hadSkipped = false}) {
    final a = _pageAyahs[matched.ayahIdx];
    if (matched.ayahCompleted || !_hideAyahs) {
      _revealedKeys.add('${a.surah}:${a.number}');
    }
    _peekedWordsInAyah = 0;
    _lastFeedback = RiwayahEvalFeedback(
      status: hadSkipped ? RiwayahEvalStatus.skipped : RiwayahEvalStatus.matched,
      surah: a.surah, ayah: a.number, expectedText: '', spokenText: '',
      messageAr: hadSkipped
          ? 'تم تجاوز كلمة في الآية ${a.number} مع استمرار المتابعة'
          : 'متابعة صحيحة • الآية ${a.number}',
    );
    if (matched.ayahCompleted) {
      if (_reviewMode == QuranReviewMode.testBeforeAudio &&
          onTestAyahCompletedForAudio != null) {
        _cursorAyahIdx = matched.ayahIdx;
        _cursorWordIdx = _normWords[matched.ayahIdx].length;
        _awaitingTestAudio = true;
        _statusMessage = 'أحسنت! استمع لتلاوة ${_meta?.rawiNameAr ?? ''}...';
        unawaited(stopListening(keepUserIntent: true));
        onTestAyahCompletedForAudio!.call(a);
        return;
      }
      _cursorAyahIdx = matched.ayahIdx + 1;
      _cursorWordIdx = 0;
      _skippedIndicesInAyah.clear();
      _mistakenIndicesInAyah.clear();
      if (_cursorAyahIdx >= _pageAyahs.length &&
          _meta != null &&
          _pageNumber < _meta!.totalPages) {
        onAutoTurnPage?.call(_pageNumber + 1);
      }
    } else {
      _cursorAyahIdx = matched.ayahIdx;
      _cursorWordIdx = matched.newWordIdx;
    }
  }

  Future<void> saveCheckpoint() async {
    final meta = _meta;
    if (!_isActive || meta == null) return;
    await RiwayahTasmeeCheckpoint.save(
      meta.mushafId,
      RiwayahTasmeeCheckpoint(
        page: _pageNumber, ayahIdx: _cursorAyahIdx, wordIdx: _cursorWordIdx,
        hideAyahs: _hideAyahs, mistakes: _mistakesCount,
        skipped: _skippedWordsCount, repeated: _repeatedWordsCount,
        revealed: _revealedKeys.toList(),
      ),
    );
  }

  Future<bool> restoreCheckpoint(RiwayahMushafMeta meta, {List<RiwayahAyah>? ayahsOverride}) async {
    final ckpt = await RiwayahTasmeeCheckpoint.load(meta.mushafId);
    if (ckpt == null) return false;
    bindPage(meta, ckpt.page, hideAyahs: ckpt.hideAyahs, ayahsOverride: ayahsOverride, persistCheckpoint: false);
    _cursorAyahIdx = ckpt.ayahIdx.clamp(0, _pageAyahs.length);
    _cursorWordIdx = ckpt.wordIdx;
    _mistakesCount = ckpt.mistakes;
    _skippedWordsCount = ckpt.skipped;
    _repeatedWordsCount = ckpt.repeated;
    _revealedKeys..clear()..addAll(ckpt.revealed);
    _notifySafe();
    return true;
  }

  Future<QuranPageMastery?> finishAndSaveSession() async {
    await stopListening();
    final meta = _meta;
    if (!_isActive || meta == null) return null;

    QuranPageMastery? mastery;
    if (_revealedKeys.isNotEmpty && _pageAyahs.isNotEmpty) {
      mastery = await QuranStorageService.recordPageMasterySession(
        pageNumber: _pageNumber, revealedAyahs: _revealedKeys.length,
        totalAyahs: _pageAyahs.length, mistakesCount: _mistakesCount,
        riwayahId: meta.mushafId,
      );
      await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
        cardType: 'page', pageNumber: _pageNumber,
        surah: _pageAyahs.first.surah, ayah: _pageAyahs.first.number,
        accuracyPct: mastery.lastAccuracyPct, mistakesCount: _mistakesCount,
        riwayahId: meta.mushafId,
      );
    }

    await RiwayahTasmeeCheckpoint.clear(meta.mushafId);
    _isActive = false;
    _reviewMode = QuranReviewMode.off;
    _revealedKeys.clear();
    _lastFeedback = null;
    _notifySafe();
    return mastery;
  }

  @override
  void dispose() { _disposed = true; _pauseTimer?.cancel(); _speech.dispose(); super.dispose(); }
}
