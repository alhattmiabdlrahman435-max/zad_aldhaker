import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../models/quran_models.dart';

/// Represents a contiguous verse range (`startSurah:startAyah` .. `endSurah:endAyah`).
class QuranAyahRange {
  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;

  const QuranAyahRange({
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
  });

  factory QuranAyahRange.fullQuran() => const QuranAyahRange(
        startSurah: 1,
        startAyah: 1,
        endSurah: 114,
        endAyah: 6,
      );

  factory QuranAyahRange.singleAyah(int surah, int ayah) => QuranAyahRange(
        startSurah: surah,
        startAyah: ayah,
        endSurah: surah,
        endAyah: ayah,
      );

  factory QuranAyahRange.forSurah(int surah) {
    final s = surah.clamp(1, totalSurahCount);
    return QuranAyahRange(
      startSurah: s,
      startAyah: 1,
      endSurah: s,
      endAyah: getVerseCount(s),
    );
  }

  factory QuranAyahRange.forPage(int pageNumber) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    final data = getPageData(clamped);
    if (data.isEmpty) return QuranAyahRange.forSurah(1);
    final first = data.first;
    final last = data.last;
    return QuranAyahRange(
      startSurah: (first['surah'] as num).toInt(),
      startAyah: (first['start'] as num).toInt(),
      endSurah: (last['surah'] as num).toInt(),
      endAyah: (last['end'] as num).toInt(),
    );
  }

  bool contains(int surah, int ayah) {
    final afterStart = surah > startSurah ||
        (surah == startSurah && ayah >= startAyah);
    final beforeEnd = surah < endSurah ||
        (surah == endSurah && ayah <= endAyah);
    return afterStart && beforeEnd;
  }

  /// Enumerates all `(surah, ayah)` pairs inside this range in Mushaf order.
  List<(int, int)> expandAyahs() {
    final list = <(int, int)>[];
    for (int s = startSurah; s <= endSurah; s++) {
      final firstA = s == startSurah ? startAyah : 1;
      final lastA = s == endSurah ? endAyah : getVerseCount(s);
      for (int a = firstA; a <= lastA; a++) {
        list.add((s, a));
      }
    }
    return list;
  }
}

/// Progress snapshot for offline Surah or Page audio downloads.
class QuranAudioDownloadProgress {
  final String labelAr;
  final int? surahNumber;
  final int? pageNumber;
  final String reciterId;
  final int completedFiles;
  final int totalFiles;
  final bool isDownloading;
  final String? error;

  const QuranAudioDownloadProgress({
    required this.labelAr,
    this.surahNumber,
    this.pageNumber,
    required this.reciterId,
    required this.completedFiles,
    required this.totalFiles,
    this.isDownloading = false,
    this.error,
  });

  double get fraction =>
      totalFiles <= 0 ? 0.0 : (completedFiles / totalFiles).clamp(0.0, 1.0);
}

/// Utilities that inspect `qcf_quran_lite` verse data so word indices,
/// readable Uthmani tokens, and spoken word audio (`QuranCDN WBW`) align
/// accurately in both standard QCF glyph mode and Tajweed mode.
class QuranWordTokenHelper {
  static final RegExp _arabicLetterRegex =
      RegExp(r'[\u0621-\u064A\u066E-\u06D3]');
  static final RegExp _trailingNumberRegex =
      RegExp(r'^[\u0660-\u0669\u06F0-\u06F90-9\u06DD]+$');

  static Map<dynamic, dynamic>? _findAyahRecord(int surah, int ayah) {
    final list = activeQuran;
    // Fast lookup: scan surah slice
    for (final item in list) {
      if (item is Map && item['sora'] == surah && item['aya_no'] == ayah) {
        return item;
      }
    }
    return null;
  }

  /// Returns the ordered non-glyph word chunks for `[surah]:[ayah]` matching
  /// the exact `0..N-1` `wordIndex` produced by `QuranPageView` and `QuranSurahListView`.
  static List<String> getRenderedWordChunks(
    int surah,
    int ayah, {
    required bool isTajweed,
  }) {
    final rec = _findAyahRecord(surah, ayah);
    if (rec == null) return const [];

    if (isTajweed) {
      final rawStandard = rec['aya_text']
          .toString()
          .replaceAll('\n', ' ')
          .replaceAll('\u00a0', ' ')
          .trim();
      final chunks =
          rawStandard.split(RegExp(r'\s+')).where((c) => c.isNotEmpty).toList();
      if (chunks.isEmpty) return const [];
      return _trailingNumberRegex.hasMatch(chunks.last)
          ? chunks.sublist(0, chunks.length - 1)
          : chunks;
    } else {
      final rawOthmanic =
          rec['aya_text_othmanic'].toString().replaceAll('\n', ' ').trim();
      final chunks =
          rawOthmanic.split(RegExp(r'\s+')).where((c) => c.isNotEmpty).toList();
      if (chunks.length <= 1) return const [];
      return chunks.sublist(0, chunks.length - 1);
    }
  }

  /// Returns readable Uthmani Arabic word chunks (always human-readable Arabic,
  /// never Private Use Area QCF glyphs).
  static List<String> getReadableUthmaniWords(int surah, int ayah) {
    return getRenderedWordChunks(surah, ayah, isTajweed: true);
  }

  /// Returns clean modern Imla'i Arabic words (`aya_text_emlaey`) for accurate
  /// matching against speech-to-text output.
  static List<String> getEmlaeyWords(int surah, int ayah) {
    final rec = _findAyahRecord(surah, ayah);
    if (rec == null) return const [];
    final raw = (rec['aya_text_emlaey'] ?? '').toString().trim();
    if (raw.isEmpty) return getReadableUthmaniWords(surah, ayah);
    return raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  }

  /// Resolves a human-readable Uthmani word for any `wordIndex` tapped in either
  /// QCF glyph mode or Tajweed mode.
  static String readableWordAt(
    int surah,
    int ayah,
    int wordIndex, {
    required bool isTajweed,
    String? fallbackText,
  }) {
    final uthmaniChunks = getReadableUthmaniWords(surah, ayah);
    if (uthmaniChunks.isEmpty) return fallbackText ?? '';

    if (isTajweed) {
      if (wordIndex >= 0 && wordIndex < uthmaniChunks.length) {
        return uthmaniChunks[wordIndex];
      }
      return fallbackText ?? uthmaniChunks.last;
    }

    // In QCF mode, standalone rub/hizb mark `۞` is attached to the first word
    // glyph rather than split into its own token. Align spoken words cleanly:
    final spokenUthmani = uthmaniChunks
        .where((w) => _arabicLetterRegex.hasMatch(w))
        .toList(growable: false);
    if (wordIndex >= 0 && wordIndex < spokenUthmani.length) {
      return spokenUthmani[wordIndex];
    }
    if (wordIndex >= 0 && wordIndex < uthmaniChunks.length) {
      return uthmaniChunks[wordIndex];
    }
    return fallbackText ?? spokenUthmani.firstOrNull ?? '';
  }

  /// Maps a rendered `0`-based `wordIndex` to the `1`-based spoken word index
  /// expected by `https://audio.qurancdn.com/wbw/SSS_AAA_WWW.mp3`.
  /// Returns `null` if the tapped token is a non-spoken ornament (e.g. `۞`).
  static int? toSpokenWordPosition1Based(
    int surah,
    int ayah,
    int wordIndex, {
    required bool isTajweed,
  }) {
    if (!isTajweed) {
      final qcfChunks = getRenderedWordChunks(surah, ayah, isTajweed: false);
      if (wordIndex < 0 || wordIndex >= qcfChunks.length) return null;
      return wordIndex + 1;
    }

    final tajweedChunks = getRenderedWordChunks(surah, ayah, isTajweed: true);
    if (wordIndex < 0 || wordIndex >= tajweedChunks.length) return null;
    if (!_arabicLetterRegex.hasMatch(tajweedChunks[wordIndex])) {
      return null;
    }

    int spokenCount = 0;
    for (int i = 0; i <= wordIndex; i++) {
      if (_arabicLetterRegex.hasMatch(tajweedChunks[i])) {
        spokenCount++;
      }
    }
    return spokenCount > 0 ? spokenCount : null;
  }

  /// Inverse of [toSpokenWordPosition1Based]: maps a `0`-based spoken word
  /// index (e.g. from `cpfair/quran-align` or Tanzil text) to the exact
  /// rendered `wordIndex` used by `WordHighlight` in QCF or Tajweed mode.
  static int? toRenderedWordIndexFromSpoken0Based(
    int surah,
    int ayah,
    int spokenIndex0Based, {
    required bool isTajweed,
  }) {
    if (spokenIndex0Based < 0) return null;
    if (!isTajweed) {
      final qcfChunks = getRenderedWordChunks(surah, ayah, isTajweed: false);
      if (qcfChunks.isEmpty) return null;
      return spokenIndex0Based.clamp(0, qcfChunks.length - 1);
    }

    final tajweedChunks = getRenderedWordChunks(surah, ayah, isTajweed: true);
    if (tajweedChunks.isEmpty) return null;
    int seen = 0;
    for (int i = 0; i < tajweedChunks.length; i++) {
      if (_arabicLetterRegex.hasMatch(tajweedChunks[i])) {
        if (seen == spokenIndex0Based) return i;
        seen++;
      }
    }
    return tajweedChunks.length - 1;
  }
}

/// Synchronized Quran audio playback, word-by-word pronunciation, memorization
/// loop engine, and offline caching/downloading service.


/// Resolves playback ranges and next/previous ayah steps within [QuranAyahRange].
class QuranAudioRangeHelper {
  const QuranAudioRangeHelper._();

  static QuranAyahRange resolveRangeForStart({
    required QuranRepeatScope repeatScope,
    required int surah,
    required int ayah,
    required int currentPage,
    QuranAyahRange? customRange,
  }) {
    if (customRange != null) return customRange;
    switch (repeatScope) {
      case QuranRepeatScope.singleAyah:
        return QuranAyahRange(
          startSurah: surah,
          startAyah: ayah,
          endSurah: surah,
          endAyah: ayah,
        );
      case QuranRepeatScope.currentPage:
        return QuranAyahRange.forPage(currentPage);
      case QuranRepeatScope.currentSurah:
        return QuranAyahRange.forSurah(surah);
      case QuranRepeatScope.customRange:
      case QuranRepeatScope.continuous:
        return QuranAyahRange.fullQuran();
    }
  }

  static (int, int)? peekNextAyah(
    QuranAyahRange range,
    int surah,
    int ayah,
  ) {
    final maxAyah = getVerseCount(surah);
    if (surah == range.endSurah && ayah >= range.endAyah) {
      return null;
    }
    if (ayah < maxAyah) {
      return (surah, ayah + 1);
    }
    if (surah < totalSurahCount) {
      return (surah + 1, 1);
    }
    return null;
  }

  static (int, int)? peekPreviousAyah(
    QuranAyahRange range,
    int surah,
    int ayah,
  ) {
    if (surah == range.startSurah && ayah <= range.startAyah) {
      return null;
    }
    if (ayah > 1) {
      return (surah, ayah - 1);
    }
    if (surah > 1) {
      final prevSurah = surah - 1;
      return (prevSurah, getVerseCount(prevSurah));
    }
    return null;
  }
}


enum QuranCompletionAction {
  singleTestFinished,
  repeatCurrentAyah,
  advanceNextAyah,
  loopRangeStart,
  finished,
}

class QuranAudioCompletionDecision {
  final QuranCompletionAction action;
  final int nextAyahIteration;
  final int nextRangeIteration;
  final int? targetSurah;
  final int? targetAyah;
  final bool applyTestDelay;

  const QuranAudioCompletionDecision({
    required this.action,
    required this.nextAyahIteration,
    required this.nextRangeIteration,
    this.targetSurah,
    this.targetAyah,
    this.applyTestDelay = false,
  });
}

class QuranAudioCompletionPlanner {
  const QuranAudioCompletionPlanner._();

  static QuranAudioCompletionDecision decide({
    required bool singleAyahTestMode,
    required int currentAyahIteration,
    required int ayahRepeatCount,
    required int currentRangeIteration,
    required int rangeRepeatCount,
    required QuranRepeatScope repeatScope,
    required QuranReviewMode reviewMode,
    required QuranAyahRange activeRange,
    required int surah,
    required int ayah,
  }) {
    if (singleAyahTestMode) {
      return QuranAudioCompletionDecision(
        action: QuranCompletionAction.singleTestFinished,
        nextAyahIteration: currentAyahIteration,
        nextRangeIteration: currentRangeIteration,
      );
    }
    if (currentAyahIteration < ayahRepeatCount) {
      return QuranAudioCompletionDecision(
        action: QuranCompletionAction.repeatCurrentAyah,
        nextAyahIteration: currentAyahIteration + 1,
        nextRangeIteration: currentRangeIteration,
        targetSurah: surah,
        targetAyah: ayah,
        applyTestDelay: false,
      );
    }
    final next = QuranAudioRangeHelper.peekNextAyah(activeRange, surah, ayah);
    if (next != null) {
      return QuranAudioCompletionDecision(
        action: QuranCompletionAction.advanceNextAyah,
        nextAyahIteration: 1,
        nextRangeIteration: currentRangeIteration,
        targetSurah: next.$1,
        targetAyah: next.$2,
        applyTestDelay: reviewMode == QuranReviewMode.testBeforeAudio,
      );
    }
    final shouldLoopRange =
        rangeRepeatCount == 0 || currentRangeIteration < rangeRepeatCount;
    if (shouldLoopRange && repeatScope != QuranRepeatScope.continuous) {
      return QuranAudioCompletionDecision(
        action: QuranCompletionAction.loopRangeStart,
        nextAyahIteration: 1,
        nextRangeIteration: currentRangeIteration + 1,
        targetSurah: activeRange.startSurah,
        targetAyah: activeRange.startAyah,
        applyTestDelay: reviewMode == QuranReviewMode.testBeforeAudio,
      );
    }
    return QuranAudioCompletionDecision(
      action: QuranCompletionAction.finished,
      nextAyahIteration: 1,
      nextRangeIteration: currentRangeIteration,
    );
  }
}
