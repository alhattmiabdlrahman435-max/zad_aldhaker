import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';
import 'quran_review_controller.dart';

/// Manages temporary 3-second single-word and single-ayah peeks during review
/// without altering permanent memorization progress.
class QuranReviewPeekManager {
  final VoidCallback onChanged;

  String? _peekedWordKey;
  String? _peekedAyahKey;
  Timer? _wordTimer;
  Timer? _ayahTimer;

  QuranReviewPeekManager({required this.onChanged});

  String? get peekedWordKey => _peekedWordKey;
  String? get peekedAyahKey => _peekedAyahKey;

  void peekWord(
    int surah,
    int ayah,
    int wordIndex, {
    Duration duration = const Duration(seconds: 3),
  }) {
    _wordTimer?.cancel();
    _peekedWordKey = '$surah:$ayah:$wordIndex';
    onChanged();
    _wordTimer = Timer(duration, () {
      _peekedWordKey = null;
      onChanged();
    });
  }

  void peekAyah(
    int surah,
    int ayah, {
    Duration duration = const Duration(seconds: 3),
  }) {
    _ayahTimer?.cancel();
    _peekedAyahKey = '$surah:$ayah';
    onChanged();
    _ayahTimer = Timer(duration, () {
      _peekedAyahKey = null;
      onChanged();
    });
  }

  bool isAyahPeeked(int surah, int ayah) => _peekedAyahKey == '$surah:$ayah';

  bool isWordPeeked(int surah, int ayah, int wordIndex) =>
      _peekedWordKey == '$surah:$ayah:$wordIndex' || isAyahPeeked(surah, ayah);

  void peekNextWordOnPage(
    int pageNumber, {
    required int? cursorSurah,
    required int? cursorAyah,
    required int cursorWordIndex,
    required List<(int, int)> Function(int page) ayahsOnPage,
    required bool Function(int surah, int ayah) isAyahRevealed,
    required int Function(int surah, int ayah) revealedWordCount,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (cursorSurah != null && cursorAyah != null) {
      peekWord(cursorSurah, cursorAyah, cursorWordIndex, duration: duration);
      return;
    }
    for (final (s, a) in ayahsOnPage(pageNumber)) {
      if (!isAyahRevealed(s, a)) {
        peekWord(s, a, revealedWordCount(s, a), duration: duration);
        return;
      }
    }
  }

  void peekCurrentAyahOnPage(
    int pageNumber, {
    required int? cursorSurah,
    required int? cursorAyah,
    required List<(int, int)> Function(int page) ayahsOnPage,
    required bool Function(int surah, int ayah) isAyahRevealed,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (cursorSurah != null && cursorAyah != null) {
      peekAyah(cursorSurah, cursorAyah, duration: duration);
      return;
    }
    for (final (s, a) in ayahsOnPage(pageNumber)) {
      if (!isAyahRevealed(s, a)) {
        peekAyah(s, a, duration: duration);
        return;
      }
    }
  }

  void clear() {
    _wordTimer?.cancel();
    _ayahTimer?.cancel();
    _peekedWordKey = null;
    _peekedAyahKey = null;
  }

  void dispose() => clear();
}

/// Builds [WordHighlight] lists for Mushaf pages/surahs (review masking,
/// mistake highlights, live cursor, audio word tracking, and word selection).
class QuranReviewHighlightBuilder {
  const QuranReviewHighlightBuilder._();

  static List<(int, int)> ayahsOnPage(int pageNumber) {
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

  static List<WordHighlight> build({
    required QuranReaderSettings settings,
    required MushafPaperTheme paper,
    required int currentPage,
    required int currentSurah,
    required bool isPeekAllActive,
    required Iterable<QuranRecitationMistake> mistakes,
    required bool Function(int surah, int ayah, int wordIndex) hasMistakeAt,
    required bool Function(int surah, int ayah) isAyahRevealed,
    required int Function(int surah, int ayah) revealedWordCount,
    required bool Function(int surah, int ayah, int wordIndex) isWordRevealed,
    bool Function(int surah, int ayah, int wordIndex)? isWordTemporarilyPeeked,
    required int Function(int surah, int ayah, {required bool isTajweed})
        wordCountForAyah,
    required List<(int, int)> Function(int pageNumber) ayahsOnPage,
    int? cursorSurah,
    int? cursorAyah,
    int cursorWordIndex = 0,
    int? activeAudioSurah,
    int? activeAudioAyah,
    int? activeAudioWordIndex,
    ({int surah, int ayah, int wordIndex})? speakingWord,
    int? selectedSurah,
    int? selectedAyah,
    int? selectedWordIndex,
  }) {
    final highlights = <WordHighlight>[];
    final reviewEnabled = settings.reviewMode.isEnabled && !isPeekAllActive;

    if (reviewEnabled) {
      final maskBg = paper.isDark
          ? paper.borderColor.withValues(alpha: 0.24)
          : paper.borderColor.withValues(alpha: 0.18);
      final cursorBg = const Color(0xFFC6A15B).withValues(alpha: 0.42);
      const errorText = Color(0xFFD32F2F);
      const errorBg = Color(0x38D32F2F);

      final targetAyahs = <(int, int)>{};
      if (settings.readingMode == QuranReadingMode.mushafPage) {
        targetAyahs.addAll(ayahsOnPage(currentPage));
      } else {
        final count = getVerseCount(currentSurah);
        for (int a = 1; a <= count; a++) {
          targetAyahs.add((currentSurah, a));
        }
      }

      for (final m in mistakes) {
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
        final wordCount = wordCountForAyah(s, a, isTajweed: settings.isTajweed);
        final revealedCnt = revealedWordCount(s, a);

        for (int w = 0; w < wordCount; w++) {
          if (w < revealedCnt || hasMistakeAt(s, a, w)) continue;
          if (isWordTemporarilyPeeked?.call(s, a, w) ?? false) {
            highlights.add(
              WordHighlight(
                surah: s,
                verseNumber: a,
                wordIndex: w,
                backgroundColor: const Color(0xFFC6A15B).withValues(alpha: 0.22),
              ),
            );
            continue;
          }
          final isCursorWord =
              cursorSurah == s && cursorAyah == a && cursorWordIndex == w;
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

      // Live tracking cursor highlight on already-revealed words (supports
      // repeating ayahs, backtracking, and voiceFollowOnly in voice modes).
      if (settings.reviewMode.usesVoiceMic &&
          cursorSurah != null &&
          cursorAyah != null &&
          cursorWordIndex > 0 &&
          targetAyahs.contains((cursorSurah, cursorAyah))) {
        final liveIdx = cursorWordIndex - 1;
        if (isWordRevealed(cursorSurah, cursorAyah, liveIdx) &&
            !hasMistakeAt(cursorSurah, cursorAyah, liveIdx)) {
          highlights.add(
            WordHighlight(
              surah: cursorSurah,
              verseNumber: cursorAyah,
              wordIndex: liveIdx,
              backgroundColor: paper.accentColor.withValues(
                alpha: paper.isDark ? 0.34 : 0.22,
              ),
            ),
          );
        }
      }
    }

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
