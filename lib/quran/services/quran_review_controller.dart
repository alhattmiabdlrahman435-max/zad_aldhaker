import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import '../models/recitation_tracking_snapshot.dart';
import 'quran_audio_service.dart';
import 'quran_review_highlights.dart';

/// Represents a detected recitation mistake (word-level or start-of-ayah)
/// so the Mushaf can highlight the exact position and show the correction.
class QuranRecitationMistake {
  final int surah;
  final int ayah;
  final int wordIndex;
  final String expectedText;
  final String spokenText;
  final String? errorTitle;
  final bool isAyahStartError;
  final bool isPronunciationError;
  final bool isDelayedConfirmation;
  final double confidence;
  final DateTime createdAt;

  QuranRecitationMistake({
    required this.surah,
    required this.ayah,
    required this.wordIndex,
    required this.expectedText,
    required this.spokenText,
    this.errorTitle,
    this.isAyahStartError = false,
    this.isPronunciationError = false,
    this.isDelayedConfirmation = false,
    this.confidence = 1.0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

/// Manages hidden vs. revealed words & verses in Memorization & Review Mode
/// (`وضع المراجعة والتسميع`), producing lightweight page-scoped `WordHighlight`
/// masks that preserve 100% of the 604-page Madinah Mushaf line layout and
/// ayah end-number ornaments (`﴿١﴾`).
class QuranReviewController extends ChangeNotifier {
  /// Maps `'surah:ayah'` -> number of revealed words from the start of the ayah.
  /// `-1` means the entire ayah is revealed.
  final Map<String, int> _revealedWordsByAyah = <String, int>{};
  final Set<String> _needsPracticeKeys = <String>{};
  bool _peekAllActive = false;
  late final QuranReviewPeekManager _peekManager = QuranReviewPeekManager(
    onChanged: notifyListeners,
  );

  int? _cursorSurah;
  int? _cursorAyah;
  int _cursorWordIndex = 0;
  QuranRecitationMistake? _currentMistake;
  QuranRecitationMistake? _latestMistake;
  int _sessionMistakesCount = 0;
  final Map<String, QuranRecitationMistake> _mistakeHighlightsByKey =
      <String, QuranRecitationMistake>{};

  /// Fires only when banner-level state changes (mistake, peek toggle, reset,
  /// or full ayah completion) so intermediate words never rebuild the banner.
  final ValueNotifier<int> bannerNotifier = ValueNotifier<int>(0);

  void _bumpBanner() {
    bannerNotifier.value++;
  }

  static final Map<String, int> _wordCountCache = <String, int>{};

  static int _cachedWordCount(int surah, int ayah, {required bool isTajweed}) {
    final key = '${isTajweed ? 1 : 0}:$surah:$ayah';
    return _wordCountCache.putIfAbsent(
      key,
      () => QuranWordTokenHelper.getRenderedWordChunks(
        surah,
        ayah,
        isTajweed: isTajweed,
      ).length,
    );
  }

  static String ayahKey(int surah, int ayah) => '$surah:$ayah';
  static String wordKey(int surah, int ayah, int wordIndex) =>
      '$surah:$ayah:$wordIndex';

  bool get isPeekAllActive => _peekAllActive;
  bool get hasTemporaryPeek =>
      _peekManager.peekedWordKey != null || _peekManager.peekedAyahKey != null;
  bool isWordTemporarilyPeeked(int surah, int ayah, int wordIndex) =>
      _peekManager.isWordPeeked(surah, ayah, wordIndex);
  bool isAyahTemporarilyPeeked(int surah, int ayah) =>
      _peekManager.isAyahPeeked(surah, ayah);
  int get revealedCount =>
      _revealedWordsByAyah.values.where((c) => c != 0).length;
  int get needsPracticeCount => _needsPracticeKeys.length;

  int? get cursorSurah => _cursorSurah;
  int? get cursorAyah => _cursorAyah;
  int get cursorWordIndex => _cursorWordIndex;
  QuranRecitationMistake? get currentMistake => _currentMistake;
  QuranRecitationMistake? get latestMistake =>
      _currentMistake ?? _latestMistake;
  int get sessionMistakesCount => _sessionMistakesCount;
  bool get isWaitingForCorrection => _currentMistake != null;

  QuranRecitationMistake? getMistakeAt(int surah, int ayah, int wordIndex) =>
      _mistakeHighlightsByKey[wordKey(surah, ayah, wordIndex)];

  bool isAyahRevealed(int surah, int ayah) {
    if (_peekAllActive) return true;
    final val = _revealedWordsByAyah[ayahKey(surah, ayah)];
    return val == -1;
  }

  int revealedWordCount(int surah, int ayah) {
    if (_peekAllActive) return 9999;
    return _revealedWordsByAyah[ayahKey(surah, ayah)] ?? 0;
  }

  bool isWordRevealed(int surah, int ayah, int wordIndex) {
    if (_peekAllActive) return true;
    final val = _revealedWordsByAyah[ayahKey(surah, ayah)] ?? 0;
    if (val == -1) return true;
    return wordIndex < val;
  }

  bool isMarkedNeedsPractice(int surah, int ayah) =>
      _needsPracticeKeys.contains(ayahKey(surah, ayah));

  /// Sets the active recitation cursor (highlights the next expected word).
  void setCursor(int surah, int ayah, int wordIndex) {
    if (_cursorSurah == surah &&
        _cursorAyah == ayah &&
        _cursorWordIndex == wordIndex) {
      return;
    }
    _cursorSurah = surah;
    _cursorAyah = ayah;
    _cursorWordIndex = wordIndex;
    notifyListeners();
  }

  /// Synchronizes live tracking cursor from the Single Source of Truth
  /// [RecitationTrackingSnapshot] without altering memorization progress.
  void syncFromTrackingSnapshot(RecitationTrackingSnapshot snap) {
    if (snap.trackingState == RecitationTrackingState.idle ||
        snap.trackingState == RecitationTrackingState.stopped ||
        snap.trackingState == RecitationTrackingState.paused) {
      return;
    }
    setCursor(snap.surah, snap.ayah, snap.wordIndex + 1);
  }

  /// Reveals words `0 .. revealedWordsCount - 1` of `[surah]:[ayah]` in real time
  /// as the user recites word by word, and moves the live cursor to the next word.
  /// While waiting for correction on a mistake, holds progress until that word
  /// is pronounced correctly (or [bypassMistakeHold] is true).
  void revealWordsProgress(
    int surah,
    int ayah, {
    required int revealedWordsCount,
    required int totalWordsInAyah,
    bool alsoRevealPrecedingOnPage = false,
    bool bypassMistakeHold = false,
  }) {
    if (_currentMistake != null && !bypassMistakeHold) {
      final m = _currentMistake!;
      final isAfterMistake =
          surah > m.surah ||
          (surah == m.surah && ayah > m.ayah) ||
          (surah == m.surah &&
              ayah == m.ayah &&
              revealedWordsCount > m.wordIndex + 1);
      // Hold forward progress past the mistaken word, while allowing backward
      // re-recitation without clearing the mistake until rectified.
      if (isAfterMistake) {
        return;
      }
    }

    bool changed = false;
    final key = ayahKey(surah, ayah);
    final isFull = revealedWordsCount >= totalWordsInAyah;
    final nextVal = isFull ? -1 : revealedWordsCount;
    final prevVal = _revealedWordsByAyah[key] ?? 0;

    if (prevVal != -1 && (isFull || nextVal > prevVal)) {
      _revealedWordsByAyah[key] = nextVal;
      changed = true;
    }

    if (alsoRevealPrecedingOnPage) {
      final page = getPageNumber(surah, ayah);
      for (final (s, a) in _ayahsOnPage(page)) {
        final isBefore = s < surah || (s == surah && a < ayah);
        if (isBefore && _revealedWordsByAyah[ayahKey(s, a)] != -1) {
          _revealedWordsByAyah[ayahKey(s, a)] = -1;
          changed = true;
        }
      }
    }

    bool bannerChanged = false;
    if (_currentMistake != null) {
      final m = _currentMistake!;
      final rectifiedSameWord =
          m.surah == surah &&
          m.ayah == ayah &&
          revealedWordsCount >= m.wordIndex + 1;
      final elapsedMs = DateTime.now().difference(m.createdAt).inMilliseconds;
      if (rectifiedSameWord && !bypassMistakeHold) {
        _currentMistake = null;
        _mistakeHighlightsByKey.remove(wordKey(m.surah, m.ayah, m.wordIndex));
        changed = true;
        bannerChanged = true;
      } else if (bypassMistakeHold && elapsedMs >= 3200) {
        // In Fast Review mode, dismiss the alert banner after 3.2s as the user
        // keeps reading, while keeping the word highlighted in RED on the Mushaf
        // until they return and pronounce it correctly.
        _currentMistake = null;
        changed = true;
        bannerChanged = true;
      }
    }

    // Advance or backtrack live tracking cursor independently of monotonic progress
    final prevCursorKey = '$_cursorSurah:$_cursorAyah:$_cursorWordIndex';
    if (isFull && prevVal != -1) {
      bannerChanged = true;
    }
    _cursorSurah = surah;
    _cursorAyah = ayah;
    _cursorWordIndex = isFull ? totalWordsInAyah : revealedWordsCount;
    if (prevCursorKey != '$_cursorSurah:$_cursorAyah:$_cursorWordIndex') {
      changed = true;
    }

    if (bannerChanged) _bumpBanner();
    if (changed) notifyListeners();
  }

  /// Reveals an entire verse (used by audio-playback mode or tap-to-reveal).
  void revealAyah(
    int surah,
    int ayah, {
    bool alsoRevealPrecedingOnPage = false,
  }) {
    bool changed = _revealedWordsByAyah[ayahKey(surah, ayah)] != -1;
    _revealedWordsByAyah[ayahKey(surah, ayah)] = -1;

    if (alsoRevealPrecedingOnPage) {
      final page = getPageNumber(surah, ayah);
      for (final (s, a) in _ayahsOnPage(page)) {
        final isBefore = s < surah || (s == surah && a < ayah);
        if (isBefore && _revealedWordsByAyah[ayahKey(s, a)] != -1) {
          _revealedWordsByAyah[ayahKey(s, a)] = -1;
          changed = true;
        }
      }
    }
    if (_currentMistake != null) {
      _currentMistake = null;
      changed = true;
    }
    _cursorSurah = surah;
    _cursorAyah = ayah;
    _cursorWordIndex = 0;
    if (changed) {
      _bumpBanner();
      notifyListeners();
    }
  }

  void reportMistake(
    QuranRecitationMistake mistake, {
    bool rollBackProgress = true,
  }) {
    _latestMistake = mistake;
    _sessionMistakesCount++;
    _mistakeHighlightsByKey[wordKey(
          mistake.surah,
          mistake.ayah,
          mistake.wordIndex,
        )] =
        mistake;

    if (rollBackProgress && !mistake.isDelayedConfirmation) {
      _currentMistake = mistake;
      // Roll back any words revealed past the mistaken word so the reader
      // cannot continue as if they recited it correctly.
      final key = ayahKey(mistake.surah, mistake.ayah);
      final prevVal = _revealedWordsByAyah[key] ?? 0;
      if (prevVal == -1 || prevVal > mistake.wordIndex) {
        if (mistake.wordIndex <= 0) {
          _revealedWordsByAyah.remove(key);
        } else {
          _revealedWordsByAyah[key] = mistake.wordIndex;
        }
      }
      final page = getPageNumber(mistake.surah, mistake.ayah);
      for (final (s, a) in _ayahsOnPage(page)) {
        if (s > mistake.surah || (s == mistake.surah && a > mistake.ayah)) {
          _revealedWordsByAyah.remove(ayahKey(s, a));
        }
      }
      _cursorSurah = mistake.surah;
      _cursorAyah = mistake.ayah;
      _cursorWordIndex = mistake.wordIndex;
      _bumpBanner();
    } else {
      // In Fast Review mode, reveal the mistaken word in RED directly inside
      // the Mushaf without popping alerts or blocking the reader's flow.
      final key = ayahKey(mistake.surah, mistake.ayah);
      final prevVal = _revealedWordsByAyah[key] ?? 0;
      if (prevVal != -1 && prevVal <= mistake.wordIndex) {
        _revealedWordsByAyah[key] = mistake.wordIndex + 1;
      }
    }

    notifyListeners();
  }

  void clearMistakeAt(
    int surah,
    int ayah,
    int wordIndex, {
    bool notify = true,
  }) {
    final removed = _mistakeHighlightsByKey.remove(
      wordKey(surah, ayah, wordIndex),
    );
    bool changed = removed != null;
    bool bannerChanged = false;
    if (_currentMistake != null &&
        _currentMistake!.surah == surah &&
        _currentMistake!.ayah == ayah &&
        _currentMistake!.wordIndex == wordIndex) {
      _currentMistake = null;
      changed = true;
      bannerChanged = true;
    }
    if (bannerChanged) _bumpBanner();
    if (changed && notify) notifyListeners();
  }

  void clearMistake() {
    if (_currentMistake == null) return;
    _currentMistake = null;
    _bumpBanner();
    notifyListeners();
  }

  /// Toggles whether a specific verse is revealed.
  void toggleAyahReveal(int surah, int ayah) {
    final key = ayahKey(surah, ayah);
    if (_revealedWordsByAyah[key] == -1) {
      _revealedWordsByAyah.remove(key);
    } else {
      _revealedWordsByAyah[key] = -1;
    }
    notifyListeners();
  }

  /// Marks or unmarks an ayah as needing extra review (`متشابه / يحتاج تثبيت`).
  void toggleNeedsPractice(int surah, int ayah) {
    final key = ayahKey(surah, ayah);
    if (!_needsPracticeKeys.remove(key)) {
      _needsPracticeKeys.add(key);
    }
    notifyListeners();
  }

  /// Hides all verses on [pageNumber] again for a fresh review pass.
  void resetPage(int pageNumber) {
    _peekAllActive = false;
    _peekManager.clear();
    _currentMistake = null;
    _latestMistake = null;
    _sessionMistakesCount = 0;
    final ayahs = _ayahsOnPage(pageNumber);
    for (final (s, a) in ayahs) {
      _revealedWordsByAyah.remove(ayahKey(s, a));
      _mistakeHighlightsByKey.removeWhere(
        (_, m) => m.surah == s && m.ayah == a,
      );
    }
    if (ayahs.isNotEmpty) {
      _cursorSurah = ayahs.first.$1;
      _cursorAyah = ayahs.first.$2;
      _cursorWordIndex = 0;
    }
    _bumpBanner();
    notifyListeners();
  }

  /// Hides all verses across the entire session for a fresh review pass.
  void hideAll() {
    _revealedWordsByAyah.clear();
    _mistakeHighlightsByKey.clear();
    _peekAllActive = false;
    _peekManager.clear();
    _currentMistake = null;
    _cursorSurah = null;
    _cursorAyah = null;
    _cursorWordIndex = 0;
    _bumpBanner();
    notifyListeners();
  }

  /// Temporarily peeks/unpeeks all verses on the page without losing progress.
  void setPeekAll(bool peek) {
    if (_peekAllActive == peek) return;
    _peekAllActive = peek;
    _bumpBanner();
    notifyListeners();
  }

  void peekWord(int surah, int ayah, int wordIndex, {Duration duration = const Duration(seconds: 3)}) =>
      _peekManager.peekWord(surah, ayah, wordIndex, duration: duration);

  void peekAyah(int surah, int ayah, {Duration duration = const Duration(seconds: 3)}) =>
      _peekManager.peekAyah(surah, ayah, duration: duration);

  void peekNextWordOnPage(int pageNumber, {Duration duration = const Duration(seconds: 3)}) =>
      _peekManager.peekNextWordOnPage(
        pageNumber,
        cursorSurah: _cursorSurah, cursorAyah: _cursorAyah, cursorWordIndex: _cursorWordIndex,
        ayahsOnPage: _ayahsOnPage, isAyahRevealed: isAyahRevealed,
        revealedWordCount: revealedWordCount, duration: duration,
      );

  void peekCurrentAyahOnPage(int pageNumber, {Duration duration = const Duration(seconds: 3)}) =>
      _peekManager.peekCurrentAyahOnPage(
        pageNumber,
        cursorSurah: _cursorSurah, cursorAyah: _cursorAyah,
        ayahsOnPage: _ayahsOnPage, isAyahRevealed: isAyahRevealed, duration: duration,
      );

  @override
  void dispose() {
    _peekManager.dispose();
    bannerNotifier.dispose();
    super.dispose();
  }

  void togglePeekAll() => setPeekAll(!_peekAllActive);

  /// Counts `(revealed, total)` ayahs on [pageNumber].
  ({int revealed, int total}) pageProgress(int pageNumber) {
    final ayahs = _ayahsOnPage(pageNumber);
    if (ayahs.isEmpty) return (revealed: 0, total: 0);
    int rev = 0;
    for (final (s, a) in ayahs) {
      if (isAyahRevealed(s, a)) rev++;
    }
    return (revealed: rev, total: ayahs.length);
  }

  static List<(int, int)> _ayahsOnPage(int pageNumber) =>
      QuranReviewHighlightBuilder.ayahsOnPage(pageNumber);

  /// Builds `WordHighlight` entries that mask unrevealed words on the currently
  /// visible page(s) (or current surah in list view), show the live cursor
  /// indicator on the next expected word, highlight mistakes in red, and
  /// highlight active spoken/tapped words.
  List<WordHighlight> buildWordHighlights({
    required QuranReaderSettings settings,
    required MushafPaperTheme paper,
    required int currentPage,
    required int currentSurah,
    int? activeAudioSurah,
    int? activeAudioAyah,
    int? activeAudioWordIndex,
    ({int surah, int ayah, int wordIndex})? speakingWord,
    int? selectedSurah,
    int? selectedAyah,
    int? selectedWordIndex,
  }) {
    return QuranReviewHighlightBuilder.build(
      settings: settings, paper: paper, currentPage: currentPage, currentSurah: currentSurah,
      isPeekAllActive: _peekAllActive, mistakes: _mistakeHighlightsByKey.values,
      hasMistakeAt: (s, a, w) => _mistakeHighlightsByKey.containsKey(wordKey(s, a, w)),
      isAyahRevealed: isAyahRevealed, revealedWordCount: revealedWordCount,
      isWordRevealed: isWordRevealed, isWordTemporarilyPeeked: _peekManager.isWordPeeked,
      wordCountForAyah: _cachedWordCount, ayahsOnPage: _ayahsOnPage,
      cursorSurah: _cursorSurah, cursorAyah: _cursorAyah, cursorWordIndex: _cursorWordIndex,
      activeAudioSurah: activeAudioSurah, activeAudioAyah: activeAudioAyah,
      activeAudioWordIndex: activeAudioWordIndex, speakingWord: speakingWord,
      selectedSurah: selectedSurah, selectedAyah: selectedAyah, selectedWordIndex: selectedWordIndex,
    );
  }
}
