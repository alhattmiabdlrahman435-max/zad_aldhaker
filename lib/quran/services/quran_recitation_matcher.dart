import '../models/quran_surah_metadata.dart';

/// Result of evaluating a newly spoken word (or merged pair) against the cursor.
sealed class RecitationStepOutcome {
  const RecitationStepOutcome();
}

class RecitationWordMatched extends RecitationStepOutcome {
  final int ayahIdx;
  final int newWordIdx; // 1-based revealed count (next expected word index)
  final bool ayahCompleted;
  final int consumedSpokenCount; // 1 for single word, 2 if two STT words merged

  const RecitationWordMatched({
    required this.ayahIdx,
    required this.newWordIdx,
    required this.ayahCompleted,
    this.consumedSpokenCount = 1,
  });
}

class RecitationMistakeDetected extends RecitationStepOutcome {
  final int ayahIdx;
  final int wordIdx;
  final String expectedText;
  final String spokenText;
  final bool isAyahStartError;

  const RecitationMistakeDetected({
    required this.ayahIdx,
    required this.wordIdx,
    required this.expectedText,
    required this.spokenText,
    required this.isAyahStartError,
  });
}

/// Flexible Arabic recitation matcher modeled on Tarteel-style sliding-window
/// alignment:
/// - Normalizes Uthmani & Imla'i spellings (`باسم`/`بسم`, `الرحمان`/`الرحمن`,
///   `الصلوة`/`الصلاة`, alef/hamza/taa-marbuta/alef-maqsura).
/// - Supports 2-to-1 STT word merging (e.g. `"يا ايها"` -> `"ياأيها"`).
/// - Uses a 3-word lookahead in the current ayah + next-ayah start detection so
///   the cursor never gets stuck if STT drops or merges a word.
class QuranRecitationMatcher {
  static final RegExp _nonArabicSpaceRegex = RegExp(r'[^\u0621-\u064A0-9\s]+');

  static String normalizeArabic(String input) {
    final base = QuranSurahMetadata.normalizeArabicForSearch(input);
    return base
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(_nonArabicSpaceRegex, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> tokenize(String input) {
    final norm = normalizeArabic(input);
    if (norm.isEmpty) return const [];
    return norm.split(' ').where((w) => w.isNotEmpty).toList(growable: false);
  }

  static int editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    if ((a.length - b.length).abs() > 3) return 4;

    final prev = List<int>.generate(b.length + 1, (j) => j);
    final curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  /// Strips silent/phonetic alef & common STT prefixes (`ال`, `و`, `ب`, `ف`, `ل`)
  /// when comparing Arabic words from speech recognition.
  static String _phoneticCore(String w) {
    var s = w.replaceAll('ا', '');
    if (s.startsWith('و') && s.length >= 4) s = s.substring(1);
    return s;
  }

  static bool wordsMatch(String spoken, String target) {
    if (spoken.isEmpty || target.isEmpty) return false;
    if (spoken == target) return true;

    // Handle `بسم` vs `باسم`, `الرحمن` vs `الرحمان`, `ملك` vs `مالك`
    final sNoAlef = spoken.replaceAll('ا', '');
    final tNoAlef = target.replaceAll('ا', '');
    if (sNoAlef.isNotEmpty && sNoAlef == tNoAlef) return true;

    final sCore = _phoneticCore(spoken);
    final tCore = _phoneticCore(target);
    if (sCore.isNotEmpty && sCore == tCore) return true;

    if (target.length >= 4 && spoken.length >= 4) {
      return editDistance(spoken, target) <= 1 ||
          editDistance(sNoAlef, tNoAlef) <= 1;
    }
    if (target.length >= 3 && spoken.length >= 3) {
      return editDistance(spoken, target) <= 1;
    }
    // 2-letter words like `من`, `في`, `ما`, `لا`, `قل`, `هم`: allow exact or 1-char alef diff
    return sNoAlef == tNoAlef && sNoAlef.isNotEmpty;
  }

  /// Evaluates [spokenWord] (and optional [nextSpokenWord] for 2-to-1 merging
  /// like `"يا ايها"` -> `"ياأيها"`) against `(cursorAyahIdx, cursorWordIdx)`.
  static RecitationStepOutcome? evaluateWord({
    required String spokenWord,
    String? nextSpokenWord,
    required List<List<String>> pageNormalizedAyahWords,
    required List<List<String>> pageReadableAyahWords,
    required int cursorAyahIdx,
    required int cursorWordIdx,
    bool allowMistakeReport = true,
  }) {
    if (spokenWord.isEmpty ||
        cursorAyahIdx < 0 ||
        cursorAyahIdx >= pageNormalizedAyahWords.length) {
      return null;
    }

    final ayahWords = pageNormalizedAyahWords[cursorAyahIdx];
    if (cursorWordIdx < 0 || cursorWordIdx >= ayahWords.length) {
      return null;
    }

    final mergedPair = nextSpokenWord != null
        ? '$spokenWord$nextSpokenWord'
        : null;

    // 1. Direct match on expected word (single or merged 2-to-1)
    if (wordsMatch(spokenWord, ayahWords[cursorWordIdx])) {
      final nextWord = cursorWordIdx + 1;
      return RecitationWordMatched(
        ayahIdx: cursorAyahIdx,
        newWordIdx: nextWord,
        ayahCompleted: nextWord >= ayahWords.length,
        consumedSpokenCount: 1,
      );
    }
    if (mergedPair != null &&
        wordsMatch(mergedPair, ayahWords[cursorWordIdx])) {
      final nextWord = cursorWordIdx + 1;
      return RecitationWordMatched(
        ayahIdx: cursorAyahIdx,
        newWordIdx: nextWord,
        ayahCompleted: nextWord >= ayahWords.length,
        consumedSpokenCount: 2,
      );
    }

    // 2. Sliding lookahead (up to +3 words in current ayah) so STT drops never freeze cursor
    final maxLookahead = (cursorWordIdx + 3).clamp(0, ayahWords.length - 1);
    for (int j = cursorWordIdx + 1; j <= maxLookahead; j++) {
      if (wordsMatch(spokenWord, ayahWords[j])) {
        final nextWord = j + 1;
        return RecitationWordMatched(
          ayahIdx: cursorAyahIdx,
          newWordIdx: nextWord,
          ayahCompleted: nextWord >= ayahWords.length,
          consumedSpokenCount: 1,
        );
      }
      if (mergedPair != null && wordsMatch(mergedPair, ayahWords[j])) {
        final nextWord = j + 1;
        return RecitationWordMatched(
          ayahIdx: cursorAyahIdx,
          newWordIdx: nextWord,
          ayahCompleted: nextWord >= ayahWords.length,
          consumedSpokenCount: 2,
        );
      }
    }

    // 3. Lookahead into the start of the next 1-2 ayahs if near the end of current ayah
    if (cursorWordIdx >= ayahWords.length - 2) {
      final maxAyahLook = (cursorAyahIdx + 2).clamp(
        0,
        pageNormalizedAyahWords.length - 1,
      );
      for (int a = cursorAyahIdx + 1; a <= maxAyahLook; a++) {
        final nextAyah = pageNormalizedAyahWords[a];
        if (nextAyah.isNotEmpty && wordsMatch(spokenWord, nextAyah[0])) {
          return RecitationWordMatched(
            ayahIdx: a,
            newWordIdx: 1,
            ayahCompleted: 1 >= nextAyah.length,
            consumedSpokenCount: 1,
          );
        }
      }
    }

    if (!allowMistakeReport || spokenWord.length < 2) {
      return null;
    }

    final readableWords = pageReadableAyahWords[cursorAyahIdx];
    final isStartOfAyah = cursorWordIdx == 0;

    if (isStartOfAyah) {
      final previewCount = readableWords.length.clamp(1, 3);
      final expectedPreview = readableWords.take(previewCount).join(' ');
      return RecitationMistakeDetected(
        ayahIdx: cursorAyahIdx,
        wordIdx: 0,
        expectedText: expectedPreview,
        spokenText: spokenWord,
        isAyahStartError: true,
      );
    }

    final expectedWord = cursorWordIdx < readableWords.length
        ? readableWords[cursorWordIdx]
        : ayahWords[cursorWordIdx];

    return RecitationMistakeDetected(
      ayahIdx: cursorAyahIdx,
      wordIdx: cursorWordIdx,
      expectedText: expectedWord,
      spokenText: spokenWord,
      isAyahStartError: false,
    );
  }
}

