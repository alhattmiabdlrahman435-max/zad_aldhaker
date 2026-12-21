import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getPageNumber, getVerse, getVerseCount;

import '../models/quran_surah_metadata.dart';

/// A single search hit in Section 3 (`[2.3]` Fast Ayah Search).
class NahhasAyahSearchHit {
  const NahhasAyahSearchHit({
    required this.surah,
    required this.ayah,
    required this.pageNumber,
    required this.surahNameAr,
    required this.verseText,
  });

  final int surah;
  final int ayah;
  final int pageNumber;
  final String surahNameAr;
  final String verseText;
}

class _IndexedAyah {
  const _IndexedAyah({
    required this.surah,
    required this.ayah,
    required this.page,
    required this.surahNorm,
    required this.surahNameAr,
    required this.textNorm,
    required this.verseText,
  });

  final int surah;
  final int ayah;
  final int page;
  final String surahNorm;
  final String surahNameAr;
  final String textNorm;
  final String verseText;
}

/// Fast, in-memory diacritic-free Quran search engine strictly for Section 3.
class NahhasAyahSearchService {
  NahhasAyahSearchService._();
  static final NahhasAyahSearchService instance = NahhasAyahSearchService._();

  static final RegExp _diacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );

  List<_IndexedAyah>? _index;

  /// Normalizes Arabic text by removing tashkeel, tatweel, and unifying hamza/alif/ya/ta.
  static String normalizeArabic(String input) {
    var s = input.replaceAll(_diacritics, '');
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    // Convert Arabic-Indic digits to ASCII digits
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      s = s.replaceAll(arabicDigits[i], '$i');
    }
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  void _ensureIndex() {
    if (_index != null) return;
    final list = <_IndexedAyah>[];
    for (var s = 1; s <= 114; s++) {
      final sName = QuranSurahMetadata.nameAr(s);
      final sNorm = normalizeArabic(sName);
      final count = getVerseCount(s);
      for (var a = 1; a <= count; a++) {
        final v = getVerse(s, a);
        list.add(_IndexedAyah(
          surah: s,
          ayah: a,
          page: getPageNumber(s, a),
          surahNorm: sNorm,
          surahNameAr: sName,
          textNorm: normalizeArabic(v),
          verseText: v,
        ));
      }
    }
    _index = list;
  }

  /// Searches by `surah:ayah`, `surahName ayah`, surah name, or diacritic-free verse text.
  List<NahhasAyahSearchHit> search(String rawQuery, {int limit = 50}) {
    final q = normalizeArabic(rawQuery);
    if (q.isEmpty) return const [];
    _ensureIndex();
    final idx = _index!;

    // 1. Direct `surah:ayah` (e.g. `2:255`)
    final colonMatch = RegExp(r'^(\d{1,3})\s*[:\- ]\s*(\d{1,3})$').firstMatch(q);
    if (colonMatch != null) {
      final s = int.tryParse(colonMatch.group(1)!) ?? 0;
      final a = int.tryParse(colonMatch.group(2)!) ?? 0;
      if (s >= 1 && s <= 114 && a >= 1 && a <= getVerseCount(s)) {
        return [
          NahhasAyahSearchHit(
            surah: s,
            ayah: a,
            pageNumber: getPageNumber(s, a),
            surahNameAr: QuranSurahMetadata.nameAr(s),
            verseText: getVerse(s, a),
          ),
        ];
      }
    }

    // 2. `surahName ayahNumber` (e.g. `البقرة 255`)
    final parts = q.split(' ');
    if (parts.length == 2) {
      final aNum = int.tryParse(parts[1]);
      if (aNum != null && aNum > 0) {
        final hits = <NahhasAyahSearchHit>[];
        for (final e in idx) {
          if (e.ayah == aNum && e.surahNorm.contains(parts[0])) {
            hits.add(_toHit(e));
            if (hits.length >= limit) break;
          }
        }
        if (hits.isNotEmpty) return hits;
      }
    }

    // 3. Surah name or verse text substring match
    final hits = <NahhasAyahSearchHit>[];
    for (final e in idx) {
      if (e.textNorm.contains(q) || (e.ayah == 1 && e.surahNorm.contains(q))) {
        hits.add(_toHit(e));
        if (hits.length >= limit) break;
      }
    }
    return hits;
  }

  NahhasAyahSearchHit _toHit(_IndexedAyah e) => NahhasAyahSearchHit(
        surah: e.surah,
        ayah: e.ayah,
        pageNumber: e.page,
        surahNameAr: e.surahNameAr,
        verseText: e.verseText,
      );
}
