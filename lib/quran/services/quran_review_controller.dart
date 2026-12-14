import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import 'quran_audio_service.dart';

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

  int? _cursorSurah;
  int? _cursorAyah;
  int _cursorWordIndex = 0;
  QuranRecitationMistake? _currentMistake;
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
  int get revealedCount =>
      _revealedWordsByAyah.values.where((c) => c != 0).length;
  int get needsPracticeCount => _needsPracticeKeys.length;

  int? get cursorSurah => _cursorSurah;
  int? get cursorAyah => _cursorAyah;
  int get cursorWordIndex => _cursorWordIndex;
  QuranRecitationMistake? get currentMistake => _currentMistake;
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
      final isBeforeMistake =
          surah < m.surah ||
          (surah == m.surah && ayah < m.ayah) ||
          (surah == m.surah &&
              ayah == m.ayah &&
              revealedWordsCount < m.wordIndex + 1);
      // Hold the reciter at the mistaken word until they pronounce it right.
      if (isAfterMistake || isBeforeMistake) {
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

    // Advance cursor to next word or next ayah
    if (isFull) {
      if (prevVal != -1) bannerChanged = true;
      final page = getPageNumber(surah, ayah);
      final pageAyahs = _ayahsOnPage(page);
      final idx = pageAyahs.indexWhere((e) => e.$1 == surah && e.$2 == ayah);
      if (idx >= 0 && idx + 1 < pageAyahs.length) {
        _cursorSurah = pageAyahs[idx + 1].$1;
        _cursorAyah = pageAyahs[idx + 1].$2;
        _cursorWordIndex = 0;
      } else {
        _cursorSurah = surah;
        _cursorAyah = ayah;
        _cursorWordIndex = totalWordsInAyah;
      }
    } else {
      _cursorSurah = surah;
      _cursorAyah = ayah;
      _cursorWordIndex = revealedWordsCount;
    }
    changed = true;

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
    _mistakeHighlightsByKey[wordKey(
          mistake.surah,
          mistake.ayah,
          mistake.wordIndex,
        )] =
        mistake;

    if (rollBackProgress) {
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
    _currentMistake = null;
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

  @override
  void dispose() {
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

  static List<(int, int)> _ayahsOnPage(int pageNumber) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    try {
      final segments = getPageData(clamped);
      final out = <(int, int)>[];
      for (final seg in segments) {
        final s = (seg['surah'] as num).toInt();
        final start = (seg['start'] as num).toInt();
        final end = (seg['end'] as num).toInt();
        for (int a = start; a <= end; a++) {
          out.add((s, a));
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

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
    final highlights = <WordHighlight>[];
    final reviewEnabled = settings.reviewMode.isEnabled && !_peekAllActive;

    if (reviewEnabled) {
      final maskBg = paper.isDark
          ? paper.borderColor.withValues(alpha: 0.24)
          : paper.borderColor.withValues(alpha: 0.18);
      final cursorBg = const Color(0xFFC6A15B).withValues(alpha: 0.42);
      const errorText = Color(0xFFD32F2F);
      const errorBg = Color(0x38D32F2F);

      final targetAyahs = <(int, int)>{};
      if (settings.readingMode == QuranReadingMode.mushafPage) {
        targetAyahs.addAll(_ayahsOnPage(currentPage));
      } else {
        final count = getVerseCount(currentSurah);
        for (int a = 1; a <= count; a++) {
          targetAyahs.add((currentSurah, a));
        }
      }

      // Always highlight any recorded mistake words (word, Tashkeel, Tajweed) in RED,
      // even if the word itself was already revealed.
      for (final m in _mistakeHighlightsByKey.values) {
        if (!targetAyahs.contains((m.surah, m.ayah))) continue;
        highlights.add(
          WordHighlight(
            surah: m.surah,
            verseNumber: m.ayah,
            wordIndex: m.wordIndex,
            textColor: errorText,
            backgroundColor: errorBg,
          ),
        );
      }

      for (final (s, a) in targetAyahs) {
        if (isAyahRevealed(s, a)) continue;
        final wordCount = _cachedWordCount(s, a, isTajweed: settings.isTajweed);
        final revealedCnt = revealedWordCount(s, a);

        for (int w = 0; w < wordCount; w++) {
          if (w < revealedCnt) continue; // Already recited & revealed!
          if (_mistakeHighlightsByKey.containsKey(wordKey(s, a, w))) {
            continue; // Already rendered in red above
          }

          final isCursorWord =
              _cursorSurah == s && _cursorAyah == a && _cursorWordIndex == w;

          highlights.add(
            WordHighlight(
              surah: s,
              verseNumber: a,
              wordIndex: w,
              textColor: Colors.transparent,
              backgroundColor: isCursorWord ? cursorBg : maskBg,
            ),
          );
        }
      }
    }

    // Highlight currently spoken word during audio-reciter playback
    if (activeAudioSurah != null &&
        activeAudioAyah != null &&
        activeAudioWordIndex != null &&
        (!reviewEnabled ||
            isWordRevealed(
              activeAudioSurah,
              activeAudioAyah,
              activeAudioWordIndex,
            ))) {
      highlights.add(
        WordHighlight(
          surah: activeAudioSurah,
          verseNumber: activeAudioAyah,
          wordIndex: activeAudioWordIndex,
          backgroundColor: paper.accentColor.withValues(
            alpha: paper.isDark ? 0.36 : 0.22,
          ),
        ),
      );
    }

    // Highlight individually pronounced tapped word
    if (speakingWord != null &&
        (!reviewEnabled ||
            isWordRevealed(
              speakingWord.surah,
              speakingWord.ayah,
              speakingWord.wordIndex,
            ))) {
      highlights.add(
        WordHighlight(
          surah: speakingWord.surah,
          verseNumber: speakingWord.ayah,
          wordIndex: speakingWord.wordIndex,
          backgroundColor: const Color(0xFFC6A15B).withValues(alpha: 0.38),
        ),
      );
    } else if (selectedSurah != null &&
        selectedAyah != null &&
        selectedWordIndex != null &&
        (!reviewEnabled ||
            isWordRevealed(selectedSurah, selectedAyah, selectedWordIndex))) {
      highlights.add(
        WordHighlight(
          surah: selectedSurah,
          verseNumber: selectedAyah,
          wordIndex: selectedWordIndex,
          backgroundColor: const Color(0xFFC6A15B).withValues(alpha: 0.28),
        ),
      );
    }

    return highlights;
  }
}
