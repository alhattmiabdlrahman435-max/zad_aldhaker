import 'dart:math' as math;
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getPageData, getPageNumber, getVerse, getVerseCount, totalPagesCount;
import '../models/quran_surah_metadata.dart';
import 'quran_hifz_analytics_store.dart';
import 'quran_similarity_service.dart';
import 'quran_tafsir_service.dart';

enum SmartQuizScope {
  currentPage,
  errorAndDuePriority,
  mutashabihat,
}

class SmartQuizQuestion {
  final int surah;
  final int ayah;
  final int pageNumber;
  final String promptSnippet;
  final String hiddenContinuation;
  final String fullAyahText;
  final List<String> choices;
  final int correctChoiceIndex;
  final String sourceTag;

  const SmartQuizQuestion({
    required this.surah,
    required this.ayah,
    required this.pageNumber,
    required this.promptSnippet,
    required this.hiddenContinuation,
    required this.fullAyahText,
    required this.choices,
    required this.correctChoiceIndex,
    required this.sourceTag,
  });
}

/// Generates non-spoiling Quran memorization quiz questions from:
/// 1) Current Mushaf page verses
/// 2) Error-weighted & due SRS history (`QuranHifzAnalyticsStore`)
/// 3) Verbal similarities (`QuranMutashabihatService`)
class QuranSmartQuizGenerator {
  static Future<List<SmartQuizQuestion>> generate({
    required SmartQuizScope scope,
    required int currentPage,
    int maxQuestions = 6,
    int riwayahId = 0,
    int? seed,
  }) async {
    final targets = <(int surah, int ayah, String tag)>[];

    if (scope == SmartQuizScope.errorAndDuePriority) {
      final overview = await QuranHifzAnalyticsStore.instance.loadOverview(
        riwayahId: riwayahId,
      );
      for (final m in overview.topMistakes) {
        targets.add((m.surah, m.ayah, 'خطأ متكرر (×${m.repeatCount})'));
      }
      for (final c in overview.dueToday) {
        if (c.surah > 0 && c.ayah > 0) {
          targets.add((c.surah, c.ayah, 'مستحق للمراجعة'));
        }
      }
      for (final c in overview.weakCards) {
        if (c.surah > 0 && c.ayah > 0) {
          targets.add((c.surah, c.ayah, 'موضع يحتاج تثبيتاً'));
        }
      }
    }

    if (targets.isEmpty) {
      final safePage = currentPage.clamp(1, totalPagesCount);
      final pageData = getPageData(safePage);
      for (final seg in pageData) {
        final s = (seg['surah'] as num).toInt();
        final start = (seg['start'] as num).toInt();
        final end = (seg['end'] as num).toInt();
        for (int a = start; a <= end; a++) {
          if (scope == SmartQuizScope.mutashabihat) {
            if (QuranMutashabihatService.hasSimilarAyahs(s, a)) {
              targets.add((s, a, 'آية متشابهة'));
            }
          } else {
            targets.add((s, a, 'صفحة $safePage'));
          }
        }
      }
    }

    // If mutashabihat mode on a page with no matches, widen search to nearby pages.
    if (scope == SmartQuizScope.mutashabihat && targets.isEmpty) {
      for (int delta = 1; delta <= 5 && targets.length < maxQuestions; delta++) {
        for (final p in [currentPage + delta, currentPage - delta]) {
          if (p < 1 || p > totalPagesCount) continue;
          for (final seg in getPageData(p)) {
            final s = (seg['surah'] as num).toInt();
            final start = (seg['start'] as num).toInt();
            final end = (seg['end'] as num).toInt();
            for (int a = start; a <= end; a++) {
              if (QuranMutashabihatService.hasSimilarAyahs(s, a)) {
                targets.add((s, a, 'متشابهات ص $p'));
              }
            }
          }
        }
      }
    }

    final seen = <String>{};
    final questions = <SmartQuizQuestion>[];
    final rng = math.Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    if (scope != SmartQuizScope.errorAndDuePriority && targets.length > maxQuestions) {
      targets.shuffle(rng);
    }

    for (final (s, a, tag) in targets) {
      if (questions.length >= maxQuestions) break;
      final key = '$s:$a';
      if (!seen.add(key)) continue;

      final q = _buildQuestion(s, a, tag, rng);
      if (q != null) questions.add(q);
    }
    return questions;
  }

  static SmartQuizQuestion? _buildQuestion(
    int surah,
    int ayah,
    String tag,
    math.Random rng,
  ) {
    final fullText = _cleanAyahText(surah, ayah);
    final words = fullText
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length < 2) return null;

    final splitIdx = math.max(1, (words.length * 0.42).floor().clamp(1, words.length - 1));
    final prompt = words.take(splitIdx).join(' ');
    final answer = words.skip(splitIdx).join(' ');

    final distractors = <String>[];
    final simMatches = QuranMutashabihatService.findSimilarAyahs(
      surah,
      ayah,
      limit: 6,
    );
    for (final m in simMatches) {
      final tail = _tailSnippet(m.text);
      if (tail.isNotEmpty && tail != answer && !distractors.contains(tail)) {
        distractors.add(tail);
      }
      if (distractors.length >= 3) break;
    }

    final surahCount = getVerseCount(surah);
    for (int offset in [1, -1, 2, -2, 3]) {
      if (distractors.length >= 3) break;
      final otherAyah = ayah + offset;
      if (otherAyah < 1 || otherAyah > surahCount) continue;
      final tail = _tailSnippet(_cleanAyahText(surah, otherAyah));
      if (tail.isNotEmpty && tail != answer && !distractors.contains(tail)) {
        distractors.add(tail);
      }
    }

    // Fallback distractors from Al-Baqarah if surah is very short (e.g. Al-Ikhlas)
    for (int fallbackAyah = 2; fallbackAyah <= 10 && distractors.length < 3; fallbackAyah++) {
      final tail = _tailSnippet(_cleanAyahText(2, fallbackAyah));
      if (tail.isNotEmpty && tail != answer && !distractors.contains(tail)) {
        distractors.add(tail);
      }
    }

    final choices = <String>[answer, ...distractors.take(3)];
    choices.shuffle(rng);
    final correctIdx = choices.indexOf(answer);

    return SmartQuizQuestion(
      surah: surah,
      ayah: ayah,
      pageNumber: getPageNumber(surah, ayah).clamp(1, totalPagesCount),
      promptSnippet: prompt,
      hiddenContinuation: answer,
      fullAyahText: fullText,
      choices: choices,
      correctChoiceIndex: correctIdx,
      sourceTag: '$tag • ${QuranSurahMetadata.nameAr(surah)}',
    );
  }

  static String _cleanAyahText(int surah, int ayah) =>
      (QuranTafsirService.getArabicAyahText(surah, ayah) ??
              getVerse(surah, ayah, verseEndSymbol: false))
          .trim();

  static String _tailSnippet(String text) {
    final words = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length < 2) return text.trim();
    final splitIdx = math.max(1, (words.length * 0.42).floor().clamp(1, words.length - 1));
    return words.skip(splitIdx).join(' ');
  }
}
