import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getPageNumber, getVerse, getVerseCount, totalSurahCount;
import '../models/quran_surah_metadata.dart';
import 'quran_tafsir_service.dart';

/// Represents a lexically similar ayah elsewhere in the Quran (`المتشابهات`).
class SimilarAyahMatch {
  final int surah;
  final int ayah;
  final int page;
  final String sharedPhrase;
  final String text;

  const SimilarAyahMatch({
    required this.surah,
    required this.ayah,
    required this.page,
    required this.sharedPhrase,
    required this.text,
  });
}

/// Offline n-gram index across all 6,236 Quranic verses for instant detection
/// of verbal similarities (`متشابهات القرآن`) without any external network call.
class QuranMutashabihatService {
  static bool _indexed = false;
  static final Map<String, List<int>> _triGramIndex = <String, List<int>>{};
  static final List<(int surah, int ayah, List<String> normWords)> _verses =
      <(int, int, List<String>)>[];

  static void ensureIndexed() {
    if (_indexed) return;
    _indexed = true;
    for (int s = 1; s <= totalSurahCount; s++) {
      final count = getVerseCount(s);
      for (int a = 1; a <= count; a++) {
        final raw =
            QuranTafsirService.getArabicAyahText(s, a) ??
            getVerse(s, a, verseEndSymbol: false);
        final norm = QuranSurahMetadata.normalizeArabicForSearch(raw);
        final words =
            norm.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
        final idx = _verses.length;
        _verses.add((s, a, words));
        if (words.length >= 3) {
          for (int i = 0; i <= words.length - 3; i++) {
            final key = '${words[i]} ${words[i + 1]} ${words[i + 2]}';
            final bucket = _triGramIndex.putIfAbsent(key, () => <int>[]);
            if (bucket.isEmpty || bucket.last != idx) {
              bucket.add(idx);
            }
          }
        }
      }
    }
  }

  /// Returns up to [limit] verses sharing distinctive 3+ word sequences
  /// with `[surah]:[ayah]`, prioritized by longest/most-specific overlap.
  static List<SimilarAyahMatch> findSimilarAyahs(
    int surah,
    int ayah, {
    int limit = 12,
  }) {
    ensureIndexed();
    final targetIdx = _verses.indexWhere((v) => v.$1 == surah && v.$2 == ayah);
    if (targetIdx < 0) return const [];

    final targetWords = _verses[targetIdx].$3;
    if (targetWords.length < 3) return const [];

    final hitScore = <int, int>{};
    final hitPhrase = <int, String>{};

    for (int i = 0; i <= targetWords.length - 3; i++) {
      final key =
          '${targetWords[i]} ${targetWords[i + 1]} ${targetWords[i + 2]}';
      final bucket = _triGramIndex[key];
      if (bucket == null || bucket.length <= 1 || bucket.length > 45) {
        continue; // Ignore hyper-common formulas (>45 occurrences)
      }
      for (final otherIdx in bucket) {
        if (otherIdx == targetIdx) continue;
        hitScore[otherIdx] = (hitScore[otherIdx] ?? 0) + 1;
        hitPhrase.putIfAbsent(otherIdx, () => key);
      }
    }

    if (hitScore.isEmpty) return const [];

    final sorted = hitScore.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final matches = <SimilarAyahMatch>[];
    for (final entry in sorted.take(limit)) {
      final (s, a, _) = _verses[entry.key];
      final text =
          QuranTafsirService.getArabicAyahText(s, a) ??
          getVerse(s, a, verseEndSymbol: false);
      matches.add(
        SimilarAyahMatch(
          surah: s,
          ayah: a,
          page: getPageNumber(s, a),
          sharedPhrase: hitPhrase[entry.key] ?? '',
          text: text,
        ),
      );
    }
    return matches;
  }

  /// Fast check whether `[surah]:[ayah]` has at least one verbal match.
  static bool hasSimilarAyahs(int surah, int ayah) =>
      findSimilarAyahs(surah, ayah, limit: 1).isNotEmpty;
}

/// Cumulative multi-ayah copy buffer (`إلحاق بالنسخ`) inspired by Madinah Mushaf.
class QuranCopyAccumulator extends ChangeNotifier {
  QuranCopyAccumulator._();

  static final QuranCopyAccumulator instance = QuranCopyAccumulator._();

  final List<({int surah, int ayah, String formatted})> _items = [];

  int get count => _items.length;
  bool get isEmpty => _items.isEmpty;

  bool contains(int surah, int ayah) =>
      _items.any((e) => e.surah == surah && e.ayah == ayah);

  void appendAyah(int surah, int ayah) {
    if (contains(surah, ayah)) return;
    final cleanText =
        QuranTafsirService.getArabicAyahText(surah, ayah) ??
        getVerse(surah, ayah, verseEndSymbol: false);
    final line =
        '﴿$cleanText﴾ [سورة ${QuranSurahMetadata.nameAr(surah)}: $ayah]';
    _items.add((surah: surah, ayah: ayah, formatted: line));
    notifyListeners();
  }

  Future<String> copyAllToClipboard() async {
    final text = _items.map((e) => e.formatted).join('\n\n');
    if (text.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: text));
    }
    return text;
  }

  Future<void> copySingleAyah(int surah, int ayah) async {
    final cleanText =
        QuranTafsirService.getArabicAyahText(surah, ayah) ??
        getVerse(surah, ayah, verseEndSymbol: false);
    await Clipboard.setData(
      ClipboardData(
        text: '﴿$cleanText﴾ [سورة ${QuranSurahMetadata.nameAr(surah)}: $ayah]',
      ),
    );
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }
}
