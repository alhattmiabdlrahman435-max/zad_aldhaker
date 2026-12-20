import 'dart:ui' show Offset, Rect;

import 'quran_nahhas_mushaf_models.dart';

/// Interactive margin/footnote hitbox mapped in normalized coordinates (0..1)
/// over the original PDF page dimensions.
class NahhasMarginHitbox {
  const NahhasMarginHitbox({
    required this.id,
    required this.pdfPage,
    required this.isFootnote,
    required this.yPt,
    required this.leftPct,
    required this.topPct,
    required this.widthPct,
    required this.heightPct,
    required this.linked,
    required this.verificationStatus,
  });

  final String id;
  final int pdfPage;
  final bool isFootnote;
  final double yPt;
  final double leftPct;
  final double topPct;
  final double widthPct;
  final double heightPct;
  final bool linked;
  final NahhasVerificationStatus verificationStatus;

  factory NahhasMarginHitbox.fromJson(Map<String, dynamic> j) =>
      NahhasMarginHitbox(
        id: (j['id'] as String?) ?? '',
        pdfPage: (j['pdf_page'] as num?)?.toInt() ?? 1,
        isFootnote: (j['is_footnote'] as bool?) ?? false,
        yPt: (j['y_pt'] as num?)?.toDouble() ?? 100.0,
        leftPct: (j['left_pct'] as num?)?.toDouble() ?? 0.68,
        topPct: (j['top_pct'] as num?)?.toDouble() ?? 0.1,
        widthPct: (j['width_pct'] as num?)?.toDouble() ?? 0.3,
        heightPct: (j['height_pct'] as num?)?.toDouble() ?? 0.05,
        linked: (j['linked'] as bool?) ?? false,
        verificationStatus: NahhasVerificationStatus.fromWire(
          j['verification_status'] as String?,
        ),
      );
}

/// Verified Ayah-number badge hitbox mapped in normalized coordinates (0..1)
/// strictly from `ayah_markers` bboxes in `m1_extracted.json`.
class NahhasAyahHitbox {
  const NahhasAyahHitbox({
    required this.surah,
    required this.ayah,
    required this.leftPct,
    required this.topPct,
    required this.widthPct,
    required this.heightPct,
  });

  final int surah;
  final int ayah;
  final double leftPct;
  final double topPct;
  final double widthPct;
  final double heightPct;

  String get keyId => '${surah}_$ayah';

  factory NahhasAyahHitbox.fromJson(Map<String, dynamic> j) => NahhasAyahHitbox(
    surah: (j['surah'] as num).toInt(),
    ayah: (j['ayah'] as num).toInt(),
    leftPct: (j['left_pct'] as num).toDouble(),
    topPct: (j['top_pct'] as num).toDouble(),
    widthPct: (j['width_pct'] as num).toDouble(),
    heightPct: (j['height_pct'] as num).toDouble(),
  );
}

/// Authoritative metadata for a single original PDF page (1..605).
class NahhasOriginalPage {
  const NahhasOriginalPage({
    required this.pdfPage,
    required this.printedPage,
    required this.isIntro,
    required this.widthPt,
    required this.heightPt,
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
    required this.surahStarts,
    required this.highlightCount,
    required this.marginCount,
    required this.footnoteCount,
    required this.hitboxes,
    this.ayahHitboxes = const [],
  });

  final int pdfPage;
  final int? printedPage;
  final bool isIntro;
  final double widthPt;
  final double heightPt;
  final int? startSurah;
  final int? startAyah;
  final int? endSurah;
  final int? endAyah;
  final List<int> surahStarts;
  final int highlightCount;
  final int marginCount;
  final int footnoteCount;
  final List<NahhasMarginHitbox> hitboxes;
  final List<NahhasAyahHitbox> ayahHitboxes;

  double get aspectRatio => heightPt > 0 ? widthPt / heightPt : 484.8 / 700.2;

  String get assetPath =>
      'assets/quran/nahhas_qaloon_pages/p${pdfPage.toString().padLeft(4, '0')}.webp';

  factory NahhasOriginalPage.fromJson(Map<String, dynamic> j) {
    final rng = j['range'] as List?;
    final rawHitboxes = (j['hitboxes'] as List?) ?? const [];
    final rawAyahHitboxes = (j['ayah_hitboxes'] as List?) ?? const [];
    final rawStarts = (j['surah_starts'] as List?) ?? const [];
    return NahhasOriginalPage(
      pdfPage: (j['pdf_page'] as num).toInt(),
      printedPage: (j['printed_page'] as num?)?.toInt(),
      isIntro: (j['is_intro'] as bool?) ?? false,
      widthPt: (j['width_pt'] as num?)?.toDouble() ?? 484.8,
      heightPt: (j['height_pt'] as num?)?.toDouble() ?? 700.2,
      startSurah: rng != null && rng.length >= 4 ? (rng[0] as num).toInt() : null,
      startAyah: rng != null && rng.length >= 4 ? (rng[1] as num).toInt() : null,
      endSurah: rng != null && rng.length >= 4 ? (rng[2] as num).toInt() : null,
      endAyah: rng != null && rng.length >= 4 ? (rng[3] as num).toInt() : null,
      surahStarts: rawStarts.map((e) => (e as num).toInt()).toList(growable: false),
      highlightCount: (j['highlight_count'] as num?)?.toInt() ?? 0,
      marginCount: (j['margin_count'] as num?)?.toInt() ?? 0,
      footnoteCount: (j['footnote_count'] as num?)?.toInt() ?? 0,
      hitboxes: rawHitboxes
          .whereType<Map>()
          .map((e) => NahhasMarginHitbox.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      ayahHitboxes: rawAyahHitboxes
          .whereType<Map>()
          .map((e) => NahhasAyahHitbox.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
    );
  }
}

/// Surah-to-PDF-page mapping entry (supports both Surah jump and Ayah jump).
class NahhasSurahPageEntry {
  const NahhasSurahPageEntry({
    required this.number,
    required this.name,
    required this.ayahCount,
    required this.firstPdfPage,
    required this.lastPdfPage,
    required this.ayahPages,
  });

  final int number;
  final String name;
  final int ayahCount;
  final int firstPdfPage;
  final int lastPdfPage;
  final Map<int, int> ayahPages;

  int pdfPageForAyah(int ayah) {
    final direct = ayahPages[ayah];
    if (direct != null) return direct;
    if (ayahPages.isEmpty) return firstPdfPage;
    int bestAyah = -1;
    int bestPage = firstPdfPage;
    for (final entry in ayahPages.entries) {
      if (entry.key <= ayah && entry.key > bestAyah) {
        bestAyah = entry.key;
        bestPage = entry.value;
      }
    }
    return bestPage;
  }

  factory NahhasSurahPageEntry.fromJson(Map<String, dynamic> j) {
    final rawMap = (j['ayah_pages'] as Map?) ?? const {};
    final map = <int, int>{};
    rawMap.forEach((k, v) {
      final key = int.tryParse(k.toString());
      if (key != null && v is num) map[key] = v.toInt();
    });
    return NahhasSurahPageEntry(
      number: (j['number'] as num).toInt(),
      name: (j['name'] as String?) ?? '',
      ayahCount: (j['ayah_count'] as num?)?.toInt() ?? 0,
      firstPdfPage: (j['first_pdf_page'] as num?)?.toInt() ?? 3,
      lastPdfPage: (j['last_pdf_page'] as num?)?.toInt() ?? 3,
      ayahPages: map,
    );
  }
}

/// Full offline page & hitbox index for an Ali Al-Nahhas Original-Layout Mushaf.
class NahhasPageIndexData {
  NahhasPageIndexData({
    required this.pdfTotalPages,
    required this.pages,
    required this.surahs,
  });

  final int pdfTotalPages;
  final List<NahhasOriginalPage> pages;
  final List<NahhasSurahPageEntry> surahs;

  NahhasOriginalPage pageByPdfNumber(int pdfPage) {
    final idx = (pdfPage - 1).clamp(0, pages.length - 1);
    return pages[idx];
  }

  NahhasSurahPageEntry? surahByNumber(int surah) {
    if (surah < 1 || surah > surahs.length) return null;
    final direct = surahs[surah - 1];
    if (direct.number == surah) return direct;
    for (final s in surahs) {
      if (s.number == surah) return s;
    }
    return null;
  }

  int pdfPageForSurahAyah(int surah, int ayah) {
    final s = surahByNumber(surah);
    if (s == null) return 3;
    return s.pdfPageForAyah(ayah).clamp(1, pdfTotalPages);
  }

  String surahLabelForPage(NahhasOriginalPage page) {
    if (page.pdfPage == 1) return 'غلاف المصحف';
    if (page.pdfPage == 2) return 'دليل الألوان والرموز';
    final sNum = page.surahStarts.isNotEmpty
        ? page.surahStarts.first
        : page.startSurah;
    if (sNum == null) return 'مصحف قالون';
    final s = surahByNumber(sNum);
    return s != null ? 'سورة ${s.name}' : 'مصحف قالون';
  }

  factory NahhasPageIndexData.fromJson(Map<String, dynamic> j) {
    final rawPages = (j['pages'] as List?) ?? const [];
    final rawSurahs = (j['surahs'] as List?) ?? const [];
    return NahhasPageIndexData(
      pdfTotalPages: (j['pdf_total_pages'] as num?)?.toInt() ?? rawPages.length,
      pages: rawPages
          .whereType<Map>()
          .map((e) => NahhasOriginalPage.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      surahs: rawSurahs
          .whereType<Map>()
          .map((e) => NahhasSurahPageEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
    );
  }
}

/// Complete multi-line interactive Ayah Object on an illustrated Qaloon page.
/// Each [Rect] in [rects] is normalized in `0.0..1.0` relative to `refW x refH`.
class NahhasAyahObject {
  const NahhasAyahObject({
    required this.surah,
    required this.ayahMadani,
    required this.ayahKufi,
    required this.rects,
  });

  final int surah;
  final int ayahMadani;
  final int ayahKufi;
  final List<Rect> rects;

  String get madaniKey => '$surah:$ayahMadani';
  String get kufiKey => '$surah:$ayahKufi';

  bool containsNormalized(Offset pt, {double pad = 0.004}) {
    for (final r in rects) {
      if (pt.dx >= r.left - pad &&
          pt.dx <= r.right + pad &&
          pt.dy >= r.top - pad &&
          pt.dy <= r.bottom + pad) {
        return true;
      }
    }
    return false;
  }

  factory NahhasAyahObject.fromJson(Map<String, dynamic> j) {
    final rawRects = (j['rects'] as List?) ?? const [];
    final rects = <Rect>[];
    for (final r in rawRects) {
      if (r is List && r.length >= 4) {
        rects.add(
          Rect.fromLTWH(
            (r[0] as num).toDouble(),
            (r[1] as num).toDouble(),
            (r[2] as num).toDouble(),
            (r[3] as num).toDouble(),
          ),
        );
      }
    }
    return NahhasAyahObject(
      surah: (j['surah'] as num).toInt(),
      ayahMadani: (j['ayah_madani'] as num).toInt(),
      ayahKufi: (j['ayah_kufi'] as num).toInt(),
      rects: rects,
    );
  }
}

/// 604-page Multi-rect Ayah Objects index for illustrated Qaloon Mushaf pages.
class NahhasAyahRectsData {
  const NahhasAyahRectsData({
    required this.refW,
    required this.refH,
    required this.totalPages,
    required this.pages,
  });

  final double refW;
  final double refH;
  final int totalPages;
  final Map<int, List<NahhasAyahObject>> pages;

  double get aspectRatio => refH > 0 ? refW / refH : 625.0 / 970.0;

  String pageAssetPath(int page) =>
      'assets/quran/nahhas/qaloon/page${page.clamp(1, totalPages).toString().padLeft(3, '0')}.webp';

  List<NahhasAyahObject> ayahsOnPage(int page) => pages[page] ?? const [];

  NahhasAyahObject? hitTest(int page, Offset normalizedPt) {
    for (final obj in ayahsOnPage(page)) {
      if (obj.containsNormalized(normalizedPt)) return obj;
    }
    return null;
  }

  factory NahhasAyahRectsData.fromJson(Map<String, dynamic> j) {
    final rawPages = (j['pages'] as Map?) ?? const {};
    final map = <int, List<NahhasAyahObject>>{};
    rawPages.forEach((k, v) {
      final p = int.tryParse(k.toString());
      if (p != null && v is List) {
        map[p] = v
            .whereType<Map>()
            .map((e) => NahhasAyahObject.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      }
    });
    return NahhasAyahRectsData(
      refW: (j['ref_w'] as num?)?.toDouble() ?? 625.0,
      refH: (j['ref_h'] as num?)?.toDouble() ?? 970.0,
      totalPages: (j['total_pages'] as num?)?.toInt() ?? 604,
      pages: map,
    );
  }
}
