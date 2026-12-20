import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:flutter/foundation.dart';
import '../models/quran_surah_metadata.dart';
import '../models/recitation_tracking_snapshot.dart';
import 'quran_audio_service.dart';
import 'quran_recitation_matcher.dart';
import 'quran_review_controller.dart';

/// Shared mutable recitation cursor, page word maps, and UI callbacks
/// accessed by [QuranVoiceRecitationService], [QuranTilawaSessionHandler],
/// and [QuranSpeechFallbackHandler].
class QuranVoicePageState {
  final VoidCallback notify;

  QuranVoicePageState({required this.notify});

  final ValueNotifier<double> soundLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<String> transcriptNotifier = ValueNotifier<String>('');
  final ValueNotifier<List<(int surah, int ayah)>> ambiguousCandidatesNotifier =
      ValueNotifier<List<(int surah, int ayah)>>(const []);
  final ValueNotifier<RecitationTrackingSnapshot> trackingSnapshotNotifier =
      ValueNotifier<RecitationTrackingSnapshot>(
        RecitationTrackingSnapshot.initial,
      );

  int _sessionGeneration = 0;
  int _nextSequenceId = 0;
  int _lastAppliedSequenceId = -1;
  int? _activePassageSurah;
  int? _activePassageFromAyah;
  int? _activePassageToAyah;

  int get sessionGeneration => _sessionGeneration;
  int get lastAppliedSequenceId => _lastAppliedSequenceId;
  int? get activePassageSurah => _activePassageSurah;
  int? get activePassageFromAyah => _activePassageFromAyah;
  int? get activePassageToAyah => _activePassageToAyah;

  void setActivePassage({
    required int surah,
    required int fromAyah,
    required int toAyah,
  }) {
    _activePassageSurah = surah;
    _activePassageFromAyah = fromAyah;
    _activePassageToAyah = toAyah;
  }

  void clearActivePassage() {
    _activePassageSurah = null;
    _activePassageFromAyah = null;
    _activePassageToAyah = null;
  }

  bool isLocationInActivePassage(int surah, int ayah) {
    if (_activePassageSurah != null) {
      return surah == _activePassageSurah &&
          ayah >= (_activePassageFromAyah ?? 1) &&
          ayah <= (_activePassageToAyah ?? 999);
    }
    return pageAyahs.any((e) => e.$1 == surah && e.$2 == ayah);
  }

  String describeActivePassage() {
    if (_activePassageSurah != null) {
      return '$_activePassageSurah:$_activePassageFromAyah..$_activePassageToAyah';
    }
    return 'page=$currentPage';
  }

  int beginNewSessionGeneration({
    RecitationTrackingState state = RecitationTrackingState.initializing,
  }) {
    _sessionGeneration++;
    _nextSequenceId = 0;
    _lastAppliedSequenceId = -1;
    final first = pageAyahs.firstOrNull;
    trackingSnapshotNotifier.value = trackingSnapshotNotifier.value.copyWith(
      sessionGeneration: _sessionGeneration,
      sequenceId: 0,
      trackingState: state,
      currentPage: currentPage,
      surah: first?.$1 ?? 1,
      ayah: first?.$2 ?? 1,
      wordIndex: 0,
      confidence: 0.0,
      clearActiveMistake: true,
      clearLastConfirmedPosition: true,
    );
    return _sessionGeneration;
  }

  void invalidateSessionGeneration({
    RecitationTrackingState state = RecitationTrackingState.stopped,
  }) {
    _sessionGeneration++;
    _nextSequenceId = 0;
    _lastAppliedSequenceId = -1;
    clearActivePassage();
    trackingSnapshotNotifier.value = trackingSnapshotNotifier.value.copyWith(
      sessionGeneration: _sessionGeneration,
      sequenceId: 0,
      trackingState: state,
      clearActiveMistake: true,
      clearLastConfirmedPosition: true,
    );
  }

  int? allocateSequenceId(int expectedGeneration) {
    if (expectedGeneration != _sessionGeneration) return null;
    return _nextSequenceId++;
  }

  bool isStaleOrOutOfOrder({required int eventGen, required int seqId}) =>
      eventGen != _sessionGeneration || seqId <= _lastAppliedSequenceId;

  void markSequenceApplied(int eventGen, int seqId) {
    if (eventGen == _sessionGeneration && seqId > _lastAppliedSequenceId) {
      _lastAppliedSequenceId = seqId;
    }
  }

  void updateTrackingSnapshot(RecitationTrackingSnapshot next) {
    trackingSnapshotNotifier.value = next;
  }

  void recordTrackedWordSnapshot({
    required int sessionGen,
    required int seqId,
    required String eventState,
    required int surah,
    required int ayah,
    required int wordIndex,
    required double confidence,
    required QuranRecitationMistake? activeMistake,
  }) {
    final pos = RecitationPosition(
      page: currentPage,
      surah: surah,
      ayah: ayah,
      wordIndex: wordIndex,
    );
    trackingSnapshotNotifier.value = trackingSnapshotNotifier.value.copyWith(
      sessionGeneration: sessionGen,
      sequenceId: seqId,
      trackingState: activeMistake != null
          ? RecitationTrackingState.mistakeHold
          : (eventState == 'locked'
              ? RecitationTrackingState.tracking
              : RecitationTrackingState.acquiring),
      currentPage: currentPage,
      surah: surah,
      ayah: ayah,
      wordIndex: wordIndex,
      confidence: confidence,
      activeMistake: activeMistake,
      clearActiveMistake: activeMistake == null,
      lastConfirmedPosition:
          (eventState == 'locked' && confidence >= 0.25) ? pos : null,
    );
  }

  bool usingTilawa = false;
  bool useHighAccuracyModel = false;
  bool strictHoldOnMistake = false;
  bool singleAyahVoiceGate = false;
  bool trackingOnlyNoMistakes = false;

  bool isAvailable = false;
  bool isListening = false;
  bool shouldKeepListening = false;
  bool isInitializing = false;
  String? selectedLocaleId;
  String? errorMessage;
  void Function(String text, bool isFinal)? voiceSearchCallback;

  int currentPage = 1;
  bool isTajweed = false;
  List<(int surah, int ayah)> pageAyahs = const [];
  List<List<String>> pageNormalizedWords = const [];
  List<List<String>> pageReadableWords = const [];

  int cursorAyahIdx = 0;
  int cursorWordIdx = 0;

  void Function(
    int surah,
    int ayah,
    int revealedWordsCount,
    int totalWordsInAyah,
    bool isLastOnPage,
  )?
  onWordRecited;

  void Function(QuranRecitationMistake mistake)? onMistake;
  void Function(int surah, int ayah, int wordIndex)? onMistakeResolved;
  void Function(int surah, int ayah, int wordIndex)? onCursorMoved;
  void Function(int page, int surah, int ayah)? onLocationChangedOutsidePage;

  void dispose() {
    soundLevelNotifier.dispose();
    transcriptNotifier.dispose();
    ambiguousCandidatesNotifier.dispose();
    trackingSnapshotNotifier.dispose();
  }

  /// Populates [pageAyahs], [pageReadableWords], and [pageNormalizedWords] for [pageNumber].
  void loadPageContext(
    int pageNumber, {
    int startAyahIdx = 0,
    int startWordIdx = 0,
    bool isTajweed = false,
  }) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    currentPage = clamped;
    this.isTajweed = isTajweed;
    pageAyahs = QuranAyahRange.forPage(clamped).expandAyahs();
    final normList = <List<String>>[];
    final readList = <List<String>>[];
    for (final (s, a) in pageAyahs) {
      final readable = QuranWordTokenHelper.getReadableUthmaniWords(s, a);
      final emlaey = QuranWordTokenHelper.getEmlaeyWords(s, a);
      final src = emlaey.length == readable.length ? emlaey : readable;
      readList.add(readable);
      normList.add(
        src.map(QuranRecitationMatcher.normalizeArabic).toList(growable: false),
      );
    }
    pageReadableWords = readList;
    pageNormalizedWords = normList;
    cursorAyahIdx = pageAyahs.isEmpty
        ? 0
        : startAyahIdx.clamp(0, pageAyahs.length - 1);
    cursorWordIdx = startWordIdx.clamp(0, 500);
  }

  /// Formats candidate verses for display when Tilawa reports ambiguity.
  static String formatAmbiguousHint(List<(int surah, int ayah)> candidates) {
    final labels = candidates
        .take(2)
        .map((c) => '${QuranSurahMetadata.nameAr(c.$1)} (${c.$2})')
        .join(' • ');
    return 'تشابه بين: $labels — أكمل التلاوة';
  }

  /// Evaluates a [CheckerEvent] against policy/confidence & page cursor, returning
  /// either a verified [QuranRecitationMistake] or `null` if filtered.
  /// Allows [locAyahIdx] == [cursorAyahIdx] (any word) or [cursorAyahIdx] + 1
  /// (opening words) so CheckerEvents arriving right before PositionEvent aren't lost.
  QuranRecitationMistake? buildVerifiedMistake(
    CheckerEvent m, {
    required bool isTajweedOrMadd,
    int? lastPositionTimeMs,
    bool isDelayedConfirmation = false,
  }) {
    if (!strictHoldOnMistake && isTajweedOrMadd) return null;
    if (lastPositionTimeMs != null && m.timeMs < lastPositionTimeMs - 1500) {
      return null;
    }
    final isTashkeel =
        m.errorClass == 'short_vowel' || m.errorClass == 'missing_shadda';
    final acceptTashkeel = strictHoldOnMistake &&
        isTashkeel &&
        m.state == 'uncertain' &&
        m.confidence >= 0.35;
    final acceptWrongWord = strictHoldOnMistake &&
        m.errorClass == 'wrong_word' &&
        m.state == 'uncertain' &&
        m.confidence >= 0.45;
    if (m.state == 'uncertain' && !acceptTashkeel && !acceptWrongWord) {
      return null;
    }
    if (m.state != 'confirmed' && !m.due && !acceptTashkeel && !acceptWrongWord) {
      return null;
    }
    if (cursorAyahIdx < 0 || cursorAyahIdx >= pageAyahs.length) return null;
    final loc = m.location;
    final locAyahIdx = pageAyahs.indexWhere(
      (e) => e.$1 == loc.surah && e.$2 == loc.ayah,
    );
    if (locAyahIdx < 0 || locAyahIdx > cursorAyahIdx + 1) return null;
    final readable = QuranWordTokenHelper.getReadableUthmaniWords(
      loc.surah,
      loc.ayah,
    );
    if (readable.isEmpty) return null;
    final wordIdx = (loc.word - 1).clamp(0, readable.length - 1);
    if (locAyahIdx == cursorAyahIdx + 1 && wordIdx > 1) return null;
    final (title, spokenLabel, isPronunciation) = describeTilawaError(m);
    return QuranRecitationMistake(
      surah: loc.surah,
      ayah: loc.ayah,
      wordIndex: wordIdx,
      expectedText: readable[wordIdx],
      spokenText: spokenLabel,
      errorTitle: title,
      isPronunciationError: isPronunciation,
      isDelayedConfirmation: isDelayedConfirmation,
      confidence: m.confidence,
      isAyahStartError:
          wordIdx == 0 &&
          (m.errorClass == 'wrong_word' || m.errorClass == 'skipped_passage'),
    );
  }

  ({bool ambiguous, int? ayahIdx, PositionCandidate? top})
  resolvePositionTarget(PositionEvent p) {
    final res = resolveFreeSearchPosition(
      eventState: p.state,
      observed: p.observed,
      hypotheses: p.hypotheses,
    );
    final top = p.observed.firstOrNull;
    if (p.state == 'ambiguous') {
      if (res.candidates.isNotEmpty) {
        ambiguousCandidatesNotifier.value = res.candidates;
      }
      return (ambiguous: true, ayahIdx: null, top: null);
    }
    if (top == null) return (ambiguous: false, ayahIdx: null, top: null);

    final wordRef = top.word;
    int ayahIdx = pageAyahs.indexWhere(
      (e) => e.$1 == wordRef.surah && e.$2 == wordRef.ayah,
    );

    // On the open page, allow `acquiring` / slow-madd frames (>= 0.35) only
    // on the current or adjacent ayah so distant low-confidence jumps are blocked.
    if (ayahIdx >= 0 && p.state != 'locked' && top.confidence < 0.60) {
      final nearCursor = (ayahIdx - cursorAyahIdx).abs() <= 1;
      if (!nearCursor || (top.confidence < 0.35 && p.hypotheses.length > 1)) {
        if (res.candidates.isNotEmpty) {
          ambiguousCandidatesNotifier.value = res.candidates;
        }
        return (ambiguous: true, ayahIdx: null, top: null);
      }
    }

    if (ambiguousCandidatesNotifier.value.isNotEmpty) {
      ambiguousCandidatesNotifier.value = const [];
    }

    if (ayahIdx < 0) {
      if (singleAyahVoiceGate) {
        return (ambiguous: false, ayahIdx: null, top: null);
      }
      if (top.confidence < 0.72) {
        return (ambiguous: false, ayahIdx: null, top: null);
      }
      final targetPage = getPageNumber(
        wordRef.surah,
        wordRef.ayah,
      ).clamp(1, totalPagesCount);
      loadPageContext(targetPage, isTajweed: isTajweed);
      onLocationChangedOutsidePage?.call(
        targetPage,
        wordRef.surah,
        wordRef.ayah,
      );
      ayahIdx = pageAyahs.indexWhere(
        (e) => e.$1 == wordRef.surah && e.$2 == wordRef.ayah,
      );
    }
    return (ambiguous: false, ayahIdx: ayahIdx >= 0 ? ayahIdx : null, top: top);
  }

  /// Resolves a [Tilawa] free-recitation `PositionEvent` into either a
  /// high-confidence auto-jump target or a deduplicated list of candidate verses
  /// when recognition is still `acquiring` or `ambiguous`.
  static ({
    bool isConfident,
    int? surah,
    int? ayah,
    List<(int, int)> candidates,
  }) resolveFreeSearchPosition({
    required String eventState,
    required List<PositionCandidate> observed,
    required List<PositionCandidate> hypotheses,
  }) {
    final seen = <String>{};
    final candidates = <(int, int)>[];
    for (final c in [...observed, ...hypotheses]) {
      final key = '${c.word.surah}:${c.word.ayah}';
      if (seen.add(key)) {
        candidates.add((c.word.surah, c.word.ayah));
        if (candidates.length >= 8) break;
      }
    }
    if (observed.isEmpty) {
      return (
        isConfident: false,
        surah: null,
        ayah: null,
        candidates: candidates,
      );
    }
    final top = observed.first;
    final confident = eventState == 'locked' ||
        (eventState != 'ambiguous' && top.confidence >= 0.78);
    return (
      isConfident: confident,
      surah: top.word.surah,
      ayah: top.word.ayah,
      candidates: candidates,
    );
  }

  static String _formatArabicVowel(String? code) {
    return switch (code) {
      'a' => 'فتحة',
      'i' => 'كسرة',
      'u' => 'ضمة',
      'A' => 'ألف مد',
      'I' => 'ياء مد',
      'U' => 'واو مد',
      _ => code ?? '',
    };
  }

  static (String expVowel, String obsVowel)? _extractDifferingVowel(
    String? expected,
    String? observed,
  ) {
    if (expected == null || observed == null) return null;
    if (expected.length == observed.length) {
      for (int i = 0; i < expected.length; i++) {
        if (expected[i] != observed[i] &&
            'aiuAIU'.contains(expected[i]) &&
            'aiuAIU'.contains(observed[i])) {
          return (
            _formatArabicVowel(expected[i]),
            _formatArabicVowel(observed[i]),
          );
        }
      }
      return null;
    }
    // Different lengths: find first mismatched short-vowel slot from either end
    int i = 0;
    while (i < expected.length &&
        i < observed.length &&
        expected[i] == observed[i]) {
      i++;
    }
    if (i < expected.length &&
        i < observed.length &&
        'aiuAIU'.contains(expected[i]) &&
        'aiuAIU'.contains(observed[i])) {
      return (_formatArabicVowel(expected[i]), _formatArabicVowel(observed[i]));
    }
    return null;
  }

  static (String title, String detail, bool isPronunciation) describeTilawaError(
    CheckerEvent m,
  ) {
    final diffVowel = m.errorClass == 'short_vowel'
        ? _extractDifferingVowel(m.expected, m.observed)
        : null;
    return switch (m.errorClass) {
      'short_vowel' => (
        'خطأ في التشكيل (الحركة)',
        diffVowel != null
            ? 'المطلوب (${diffVowel.$1}) والمقروء (${diffVowel.$2})'
            : 'حركة غير صحيحة',
        true,
      ),
      'missing_shadda' => ('خطأ في التشكيل: الشدة', 'ترك تشديد الحرف', true),
      'madd_natural' => ('خطأ تجويد: المد', 'تقصير زمن المد', true),
      'ghunna' => ('خطأ تجويد: الغنة', 'نقص أو ترك الغنة', true),
      'qalqalah' => ('خطأ تجويد: القلقلة', 'ترك القلقلة', true),
      'tafkheem' => ('خطأ تجويد: التفخيم', 'ترقيق حرف مفخم', true),
      'consonant_h_ha' ||
      'consonant_ain_hamza' ||
      'consonant_sad_sin' ||
      'consonant_dad_dal' ||
      'consonant_ta_ta' ||
      'consonant_qaf_kaf' ||
      'consonant_dhal_zay' ||
      'consonant_tha_sin' => (
        'خطأ تجويد: مخرج الحرف',
        'التباس في مخرج الحرف',
        true,
      ),
      'omitted_word' => ('كلمة ناقصة', 'تم تجاوز الكلمة', false),
      'added_word' => ('كلمة زائدة', 'زيادة كلمة غير موجودة', false),
      'skipped_passage' => ('تجاوز موضع', 'تم تخطي آيات أو كلمات', false),
      'wrong_word' => ('كلمة غير مطابقة', 'نطق مختلف عن الكلمة الصحيحة', false),
      _ => ('تنبيه تلاوة', m.observed ?? m.errorClass, false),
    };
  }

}
