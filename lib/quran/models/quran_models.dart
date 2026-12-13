import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show MushafEdition;

enum QuranReadingMode {
  mushafPage,
  surahList,
}

enum MushafPaperTheme {
  parchment(
    labelAr: 'ورق المصحف',
    paperColor: Color(0xFFFBF6E8),
    inkColor: Color(0xFF1E170F),
    accentColor: Color(0xFF174C3C),
    borderColor: Color(0xFFC6A15B),
    bannerBgColor: Color(0xFFF2E9D2),
    highlightColor: Color(0xFFC6A15B),
    isDark: false,
  ),
  white(
    labelAr: 'أبيض ناصع',
    paperColor: Color(0xFFFFFFFF),
    inkColor: Color(0xFF191E1B),
    accentColor: Color(0xFF174C3C),
    borderColor: Color(0xFFBFA160),
    bannerBgColor: Color(0xFFF4F6F4),
    highlightColor: Color(0xFF286B52),
    isDark: false,
  ),
  sageGreen(
    labelAr: 'أخضر مريح',
    paperColor: Color(0xFFECF3EE),
    inkColor: Color(0xFF12271C),
    accentColor: Color(0xFF174C3C),
    borderColor: Color(0xFF8AA896),
    bannerBgColor: Color(0xFFDFECE3),
    highlightColor: Color(0xFF174C3C),
    isDark: false,
  ),
  night(
    labelAr: 'ليلي',
    paperColor: Color(0xFF111714),
    inkColor: Color(0xFFF0EAE0),
    accentColor: Color(0xFFD4B06A),
    borderColor: Color(0xFF425249),
    bannerBgColor: Color(0xFF1A241F),
    highlightColor: Color(0xFFD4B06A),
    isDark: true,
  );

  final String labelAr;
  final Color paperColor;
  final Color inkColor;
  final Color accentColor;
  final Color borderColor;
  final Color bannerBgColor;
  final Color highlightColor;
  final bool isDark;

  const MushafPaperTheme({
    required this.labelAr,
    required this.paperColor,
    required this.inkColor,
    required this.accentColor,
    required this.borderColor,
    required this.bannerBgColor,
    required this.highlightColor,
    required this.isDark,
  });
}

class QuranBookmark {
  final int surahNumber;
  final int ayahNumber;
  final int pageNumber;
  final String surahNameAr;
  final String excerpt;
  final DateTime createdAt;

  const QuranBookmark({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.surahNameAr,
    this.excerpt = '',
    required this.createdAt,
  });

  String get key => '$surahNumber:$ayahNumber';

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'ayahNumber': ayahNumber,
        'pageNumber': pageNumber,
        'surahNameAr': surahNameAr,
        'excerpt': excerpt,
        'createdAt': createdAt.toIso8601String(),
      };

  factory QuranBookmark.fromJson(Map<String, dynamic> map) {
    return QuranBookmark(
      surahNumber: (map['surahNumber'] as num?)?.toInt() ?? 1,
      ayahNumber: (map['ayahNumber'] as num?)?.toInt() ?? 1,
      pageNumber: (map['pageNumber'] as num?)?.toInt() ?? 1,
      surahNameAr: map['surahNameAr'] as String? ?? 'الفاتحة',
      excerpt: map['excerpt'] as String? ?? '',
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class QuranReaderSettings {
  final int lastPage;
  final int lastSurah;
  final int lastAyah;
  final QuranReadingMode readingMode;
  final MushafPaperTheme paperTheme;
  final bool isTajweed;
  final MushafEdition edition;
  final double listFontSize;
  final bool showTranslationInSheet;

  const QuranReaderSettings({
    this.lastPage = 1,
    this.lastSurah = 1,
    this.lastAyah = 1,
    this.readingMode = QuranReadingMode.mushafPage,
    this.paperTheme = MushafPaperTheme.parchment,
    this.isTajweed = false,
    this.edition = MushafEdition.edition2003,
    this.listFontSize = 25.0,
    this.showTranslationInSheet = false,
  });

  QuranReaderSettings copyWith({
    int? lastPage,
    int? lastSurah,
    int? lastAyah,
    QuranReadingMode? readingMode,
    MushafPaperTheme? paperTheme,
    bool? isTajweed,
    MushafEdition? edition,
    double? listFontSize,
    bool? showTranslationInSheet,
  }) {
    return QuranReaderSettings(
      lastPage: (lastPage ?? this.lastPage).clamp(1, 604),
      lastSurah: (lastSurah ?? this.lastSurah).clamp(1, 114),
      lastAyah: (lastAyah ?? this.lastAyah).clamp(1, 286),
      readingMode: readingMode ?? this.readingMode,
      paperTheme: paperTheme ?? this.paperTheme,
      isTajweed: isTajweed ?? this.isTajweed,
      edition: edition ?? this.edition,
      listFontSize: (listFontSize ?? this.listFontSize).clamp(18.0, 38.0),
      showTranslationInSheet:
          showTranslationInSheet ?? this.showTranslationInSheet,
    );
  }

  Map<String, dynamic> toJson() => {
        'lastPage': lastPage,
        'lastSurah': lastSurah,
        'lastAyah': lastAyah,
        'readingMode': readingMode.name,
        'paperTheme': paperTheme.name,
        'isTajweed': isTajweed,
        'edition': edition.name,
        'listFontSize': listFontSize,
        'showTranslationInSheet': showTranslationInSheet,
      };

  factory QuranReaderSettings.fromJson(Map<String, dynamic> map) {
    final modeStr = map['readingMode'] as String?;
    final themeStr = map['paperTheme'] as String?;
    final editionStr = map['edition'] as String?;

    return QuranReaderSettings(
      lastPage: ((map['lastPage'] as num?)?.toInt() ?? 1).clamp(1, 604),
      lastSurah: ((map['lastSurah'] as num?)?.toInt() ?? 1).clamp(1, 114),
      lastAyah: ((map['lastAyah'] as num?)?.toInt() ?? 1).clamp(1, 286),
      readingMode: QuranReadingMode.values.firstWhere(
        (m) => m.name == modeStr,
        orElse: () => QuranReadingMode.mushafPage,
      ),
      paperTheme: MushafPaperTheme.values.firstWhere(
        (t) => t.name == themeStr,
        orElse: () => MushafPaperTheme.parchment,
      ),
      isTajweed: map['isTajweed'] as bool? ?? false,
      edition: MushafEdition.values.firstWhere(
        (e) => e.name == editionStr,
        orElse: () => MushafEdition.edition2003,
      ),
      listFontSize:
          ((map['listFontSize'] as num?)?.toDouble() ?? 25.0).clamp(18.0, 38.0),
      showTranslationInSheet: map['showTranslationInSheet'] as bool? ?? false,
    );
  }
}
