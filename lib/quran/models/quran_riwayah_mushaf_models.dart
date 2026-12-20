import 'dart:ui' show Offset, Path, Rect;

/// Layout fidelity tier for a full-text Riwayah Mushaf.
enum RiwayahLayoutTier {
  /// Verified KFGQPC vector SVG printed pages (604p) + exact `ayahPolygon` hit regions.
  printedSvgExact,

  /// Verified KFGQPC official printed PDF exists (no interactive coordinates), plus Uthmanic text+font.
  officialPdfNoCoords,

  /// Verified KFGQPC Uthmanic text + font only (no official printed page artwork).
  verifiedTextOnly,
}

/// Canonical catalog and data models for standalone full-text Riwayah Mushafs
/// sourced from Quranpedia official dumps (`api.quranpedia.net/dumps/mushafs-*.json.gz`)
/// with their dedicated KFGQPC Uthmanic `.ttf`/`.otf` fonts, verified KFGQPC SVG pages
/// (`cdn.quran.ws/svg/pages/v1.1.1`), and exact Riwayah ayah counts.
class RiwayahMushafMeta {
  final int mushafId;
  final int rawiId;
  final String titleAr;
  final String rawiNameAr;
  final String qariNameAr;
  final String countingSchoolAr;
  final int expectedAyahCount;
  final int totalPages;
  final RiwayahLayoutTier layoutTier;
  final String dumpUrl;
  final String fontUrl;
  final String fontExtension;
  final String audioBaseUrl;
  final String reciterNameAr;
  final int approxPackKb;

  /// `quran-ws/quran-svg` edition slug (e.g. `warsh-kfqc`) when [layoutTier] is [RiwayahLayoutTier.printedSvgExact].
  final String? svgEditionSlug;

  /// Approximate total size in MB when downloading all 604 SVG pages for full offline use.
  final int approxSvgPackMb;

  /// Official KFGQPC printed PDF URL when available without SVG/coordinates (e.g. Sousi).
  final String? printedPdfUrl;

  const RiwayahMushafMeta({
    required this.mushafId,
    required this.rawiId,
    required this.titleAr,
    required this.rawiNameAr,
    required this.qariNameAr,
    required this.countingSchoolAr,
    required this.expectedAyahCount,
    required this.totalPages,
    required this.layoutTier,
    required this.dumpUrl,
    required this.fontUrl,
    required this.fontExtension,
    required this.audioBaseUrl,
    required this.reciterNameAr,
    required this.approxPackKb,
    this.svgEditionSlug,
    this.approxSvgPackMb = 0,
    this.printedPdfUrl,
  });

  static const String svgCdnBase = 'https://cdn.quran.ws/svg/pages/v1.1.1';

  bool get isPrintedPageMatched =>
      layoutTier == RiwayahLayoutTier.printedSvgExact;

  bool get hasSvgPages => svgEditionSlug != null && svgEditionSlug!.isNotEmpty;

  String? svgPageUrl(int pageNumber) {
    final slug = svgEditionSlug;
    if (slug == null || slug.isEmpty) return null;
    final p = pageNumber.clamp(1, totalPages).toString().padLeft(3, '0');
    return '$svgCdnBase/$slug/$p.svg';
  }

  String get fontFamily => 'RiwayahFont_$mushafId';

  String get layoutBadgeAr {
    switch (layoutTier) {
      case RiwayahLayoutTier.printedSvgExact:
        return 'مطابق للمطبوع (SVG • $totalPages ص)';
      case RiwayahLayoutTier.officialPdfNoCoords:
        return 'نص مضبوط لا يطابق أسطر المطبوع (PDF رسمي دون إحداثيات)';
      case RiwayahLayoutTier.verifiedTextOnly:
        return 'تخطيط نصي مضبوط لا يطابق أسطر المطبوع';
    }
  }

  String get layoutNoteAr => '$layoutBadgeAr • عدّ $countingSchoolAr';
}

const List<RiwayahMushafMeta> kSupportedRiwayahMushafs = [
  RiwayahMushafMeta(
    mushafId: 4,
    rawiId: 2,
    titleAr: 'ورش عن نافع',
    rawiNameAr: 'ورش',
    qariNameAr: 'نافع المدني',
    countingSchoolAr: 'المدني الأخير',
    expectedAyahCount: 6214,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.printedSvgExact,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-4.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicWarsh-v-3.0.ttf',
    fontExtension: '.ttf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/261',
    reciterNameAr: 'تلاوة رواية ورش المعتمدة',
    approxPackKb: 660,
    svgEditionSlug: 'warsh-kfqc',
    approxSvgPackMb: 102,
  ),
  RiwayahMushafMeta(
    mushafId: 7,
    rawiId: 1,
    titleAr: 'قالون عن نافع',
    rawiNameAr: 'قالون',
    qariNameAr: 'نافع المدني',
    countingSchoolAr: 'المدني الأخير',
    expectedAyahCount: 6214,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.printedSvgExact,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-7.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicQaloun-v-3.0.ttf',
    fontExtension: '.ttf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/257',
    reciterNameAr: 'تلاوة رواية قالون المعتمدة',
    approxPackKb: 664,
    svgEditionSlug: 'qalon-kfqc',
    approxSvgPackMb: 97,
  ),
  RiwayahMushafMeta(
    mushafId: 9,
    rawiId: 9,
    titleAr: 'شعبة عن عاصم',
    rawiNameAr: 'شعبة',
    qariNameAr: 'عاصم الكوفي',
    countingSchoolAr: 'الكوفي',
    expectedAyahCount: 6236,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.printedSvgExact,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-9.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicShubah-v-3.0.ttf',
    fontExtension: '.ttf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/275',
    reciterNameAr: 'الشيخ عبد الرشيد صوفي (برواية شعبة)',
    approxPackKb: 647,
    svgEditionSlug: 'shubah-kfqc',
    approxSvgPackMb: 91,
  ),
  RiwayahMushafMeta(
    mushafId: 6,
    rawiId: 5,
    titleAr: 'الدوري عن أبي عمرو',
    rawiNameAr: 'الدوري عن أبي عمرو',
    qariNameAr: 'أبو عمرو البصري',
    countingSchoolAr: 'المدني الأول',
    expectedAyahCount: 6218,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.printedSvgExact,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-6.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicDouri_V20.ttf',
    fontExtension: '.ttf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/270',
    reciterNameAr: 'تلاوة رواية الدوري عن أبي عمرو',
    approxPackKb: 668,
    svgEditionSlug: 'douri-kfqc',
    approxSvgPackMb: 88,
  ),
  RiwayahMushafMeta(
    mushafId: 10,
    rawiId: 6,
    titleAr: 'السوسي عن أبي عمرو',
    rawiNameAr: 'السوسي',
    qariNameAr: 'أبو عمرو البصري',
    countingSchoolAr: 'المدني الأول',
    expectedAyahCount: 6218,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.officialPdfNoCoords,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-10.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicSousi-v-3.0.ttf',
    fontExtension: '.ttf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/272',
    reciterNameAr: 'تلاوة رواية السوسي المعتمدة',
    approxPackKb: 671,
    printedPdfUrl:
        'https://cdn.quran.ws/KFGQPC/resources/quran-qiraat/sousi-1/sousi-1.pdf',
  ),
  RiwayahMushafMeta(
    mushafId: 5,
    rawiId: 3,
    titleAr: 'البزي عن ابن كثير',
    rawiNameAr: 'البزي',
    qariNameAr: 'ابن كثير المكي',
    countingSchoolAr: 'المكي',
    expectedAyahCount: 6220,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.verifiedTextOnly,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-5.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicBazzi-v-3.0.ttf',
    fontExtension: '.ttf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/268',
    reciterNameAr: 'تلاوة رواية البزي المعتمدة',
    approxPackKb: 650,
  ),
  RiwayahMushafMeta(
    mushafId: 8,
    rawiId: 4,
    titleAr: 'قنبل عن ابن كثير',
    rawiNameAr: 'قنبل',
    qariNameAr: 'ابن كثير المكي',
    countingSchoolAr: 'المكي',
    expectedAyahCount: 6221,
    totalPages: 604,
    layoutTier: RiwayahLayoutTier.verifiedTextOnly,
    dumpUrl: 'https://api.quranpedia.net/dumps/mushafs-8.json.gz',
    fontUrl: 'https://quranpedia.net/assets/fonts/arabic/UthmanicQumbul1Ver05.otf',
    fontExtension: '.otf',
    audioBaseUrl: 'https://files.quranpedia.net/recitations/269',
    reciterNameAr: 'الشيخ محمد عبد الحكيم سعيد العبدالله (برواية قنبل)',
    approxPackKb: 608,
  ),
];

RiwayahMushafMeta? riwayahMushafById(int? mushafId) {
  if (mushafId == null) return null;
  for (final m in kSupportedRiwayahMushafs) {
    if (m.mushafId == mushafId) return m;
  }
  return null;
}

RiwayahMushafMeta? riwayahMushafByRawiId(int rawiId) {
  for (final m in kSupportedRiwayahMushafs) {
    if (m.rawiId == rawiId) return m;
  }
  return null;
}

class RiwayahAyah {
  final int surah;
  final int number;
  final int pageNumber;
  final int juz;
  final int hizb;
  final String text;
  final String marker;
  final List<int> hafsAyahNumbers;

  const RiwayahAyah({
    required this.surah,
    required this.number,
    required this.pageNumber,
    required this.juz,
    required this.hizb,
    required this.text,
    required this.marker,
    required this.hafsAyahNumbers,
  });

  int get primaryHafsAyah =>
      hafsAyahNumbers.isNotEmpty ? hafsAyahNumbers.first : number;

  String audioUrl(String baseUrl) {
    final s = surah.toString().padLeft(3, '0');
    final a = number.toString().padLeft(3, '0');
    return '$baseUrl/$s$a.mp3';
  }
}

class RiwayahMushafData {
  final int mushafId;
  final Map<int, List<RiwayahAyah>> byPage;
  final Map<int, List<RiwayahAyah>> bySurah;
  final int totalAyahs;
  final int surahCount;
  final int pageCount;

  const RiwayahMushafData({
    required this.mushafId,
    required this.byPage,
    required this.bySurah,
    required this.totalAyahs,
    required this.surahCount,
    required this.pageCount,
  });
}

/// Interactive polygon hit-region for a single Ayah extracted from a KFGQPC SVG page.
class RiwayahSvgAyahPolygon {
  final int surah;
  final int ayah;
  final Path path;

  const RiwayahSvgAyahPolygon({
    required this.surah,
    required this.ayah,
    required this.path,
  });

  bool containsSvgPoint(Offset svgPoint) => path.contains(svgPoint);
}

/// Parsed SVG page document with exact `viewBox` and Ayah hit/highlight polygons.
class RiwayahSvgPageData {
  final int pageNumber;
  final String svgContent;
  final Rect viewBox;
  final List<RiwayahSvgAyahPolygon> polygons;

  const RiwayahSvgPageData({
    required this.pageNumber,
    required this.svgContent,
    required this.viewBox,
    required this.polygons,
  });

  double get aspectRatio =>
      viewBox.height > 0 ? (viewBox.width / viewBox.height) : (345.0 / 550.0);

  RiwayahSvgAyahPolygon? hitTest(Offset svgPoint) {
    for (final poly in polygons) {
      if (poly.containsSvgPoint(svgPoint)) return poly;
    }
    return null;
  }

  List<RiwayahSvgAyahPolygon> polygonsForAyah(int surah, int ayah) => polygons
      .where((p) => p.surah == surah && p.ayah == ayah)
      .toList(growable: false);
}
