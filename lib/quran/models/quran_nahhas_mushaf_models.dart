import 'package:flutter/material.dart';

import 'nahhas_mushafs_catalog.dart';

enum NahhasMushafCategory { kubra, sughra, jam3 }

/// Verification status taxonomy for Section 3 (Ali Al-Nahhas Mushafs).
/// Strictly separates automated matching from human scholarly approval.
enum NahhasVerificationStatus {
  extracted,
  autoMatched,
  needsReview,
  humanVerified,
  rejected,
  generalNote;

  static NahhasVerificationStatus fromWire(String? raw) {
    switch (raw) {
      case 'AUTO_MATCHED':
        return NahhasVerificationStatus.autoMatched;
      case 'NEEDS_REVIEW':
        return NahhasVerificationStatus.needsReview;
      case 'HUMAN_VERIFIED':
        return NahhasVerificationStatus.humanVerified;
      case 'REJECTED':
        return NahhasVerificationStatus.rejected;
      case 'GENERAL_NOTE':
        return NahhasVerificationStatus.generalNote;
      default:
        return NahhasVerificationStatus.extracted;
    }
  }

  String get labelAr => 'مصحف قالون من الشاطبية والطيبة — الشيخ علي النحاس';
}

/// Catalog metadata for an available Ali Al-Nahhas digital Mushaf.
/// Extensible for future Mushafs without listing unimplemented entries.
class NahhasMushafCatalogEntry {
  const NahhasMushafCatalogEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.author,
    required this.qari,
    required this.rawi,
    required this.tariq,
    required this.ayahNumbering,
    required this.assetPath,
    required this.fontFamily,
    required this.totalSurahs,
    required this.totalAyahs,
    this.illustratedPackUrl = '',
    this.category = NahhasMushafCategory.kubra,
    this.isFullPdfPack = false,
    this.rawiIndices = const [1],
    this.defaultReciterId = 'quranpedia_257_qaloon',
  });

  final String id;
  final String title;
  final String subtitle;
  final String author;
  final String qari;
  final String rawi;
  final List<String> tariq;
  final String ayahNumbering;
  final String assetPath;
  final String fontFamily;
  final int totalSurahs;
  final int totalAyahs;
  final String illustratedPackUrl;
  final NahhasMushafCategory category;
  final bool isFullPdfPack;
  final List<int> rawiIndices;
  final String defaultReciterId;

  static const NahhasMushafCatalogEntry qaloon = NahhasMushafCatalogEntry(
    id: 'qaloon_shatibiyyah_tayyibah_nahhas',
    title: 'مصحف قالون من الشاطبية والطيبة',
    subtitle: 'رواية قالون عن نافع المدني • بالرسم والضبط العثماني وهوامش الخلاف',
    author: 'الشيخ علي بن محمد توفيق النحاس',
    qari: 'نافع المدني',
    rawi: 'قالون عن نافع',
    tariq: ['الشاطبية', 'الطيبة'],
    ayahNumbering: 'العدّ المدني (٦٢١٤ آية)',
    assetPath: 'assets/quran/nahhas_qaloon_shatibiyyah_tayyibah.json.gz',
    fontFamily: 'QaloonNahhas',
    totalSurahs: 114,
    totalAyahs: 6214,
    illustratedPackUrl:
        'https://github.com/f2363692-commits/nahhas-moshaf-packs/releases/download/v1.0/qaloon_pages.zip',
  );

  /// All 33 integrated Sheikh Ali Al-Nahhas Mushafs (12 Kubra + 21 Sughra).
  static List<NahhasMushafCatalogEntry> get availableMushafs =>
      kAllNahhasMushafs;
}

class NahhasMushafAyah {
  const NahhasMushafAyah({
    required this.number,
    required this.text,
  });

  final int number;
  final String text;

  factory NahhasMushafAyah.fromJson(Map<String, dynamic> j) => NahhasMushafAyah(
    number: (j['number'] as num).toInt(),
    text: (j['text'] as String?) ?? '',
  );
}

class NahhasMushafSurah {
  const NahhasMushafSurah({
    required this.number,
    required this.name,
    required this.ayahCount,
    required this.ayahs,
  });

  final int number;
  final String name;
  final int ayahCount;
  final List<NahhasMushafAyah> ayahs;

  factory NahhasMushafSurah.fromJson(Map<String, dynamic> j) {
    final rawAyahs = (j['ayahs'] as List?) ?? const [];
    return NahhasMushafSurah(
      number: (j['number'] as num).toInt(),
      name: (j['name'] as String?) ?? '',
      ayahCount: (j['ayah_count'] as num?)?.toInt() ?? rawAyahs.length,
      ayahs: rawAyahs
          .whereType<Map>()
          .map((e) => NahhasMushafAyah.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false),
    );
  }
}

class NahhasMarginNote {
  const NahhasMarginNote({
    required this.id,
    required this.surah,
    required this.ayah,
    required this.ayahKufiInPdf,
    required this.word,
    required this.wordStart,
    required this.wordEnd,
    required this.noteText,
    required this.tayyibaText,
    required this.prefix,
    required this.noteType,
    required this.tariqSource,
    required this.primaryColorHex,
    required this.colorLabelAr,
    required this.page,
    required this.verificationStatus,
    required this.legacyStatus,
    required this.confidence,
    required this.matchReason,
    required this.possibleDuplicate,
  });

  final String id;
  final int? surah;
  final int? ayah;
  final int? ayahKufiInPdf;
  final String? word;
  final int? wordStart;
  final int? wordEnd;
  final String noteText;
  final String? tayyibaText;
  final String? prefix;
  final String noteType;
  final String tariqSource;
  final String primaryColorHex;
  final String colorLabelAr;
  final int page;
  final NahhasVerificationStatus verificationStatus;
  final String legacyStatus;
  final double confidence;
  final String matchReason;
  final bool possibleDuplicate;

  bool get isExactAutoMatch =>
      verificationStatus == NahhasVerificationStatus.autoMatched &&
      matchReason.startsWith('exact');

  bool get isFuzzyAutoMatch =>
      verificationStatus == NahhasVerificationStatus.autoMatched &&
      !isExactAutoMatch;

  /// All margins originate from Sheikh Ali Al-Nahhas's official Qaloon Mushaf
  /// and are displayed by default without hiding any entry.
  bool get isDefaultDisplayEligible => true;

  String get tariqBadgeAr =>
      (tayyibaText != null && tayyibaText!.isNotEmpty)
          ? 'الشاطبية والطيبة'
          : 'الشاطبية';

  String get detailedStatusLabelAr =>
      'المصدر: مصحف قالون من الشاطبية والطيبة للشيخ علي النحاس';

  Color get semanticColor {
    final clean = primaryColorHex.replaceFirst('#', '');
    final parsed = int.tryParse('FF$clean', radix: 16);
    if (parsed == null || clean.toLowerCase() == '000000') {
      return const Color(0xFF174C3C);
    }
    return Color(parsed);
  }

  factory NahhasMarginNote.fromJson(Map<String, dynamic> j) {
    final wp = j['word_position'] as Map?;
    final sc = j['semantic_color'] as Map?;
    return NahhasMarginNote(
      id: (j['id'] as String?) ?? '',
      surah: (j['surah'] as num?)?.toInt(),
      ayah: (j['ayah'] as num?)?.toInt(),
      ayahKufiInPdf: (j['ayah_kufi_in_pdf'] as num?)?.toInt(),
      word: j['word'] as String?,
      wordStart: (wp?['start_index'] as num?)?.toInt(),
      wordEnd: (wp?['end_index'] as num?)?.toInt(),
      noteText: (j['note_text'] as String?) ?? '',
      tayyibaText: j['tayyiba_text'] as String?,
      prefix: j['prefix'] as String?,
      noteType: (j['note_type'] as String?) ?? 'word_margin',
      tariqSource: (j['tariq_source'] as String?) ?? 'shatibiyya',
      primaryColorHex: (sc?['primary_hex'] as String?) ?? '#000000',
      colorLabelAr: (sc?['label_ar'] as String?) ?? 'نص هامش اعتيادي',
      page: (j['page'] as num?)?.toInt() ?? 1,
      verificationStatus:
          NahhasVerificationStatus.fromWire(j['verification_status'] as String?),
      legacyStatus: (j['legacy_status'] as String?) ?? '',
      confidence: (j['confidence'] as num?)?.toDouble() ?? 0.0,
      matchReason: (j['match_reason'] as String?) ?? '',
      possibleDuplicate: (j['possible_duplicate'] as bool?) ?? false,
    );
  }
}

class NahhasMushafData {
  NahhasMushafData({
    required this.entry,
    required this.surahs,
    required this.notes,
  }) {
    for (final n in notes) {
      if (n.verificationStatus == NahhasVerificationStatus.generalNote ||
          n.ayah == null) {
        if (n.surah != null) {
          _generalBySurah.putIfAbsent(n.surah!, () => []).add(n);
        }
        _allGeneralNotes.add(n);
      } else if (n.surah != null && n.ayah != null) {
        _byAyah.putIfAbsent('${n.surah}:${n.ayah}', () => []).add(n);
        _bySurah.putIfAbsent(n.surah!, () => []).add(n);
      }
    }
  }

  final NahhasMushafCatalogEntry entry;
  final List<NahhasMushafSurah> surahs;
  final List<NahhasMarginNote> notes;

  final Map<String, List<NahhasMarginNote>> _byAyah = {};
  final Map<int, List<NahhasMarginNote>> _bySurah = {};
  final Map<int, List<NahhasMarginNote>> _generalBySurah = {};
  final List<NahhasMarginNote> _allGeneralNotes = [];

  int get totalAyahs => surahs.fold(0, (s, e) => s + e.ayahs.length);
  int get humanVerifiedCount => notes
      .where((n) => n.verificationStatus == NahhasVerificationStatus.humanVerified)
      .length;
  int get exactAutoMatchedCount => notes.where((n) => n.isExactAutoMatch).length;
  int get fuzzyAutoMatchedCount => notes.where((n) => n.isFuzzyAutoMatch).length;
  int get needsReviewCount => notes
      .where((n) => n.verificationStatus == NahhasVerificationStatus.needsReview)
      .length;
  int get generalNotesCount => notes
      .where((n) => n.verificationStatus == NahhasVerificationStatus.generalNote)
      .length;

  NahhasMushafSurah? surahByNumber(int surahNumber) {
    if (surahNumber < 1 || surahNumber > surahs.length) return null;
    final direct = surahs[surahNumber - 1];
    if (direct.number == surahNumber) return direct;
    for (final s in surahs) {
      if (s.number == surahNumber) return s;
    }
    return null;
  }

  List<NahhasMarginNote> notesForAyah(
    int surah,
    int ayah, {
    required bool includeUnreviewed,
  }) {
    final list = _byAyah['$surah:$ayah'] ?? const [];
    if (includeUnreviewed) return list;
    return list.where((n) => n.isDefaultDisplayEligible).toList(growable: false);
  }

  List<NahhasMarginNote> notesForSurah(
    int surah, {
    required bool includeUnreviewed,
  }) {
    final list = _bySurah[surah] ?? const [];
    if (includeUnreviewed) return list;
    return list.where((n) => n.isDefaultDisplayEligible).toList(growable: false);
  }

  List<NahhasMarginNote> generalNotesForSurah(int surah) =>
      _generalBySurah[surah] ?? const [];

  List<NahhasMarginNote> get allGeneralNotes => _allGeneralNotes;
}
