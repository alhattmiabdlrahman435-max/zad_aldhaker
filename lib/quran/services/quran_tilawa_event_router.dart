import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import '../models/recitation_tracking_snapshot.dart';
import 'quran_recitation_session_history.dart';
import 'quran_review_controller.dart';
import 'quran_tilawa_metrics.dart';
import 'quran_voice_page_state.dart';

/// Routes [PositionEvent] and [CheckerEvent] streams from [Tilawa], enforcing
/// session generation, sequence ordering, mistake hold, backward recovery,
/// session-local Checker validation, and Dart latency instrumentation.
class QuranTilawaEventRouter {
  final QuranVoicePageState state;
  final Future<void> Function() onRestartSessionRequested;
  final QuranTilawaMetrics metrics = QuranTilawaMetrics();
  final QuranRecitationSessionHistory _history = QuranRecitationSessionHistory();

  final Map<String, QuranRecitationMistake> _activeMistakes = {};
  final Map<String, DateTime> _redWordsAt = {};
  QuranRecitationMistake? _lockedMistake;
  DateTime? _lockedMistakeAt;
  int? _jumpCandidateSurah;
  int? _jumpCandidateAyah;
  int _jumpHits = 0;
  bool _hasTrackedWordInSession = false;
  String _lastTilawaState = 'idle';
  int? _lastPositionTimeMs;
  int _lastEventWallUs = 0;
  int lastHandleLatencyUs = 0;

  QuranTilawaEventRouter({
    required this.state,
    required this.onRestartSessionRequested,
  });

  void clearLocks() {
    _activeMistakes.clear();
    _redWordsAt.clear();
    _history.clear();
    _lockedMistake = null;
    _lockedMistakeAt = null;
    _jumpCandidateSurah = null;
    _jumpCandidateAyah = null;
    _jumpHits = 0;
    _hasTrackedWordInSession = false;
    _lastTilawaState = 'idle';
    _lastPositionTimeMs = null;
    _lastEventWallUs = 0;
    state.ambiguousCandidatesNotifier.value = const [];
  }

  void handleEvent(
    TilawaEvent event, {
    required int sessionGen,
    required int seqId,
  }) {
    if (!state.shouldKeepListening || sessionGen != state.sessionGeneration) {
      return;
    }
    switch (event) {
      case PositionEvent p:
        handlePositionEvent(p, sessionGen: sessionGen, seqId: seqId);
        break;
      case CheckerEvent m:
        handleCheckerEvent(m, sessionGen: sessionGen);
        break;
      default:
        break;
    }
  }

  bool _isSessionInactive(int gen, RecitationTrackingSnapshot snap) =>
      gen != state.sessionGeneration ||
      snap.sessionGeneration != gen ||
      snap.trackingState == RecitationTrackingState.stopped ||
      snap.trackingState == RecitationTrackingState.paused ||
      snap.trackingState == RecitationTrackingState.error;

  void _recordCheckerRejection(
    int gen,
    String reason,
    CheckerEvent m,
    RecitationTrackingSnapshot snap,
  ) {
    if (!kDebugMode || !metrics.diagnostics.enabled) return;
    final loc = m.location;
    metrics.diagnostics.recordRejection(
      sessionGen: gen,
      seqId: -1,
      reason: reason,
      detail:
          'CHK ${m.state} ${m.errorClass} ${loc.surah}:${loc.ayah} w${loc.word} '
          'conf=${m.confidence.toStringAsFixed(2)} t=${m.timeMs.round()}ms '
          'gen=$gen/${state.sessionGeneration} '
          'passage=${state.describeActivePassage()} '
          'state=${snap.trackingState.name}/$_lastTilawaState',
    );
  }

  /// Validates session generation, declared passage, and live tracking context
  /// for a [CheckerEvent]. Returns `null` if valid, or the rejection reason.
  String? _validateCheckerContext(CheckerEvent m, int gen) {
    final snap = state.trackingSnapshotNotifier.value;
    if (_isSessionInactive(gen, snap)) return 'Stale Session';
    final loc = m.location;
    final locAyahIdx = state.pageAyahs.indexWhere(
      (e) => e.$1 == loc.surah && e.$2 == loc.ayah,
    );
    if (!state.isLocationInActivePassage(loc.surah, loc.ayah) ||
        locAyahIdx < 0) {
      return 'Passage Mismatch';
    }
    if (_lastTilawaState == 'lost' ||
        _lastTilawaState == 'ambiguous' ||
        snap.trackingState == RecitationTrackingState.ambiguousHold) {
      return 'Invalid Tracking Context';
    }
    final isAcquiringContext = _lastTilawaState == 'acquiring' ||
        snap.trackingState == RecitationTrackingState.acquiring ||
        (!_hasTrackedWordInSession &&
            snap.trackingState != RecitationTrackingState.tracking &&
            snap.trackingState != RecitationTrackingState.mistakeHold);
    if (isAcquiringContext) {
      final hasConfirmedInSurah = _hasTrackedWordInSession &&
          snap.lastConfirmedPosition != null &&
          snap.lastConfirmedPosition!.surah == loc.surah;
      final isValidDeclaredOnset =
          state.activePassageSurah == loc.surah &&
          locAyahIdx == state.cursorAyahIdx &&
          (m.state == 'confirmed' || m.due) &&
          m.confidence >= 0.60;
      if (!hasConfirmedInSurah && !isValidDeclaredOnset) {
        return 'Invalid Tracking Context';
      }
    }
    return null;
  }

  void handleCheckerEvent(CheckerEvent m, {int? sessionGen}) {
    final gen = sessionGen ?? state.sessionGeneration;
    final snap = state.trackingSnapshotNotifier.value;
    if (state.trackingOnlyNoMistakes) return;
    if (kDebugMode && metrics.diagnostics.enabled) {
      final loc = m.location;
      metrics.diagnostics.recordChecker(
        sessionGen: gen,
        summary: '${m.state} ${m.errorClass} ${loc.surah}:${loc.ayah} w${loc.word} (${m.confidence.toStringAsFixed(2)})',
      );
    }
    if (m.state == 'resolved') {
      if (_isSessionInactive(gen, snap)) {
        _recordCheckerRejection(gen, 'Stale Session', m, snap);
        return;
      }
      final removed = _activeMistakes.remove(m.id);
      if (removed != null) {
        if (_lockedMistake != null &&
            _lockedMistake!.surah == removed.surah &&
            _lockedMistake!.ayah == removed.ayah &&
            _lockedMistake!.wordIndex == removed.wordIndex) {
          _lockedMistake = null;
          _lockedMistakeAt = null;
        }
        state.onMistakeResolved?.call(
          removed.surah, removed.ayah, removed.wordIndex,
        );
      }
      return;
    }
    final rejectionReason = _validateCheckerContext(m, gen);
    if (rejectionReason != null) {
      _recordCheckerRejection(gen, rejectionReason, m, snap);
      return;
    }
    final loc = m.location;
    final locAyahIdx = state.pageAyahs.indexWhere(
      (e) => e.$1 == loc.surah && e.$2 == loc.ayah,
    );
    final histCheck = _history.validateCheckerLocation(
      surah: loc.surah,
      ayah: loc.ayah,
      wordIdx0: (loc.word - 1).clamp(0, 999),
      locAyahIdx: locAyahIdx,
      cursorAyahIdx: state.cursorAyahIdx,
      cursorWordIdx: state.cursorWordIdx,
    );
    if (!histCheck.isValid) {
      _recordCheckerRejection(
        gen, histCheck.rejectionReason ?? 'Invalid Position', m, snap,
      );
      return;
    }
    final isTajweed = isTajweedOrMaddErrorClass(m.errorClass);
    final mistake = state.buildVerifiedMistake(
      m,
      isTajweedOrMadd: isTajweed,
      lastPositionTimeMs: _lastPositionTimeMs,
      isDelayedConfirmation: histCheck.isDelayedConfirmation,
    );
    if (mistake == null) {
      if (m.state == 'uncertain' || (!state.strictHoldOnMistake && isTajweed)) {
        _activeMistakes.remove(m.id);
      }
      final reason = QuranRecitationSessionHistory.classifyFilteredMistakeReason(
        checkerState: m.state,
        due: m.due,
        strictHoldOnMistake: state.strictHoldOnMistake,
        isTajweedOrMadd: isTajweed,
        checkerTimeMs: m.timeMs,
        lastPositionTimeMs: _lastPositionTimeMs,
      );
      _recordCheckerRejection(gen, reason, m, snap);
      return;
    }
    _activeMistakes[m.id] = mistake;
    _redWordsAt['${mistake.surah}:${mistake.ayah}:${mistake.wordIndex}'] =
        DateTime.now();
    if (state.strictHoldOnMistake && !mistake.isDelayedConfirmation) {
      _lockedMistake = mistake;
      _lockedMistakeAt = DateTime.now();
    }
    if (kDebugMode && metrics.diagnostics.enabled) {
      metrics.diagnostics.recordCheckerAccepted(
        sessionGen: gen,
        summary:
            '${m.state} ${m.errorClass} ${loc.surah}:${loc.ayah} w${loc.word} '
            'conf=${m.confidence.toStringAsFixed(2)} t=${m.timeMs.round()}ms '
            'passage=${state.describeActivePassage()}'
            '${mistake.isDelayedConfirmation ? ' [delayed]' : ''}',
      );
    }
    state.onMistake?.call(mistake);
  }

  void handlePositionEvent(
    PositionEvent p, {
    int? sessionGen,
    int? seqId,
  }) {
    final sw = Stopwatch()..start();
    final nowWallUs = DateTime.now().microsecondsSinceEpoch;
    final interEventDeltaUs =
        _lastEventWallUs == 0 ? 0 : (nowWallUs - _lastEventWallUs);
    _lastEventWallUs = nowWallUs;

    final gen = sessionGen ?? state.sessionGeneration;
    final seq = seqId ?? state.allocateSequenceId(gen);
    if (gen != state.sessionGeneration) {
      if (kDebugMode && metrics.diagnostics.enabled) {
        metrics.diagnostics.recordRejection(
          sessionGen: gen, seqId: seq ?? -1, reason: 'Stale Session',
          detail: 'PositionEvent gen=$gen != ${state.sessionGeneration}',
        );
      }
      return;
    }
    if (seq == null || state.isStaleOrOutOfOrder(eventGen: gen, seqId: seq)) {
      if (kDebugMode && metrics.diagnostics.enabled) {
        metrics.diagnostics.recordRejection(
          sessionGen: gen, seqId: seq ?? -1, reason: 'Out of Order',
          detail: 'seq=$seq <= last=${state.lastAppliedSequenceId}',
        );
      }
      return;
    }
    final topObs = p.observed.firstOrNull;
    _lastTilawaState = p.state;
    if (kDebugMode && metrics.diagnostics.enabled) {
      final s = topObs == null
          ? 'none'
          : '${topObs.word.surah}:${topObs.word.ayah} w${topObs.word.word} (${topObs.confidence.toStringAsFixed(2)})';
      metrics.diagnostics.recordPosition(
        sessionGen: gen, seqId: seq, rawState: p.state, summary: s,
      );
    }

    final resStart = sw.elapsedMicroseconds;
    final resolved = state.resolvePositionTarget(p);
    final resUs = sw.elapsedMicroseconds - resStart;

    if (resolved.ambiguous) {
      if (kDebugMode && metrics.diagnostics.enabled) {
        final reason = p.state == 'ambiguous' ? 'Ambiguous' : 'Low Confidence';
        metrics.diagnostics.recordRejection(
          sessionGen: gen, seqId: seq, reason: reason,
          detail: '${p.state} conf=${topObs?.confidence.toStringAsFixed(2) ?? '-'}',
        );
      }
      state.markSequenceApplied(gen, seq);
      state.updateTrackingSnapshot(
        state.trackingSnapshotNotifier.value.copyWith(
          sessionGeneration: gen,
          sequenceId: seq,
          trackingState: RecitationTrackingState.ambiguousHold,
        ),
      );
      lastHandleLatencyUs = sw.elapsedMicroseconds;
      return;
    }
    if (resolved.ayahIdx == null || resolved.top == null) {
      if (kDebugMode && metrics.diagnostics.enabled) {
        final reason = topObs == null
            ? 'Invalid Position'
            : (!state.singleAyahVoiceGate && topObs.confidence < 0.72
                ? 'Low Confidence'
                : 'Invalid Position');
        metrics.diagnostics.recordRejection(
          sessionGen: gen, seqId: seq, reason: reason,
          detail: '${p.state} ${topObs?.word.surah ?? '-'}:${topObs?.word.ayah ?? '-'} conf=${topObs?.confidence.toStringAsFixed(2) ?? '-'}',
        );
      }
      lastHandleLatencyUs = sw.elapsedMicroseconds;
      return;
    }
    state.markSequenceApplied(gen, seq);
    final ayahIdx = resolved.ayahIdx!;
    final wordRef = resolved.top!.word;
    final conf = resolved.top!.confidence;

    if (ayahIdx != state.cursorAyahIdx) {
      if (state.singleAyahVoiceGate) return;
      if (state.strictHoldOnMistake &&
          _lockedMistake != null &&
          ayahIdx > state.cursorAyahIdx) {
        return;
      }

      final curTotal = state.cursorAyahIdx < state.pageReadableWords.length
          ? state.pageReadableWords[state.cursorAyahIdx].length
          : 0;
      final pastHalfCurrent = curTotal > 0 &&
          (curTotal <= 3 || state.cursorWordIdx >= (curTotal ~/ 2));
      final isSequentialNext = _hasTrackedWordInSession &&
          ayahIdx == state.cursorAyahIdx + 1 &&
          curTotal > 0 &&
          (state.cursorWordIdx >= (curTotal - 1).clamp(0, 999) ||
              (pastHalfCurrent && wordRef.word <= 3 && conf >= 0.08));

      if (isSequentialNext) {
        final prevTotal = state.pageReadableWords[state.cursorAyahIdx].length;
        if (state.cursorWordIdx < prevTotal) {
          final prevPair = state.pageAyahs[state.cursorAyahIdx];
          state.onWordRecited?.call(prevPair.$1, prevPair.$2, prevTotal, prevTotal, false);
        }
        _jumpCandidateSurah = null;
        _jumpCandidateAyah = null;
        _jumpHits = 0;
      } else {
        if (_hasTrackedWordInSession && conf < 0.08) {
          if (kDebugMode && metrics.diagnostics.enabled) {
            metrics.diagnostics.recordRejection(
              sessionGen: gen,
              seqId: seq,
              reason: 'Low Confidence',
              detail:
                  'cross-ayah ${p.state} ${wordRef.surah}:${wordRef.ayah} '
                  'w${wordRef.word} conf=${conf.toStringAsFixed(2)}',
            );
          }
          lastHandleLatencyUs = sw.elapsedMicroseconds;
          return;
        }
        final isAdjacent = (ayahIdx - state.cursorAyahIdx).abs() <= 1;
        final confidentJump = !_hasTrackedWordInSession ||
            (p.state == 'locked' && conf >= 0.35) ||
            conf >= 0.65 ||
            (isAdjacent && conf >= 0.45) ||
            (ayahIdx < state.cursorAyahIdx &&
                wordRef.word <= 2 &&
                conf >= 0.25);
        if (!confidentJump) {
          _jumpHits = (_jumpCandidateSurah == wordRef.surah &&
                  _jumpCandidateAyah == wordRef.ayah)
              ? _jumpHits + 1
              : 1;
          _jumpCandidateSurah = wordRef.surah;
          _jumpCandidateAyah = wordRef.ayah;
          if (_jumpHits < 2) return;
        }
        _jumpCandidateSurah = null;
        _jumpCandidateAyah = null;
        _jumpHits = 0;
      }
    } else {
      _jumpCandidateSurah = null;
      _jumpCandidateAyah = null;
      _jumpHits = 0;
    }

    if (state.strictHoldOnMistake && _lockedMistake != null) {
      final lm = _lockedMistake!;
      final isBeforeMistake = wordRef.surah < lm.surah ||
          (wordRef.surah == lm.surah && wordRef.ayah < lm.ayah) ||
          (wordRef.surah == lm.surah &&
              wordRef.ayah == lm.ayah &&
              wordRef.word < lm.wordIndex + 1);
      if (!isBeforeMistake) {
        final heldLongEnough = _lockedMistakeAt != null &&
            DateTime.now().difference(_lockedMistakeAt!).inMilliseconds >= 600;
        final isMistakenWordOrNext = wordRef.surah == lm.surah &&
            wordRef.ayah == lm.ayah &&
            (wordRef.word == lm.wordIndex + 1 ||
                wordRef.word == lm.wordIndex + 2);
        if (!isMistakenWordOrNext || !heldLongEnough) return;
        _lockedMistake = null;
        _lockedMistakeAt = null;
        state.onMistakeResolved?.call(lm.surah, lm.ayah, lm.wordIndex);
      }
    }

    final readableWords = state.pageReadableWords[ayahIdx];
    final totalWords = readableWords.length;
    if (totalWords == 0) return;
    final wordIdx0 = (wordRef.word - 1).clamp(0, totalWords - 1);
    final redKey = '${wordRef.surah}:${wordRef.ayah}:$wordIdx0';
    final flaggedAt = _redWordsAt[redKey];
    final returnedToWord = ayahIdx < state.cursorAyahIdx || wordIdx0 < state.cursorWordIdx;
    if (flaggedAt != null &&
        returnedToWord &&
        DateTime.now().difference(flaggedAt).inMilliseconds >= 650) {
      _redWordsAt.remove(redKey);
      state.onMistakeResolved?.call(wordRef.surah, wordRef.ayah, wordIdx0);
    }

    final revealedCount = wordRef.word.clamp(1, totalWords);
    final ayahCompleted = revealedCount >= totalWords;
    final isLastOnPage = ayahCompleted && ayahIdx == state.pageAyahs.length - 1;
    _hasTrackedWordInSession = true;
    _lastPositionTimeMs = p.timeMs.round();
    _history.recordVisitedWord(
      surah: wordRef.surah,
      ayah: wordRef.ayah,
      wordIndex: wordIdx0,
      seqId: seq,
      audioTimeMs: _lastPositionTimeMs!,
    );
    if (ayahCompleted && !state.singleAyahVoiceGate) {
      state.cursorAyahIdx = (ayahIdx + 1).clamp(0, state.pageAyahs.length);
      state.cursorWordIdx = 0;
    } else {
      state.cursorAyahIdx = ayahIdx;
      state.cursorWordIdx = ayahCompleted ? totalWords : revealedCount;
    }

    final startSlice = (revealedCount - 4).clamp(0, totalWords);
    state.transcriptNotifier.value =
        readableWords.sublist(startSlice, revealedCount).join(' ');

    final uiStart = sw.elapsedMicroseconds;
    state.onWordRecited?.call(
      wordRef.surah, wordRef.ayah, revealedCount, totalWords, isLastOnPage,
    );
    final uiUs = sw.elapsedMicroseconds - uiStart;

    final snapStart = sw.elapsedMicroseconds;
    state.recordTrackedWordSnapshot(
      sessionGen: gen, seqId: seq, eventState: p.state,
      surah: wordRef.surah, ayah: wordRef.ayah, wordIndex: wordIdx0,
      confidence: conf, activeMistake: _lockedMistake,
    );
    final snapUs = sw.elapsedMicroseconds - snapStart;

    lastHandleLatencyUs = sw.elapsedMicroseconds;
    if (kDebugMode && metrics.diagnostics.enabled) {
      metrics.diagnostics.recordPositionAccepted(
        sessionGen: gen,
        seqId: seq,
        summary:
            '${p.state} ${wordRef.surah}:${wordRef.ayah} w${wordRef.word} '
            'conf=${conf.toStringAsFixed(2)} t=${p.timeMs.round()}ms',
      );
    }
    metrics.record(
      TrackingLatencySample(
        sessionGeneration: gen,
        sequenceId: seq,
        audioTimeMs: p.timeMs,
        interEventDeltaUs: interEventDeltaUs,
        dartHandleUs: lastHandleLatencyUs,
        resolveUs: resUs,
        snapshotUs: snapUs,
        uiHandlerUs: uiUs,
      ),
    );

    if (!state.trackingOnlyNoMistakes && ayahCompleted &&
        !state.singleAyahVoiceGate && !isLastOnPage &&
        state.cursorAyahIdx < state.pageAyahs.length &&
        state.pageAyahs[state.cursorAyahIdx].$1 != wordRef.surah) {
      unawaited(onRestartSessionRequested());
    }
  }

  static bool isTajweedOrMaddErrorClass(String errorClass) =>
      QuranRecitationSessionHistory.isTajweedOrMaddErrorClass(errorClass);
}
