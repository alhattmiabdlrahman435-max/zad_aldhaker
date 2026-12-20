/// Session-local record of a legitimately tracked ayah during the active
/// recitation generation, used to validate delayed [CheckerEvent] confirmations
/// without relying on [CheckerEvent.timeMs] (which is emission time, not
/// spoken-word time).
class VisitedAyahRecord {
  final int surah;
  final int ayah;
  final int firstSeqId;
  int lastSeqId;
  int maxWordIndexReached;
  int lastAudioTimeMs;
  DateTime lastWallClock;

  VisitedAyahRecord({
    required this.surah,
    required this.ayah,
    required this.firstSeqId,
    required this.lastSeqId,
    required this.maxWordIndexReached,
    required this.lastAudioTimeMs,
    required this.lastWallClock,
  });
}

/// Result of validating a [CheckerEvent]'s location against session-local
/// recitation history and current cursor window.
class CheckerHistoryValidation {
  final bool isValid;
  final bool isDelayedConfirmation;
  final String? rejectionReason;

  const CheckerHistoryValidation.accepted({this.isDelayedConfirmation = false})
      : isValid = true,
        rejectionReason = null;

  const CheckerHistoryValidation.rejected(this.rejectionReason)
      : isValid = false,
        isDelayedConfirmation = false;
}

/// Maintains bounded, session-local recitation history for the current
/// `sessionGeneration`. Cleared automatically on session stop/restart.
class QuranRecitationSessionHistory {
  static const int maxDelayedAyahSpan = 1;
  static const int maxDelayedAudioAgeMs = 2500;
  static const int maxNewAyahOpeningWords = 2;

  final Map<String, VisitedAyahRecord> _visited = <String, VisitedAyahRecord>{};
  int _latestPositionAudioTimeMs = 0;

  int get latestPositionAudioTimeMs => _latestPositionAudioTimeMs;
  int get visitedAyahCount => _visited.length;

  static String _key(int surah, int ayah) => '$surah:$ayah';

  void clear() {
    _visited.clear();
    _latestPositionAudioTimeMs = 0;
  }

  /// Records a genuinely tracked word position in the current session.
  void recordVisitedWord({
    required int surah,
    required int ayah,
    required int wordIndex,
    required int seqId,
    required int audioTimeMs,
  }) {
    final now = DateTime.now();
    if (audioTimeMs > _latestPositionAudioTimeMs) {
      _latestPositionAudioTimeMs = audioTimeMs;
    }
    final key = _key(surah, ayah);
    final existing = _visited[key];
    if (existing == null) {
      _visited[key] = VisitedAyahRecord(
        surah: surah,
        ayah: ayah,
        firstSeqId: seqId,
        lastSeqId: seqId,
        maxWordIndexReached: wordIndex,
        lastAudioTimeMs: audioTimeMs,
        lastWallClock: now,
      );
    } else {
      existing.lastSeqId = seqId;
      if (wordIndex > existing.maxWordIndexReached) {
        existing.maxWordIndexReached = wordIndex;
      }
      if (audioTimeMs >= existing.lastAudioTimeMs) {
        existing.lastAudioTimeMs = audioTimeMs;
      }
      existing.lastWallClock = now;
    }
  }

  VisitedAyahRecord? getVisit(int surah, int ayah) =>
      _visited[_key(surah, ayah)];

  /// Validates whether a [CheckerEvent] at `(surah, ayah, wordIdx0)` belongs to
  /// either the active cursor context or a recently visited ayah in this session.
  CheckerHistoryValidation validateCheckerLocation({
    required int surah,
    required int ayah,
    required int wordIdx0,
    required int locAyahIdx,
    required int cursorAyahIdx,
    required int cursorWordIdx,
  }) {
    // Current ayah or opening words of next ayah (TRK-13: CheckerEvent right before PositionEvent)
    if (locAyahIdx == cursorAyahIdx) {
      return const CheckerHistoryValidation.accepted();
    }
    if (locAyahIdx == cursorAyahIdx + 1) {
      if (wordIdx0 <= 1) {
        return const CheckerHistoryValidation.accepted();
      }
      return const CheckerHistoryValidation.rejected('Out of Cursor Window');
    }
    if (locAyahIdx > cursorAyahIdx + 1) {
      return const CheckerHistoryValidation.rejected('Out of Cursor Window');
    }

    // Earlier ayah (locAyahIdx < cursorAyahIdx): allow ONLY immediate
    // next-word transition confirmation for the tail of the immediately
    // preceding ayah while the reciter is still at the opening of the new ayah.
    final visit = getVisit(surah, ayah);
    if (visit == null) {
      return const CheckerHistoryValidation.rejected('Unvisited Position');
    }
    final ayahSpan = cursorAyahIdx - locAyahIdx;
    if (ayahSpan > maxDelayedAyahSpan ||
        cursorWordIdx > maxNewAyahOpeningWords ||
        wordIdx0 < visit.maxWordIndexReached - 1) {
      return const CheckerHistoryValidation.rejected('Stale Position');
    }
    if (_latestPositionAudioTimeMs > 0 && visit.lastAudioTimeMs > 0) {
      final audioAgeMs = _latestPositionAudioTimeMs - visit.lastAudioTimeMs;
      if (audioAgeMs > maxDelayedAudioAgeMs) {
        return const CheckerHistoryValidation.rejected('Stale Position');
      }
    }
    return const CheckerHistoryValidation.accepted(isDelayedConfirmation: true);
  }

  static bool isTajweedOrMaddErrorClass(String errorClass) =>
      errorClass == 'madd_natural' ||
      errorClass == 'ghunna' ||
      errorClass == 'qalqalah' ||
      errorClass == 'tafkheem' ||
      errorClass.startsWith('consonant_');

  static String classifyFilteredMistakeReason({
    required String checkerState,
    required bool due,
    required bool strictHoldOnMistake,
    required bool isTajweedOrMadd,
    required double checkerTimeMs,
    int? lastPositionTimeMs,
  }) {
    if (checkerState == 'suspected' && !due) return 'Working State (Suspected)';
    if (!strictHoldOnMistake && isTajweedOrMadd) return 'Policy Filtered';
    if (checkerState == 'uncertain') return 'Low Confidence';
    if (lastPositionTimeMs != null &&
        checkerTimeMs < lastPositionTimeMs - 1500) {
      return 'Stale Position';
    }
    return 'Invalid Position';
  }
}
