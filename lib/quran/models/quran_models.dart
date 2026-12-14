import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show MushafEdition;

enum QuranReadingMode {
  mushafPage,
  surahList,
}

/// Interactive memorization & review (تسميع ومراجعة) modes inside the Mushaf.
enum QuranReviewMode {
  off(
    labelAr: 'قراءة عادية',
    shortLabelAr: 'المراجعة',
    descriptionAr: 'عرض كلمات المصحف كاملة بدون إخفاء',
  ),
  revealWithUserVoice(
    labelAr: 'تظهر مع قراءتك (بالمايكروفون)',
    shortLabelAr: 'تسميع بصوتك',
    descriptionAr: 'تُخفى الآيات وتظهر تلقائياً لحظة قراءتك لها بصوتك عبر المايكروفون',
  ),
  revealWithAudio(
    labelAr: 'تظهر مع القارئ (استماع)',
    shortLabelAr: 'مراجعة مع القارئ',
    descriptionAr: 'تُخفى الآيات وتظهر كل آية تلقائياً بالتزامن مع تلاوة القارئ',
  ),
  testBeforeAudio(
    labelAr: 'اختبر ثم اسمع',
    shortLabelAr: 'اختبار الحفظ',
    descriptionAr:
        'تقرأ الآية كاملة بصوتك أولاً ثم يفتح الاستماع لها فقط، ولا ينتقل للتالية حتى تقرأها',
  ),
  tapToReveal(
    labelAr: 'كشف باللمس',
    shortLabelAr: 'مراجعة باللمس',
    descriptionAr: 'مراجعة صامتة: المس أي آية مخفية لإظهارها والتحقق من حفظك',
  ),
  voiceFollowOnly(
    labelAr: 'تتبع القراءة بالصوت (بدون أخطاء)',
    shortLabelAr: 'متابعة بالصوت',
    descriptionAr:
        'يستمع للميكروفون ويعرض الكلمات التي تقرأها مباشرة دون إظهار أي أخطاء أو توقف',
  );

  final String labelAr;
  final String shortLabelAr;
  final String descriptionAr;

  const QuranReviewMode({
    required this.labelAr,
    required this.shortLabelAr,
    required this.descriptionAr,
  });

  bool get isEnabled => this != QuranReviewMode.off;

  bool get usesVoiceMic =>
      this == QuranReviewMode.revealWithUserVoice ||
      this == QuranReviewMode.testBeforeAudio ||
      this == QuranReviewMode.voiceFollowOnly;
}

/// Controls the boundary of continuous or looped audio playback.
enum QuranRepeatScope {
  continuous(labelAr: 'تلاوة متصلة'),
  currentPage(labelAr: 'تكرار الصفحة'),
  currentSurah(labelAr: 'تكرار السورة'),
  singleAyah(labelAr: 'تكرار الآية'),
  customRange(labelAr: 'نطاق حفظ مخصص');

  final String labelAr;

  const QuranRepeatScope({required this.labelAr});
}

/// Curated verse-by-verse Quran reciter definition supporting offline caching
/// and multiple Qira'at / Riwayat.
class QuranReciter {
  final String id;
  final String nameAr;
  final String riwayahAr;
  final String styleAr;
  final String everyAyahFolder;
  final bool isEducational;

  const QuranReciter({
    required this.id,
    required this.nameAr,
    required this.riwayahAr,
    required this.styleAr,
    required this.everyAyahFolder,
    this.isEducational = false,
  });

  /// Direct verse MP3 URL (`SSSAAA.mp3`) on EveryAyah CDN.
  String ayahAudioUrl(int surahNumber, int ayahNumber) {
    final s = surahNumber.clamp(1, 114).toString().padLeft(3, '0');
    final a = ayahNumber.clamp(1, 286).toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$everyAyahFolder/$s$a.mp3';
  }

  /// Word-by-word pronunciation MP3 URL (`SSS_AAA_WWW.mp3`) on QuranCDN.
  static String wordAudioUrl(
    int surahNumber,
    int ayahNumber,
    int wordPosition1Based,
  ) {
    final s = surahNumber.clamp(1, 114).toString().padLeft(3, '0');
    final a = ayahNumber.clamp(1, 286).toString().padLeft(3, '0');
    final w = wordPosition1Based.clamp(1, 200).toString().padLeft(3, '0');
    return 'https://audio.qurancdn.com/wbw/${s}_${a}_$w.mp3';
  }

  static const List<QuranReciter> all = [
    QuranReciter(
      id: 'alafasy',
      nameAr: 'مشاري راشد العفاسي',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل',
      everyAyahFolder: 'Alafasy_128kbps',
    ),
    QuranReciter(
      id: 'husary',
      nameAr: 'محمود خليل الحصري',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل متقن',
      everyAyahFolder: 'Husary_128kbps',
    ),
    QuranReciter(
      id: 'husary_muallim',
      nameAr: 'محمود خليل الحصري (المعلّم)',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'المصحف المعلم للحفظ',
      everyAyahFolder: 'Husary_Muallim_128kbps',
      isEducational: true,
    ),
    QuranReciter(
      id: 'ayman_sowaid',
      nameAr: 'د. أيمن رشدي سويد',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'تلاوة تعليمية مجوّدة',
      everyAyahFolder: 'Ayman_Sowaid_64kbps',
      isEducational: true,
    ),
    QuranReciter(
      id: 'minshawy_murattal',
      nameAr: 'محمد صديق المنشاوي',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل',
      everyAyahFolder: 'Minshawy_Murattal_128kbps',
    ),
    QuranReciter(
      id: 'abdul_basit_murattal',
      nameAr: 'عبد الباسط عبد الصمد',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل',
      everyAyahFolder: 'Abdul_Basit_Murattal_192kbps',
    ),
    QuranReciter(
      id: 'maher_almuaiqly',
      nameAr: 'ماهر المعيقلي',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل',
      everyAyahFolder: 'MaherAlMuaiqly128kbps',
    ),
    QuranReciter(
      id: 'yasser_addussary',
      nameAr: 'ياسر الدوسري',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل',
      everyAyahFolder: 'Yasser_Ad-Dussary_128kbps',
    ),
    QuranReciter(
      id: 'nasser_alqatami',
      nameAr: 'ناصر القطامي',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل',
      everyAyahFolder: 'Nasser_Alqatami_128kbps',
    ),
    QuranReciter(
      id: 'sudais',
      nameAr: 'عبد الرحمن السديس',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل الحرم المكي',
      everyAyahFolder: 'Abdurrahmaan_As-Sudais_192kbps',
    ),
    QuranReciter(
      id: 'shuraym',
      nameAr: 'سعود الشريم',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل الحرم المكي',
      everyAyahFolder: 'Saood_ash-Shuraym_128kbps',
    ),
    QuranReciter(
      id: 'hudhaify',
      nameAr: 'علي بن عبد الرحمن الحذيفي',
      riwayahAr: 'حفص عن عاصم',
      styleAr: 'مرتل الحرم النبوي',
      everyAyahFolder: 'Hudhaify_128kbps',
    ),
    QuranReciter(
      id: 'warsh_ibrahim_aldosary',
      nameAr: 'إبراهيم الدوسري',
      riwayahAr: 'ورش عن نافع',
      styleAr: 'مرتل بالروايات',
      everyAyahFolder: 'warsh/warsh_ibrahim_aldosary_128kbps',
    ),
    QuranReciter(
      id: 'warsh_abdul_basit',
      nameAr: 'عبد الباسط عبد الصمد',
      riwayahAr: 'ورش عن نافع',
      styleAr: 'مرتل بالروايات',
      everyAyahFolder: 'warsh/warsh_Abdul_Basit_128kbps',
    ),
    QuranReciter(
      id: 'warsh_yassin_jazaery',
      nameAr: 'ياسين الجزائري',
      riwayahAr: 'ورش عن نافع',
      styleAr: 'مرتل بالروايات',
      everyAyahFolder: 'warsh/warsh_yassin_al_jazaery_64kbps',
    ),
  ];

  static QuranReciter byId(String? id) {
    if (id == null || id.isEmpty) return all.first;
    return all.firstWhere(
      (r) => r.id == id,
      orElse: () => all.first,
    );
  }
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
  final String reciterId;
  final double playbackSpeed;
  final int ayahRepeatCount;
  final int rangeRepeatCount;
  final QuranRepeatScope repeatScope;
  final QuranReviewMode reviewMode;
  final bool playWordOnTap;
  final bool autoTurnPage;
  final bool useHighAccuracyVoiceModel;
  final bool strictCorrectionHold;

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
    this.reciterId = 'alafasy',
    this.playbackSpeed = 1.0,
    this.ayahRepeatCount = 1,
    this.rangeRepeatCount = 1,
    this.repeatScope = QuranRepeatScope.continuous,
    this.reviewMode = QuranReviewMode.off,
    this.playWordOnTap = true,
    this.autoTurnPage = true,
    this.useHighAccuracyVoiceModel = false,
    this.strictCorrectionHold = false,
  });

  QuranReciter get reciter => QuranReciter.byId(reciterId);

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
    String? reciterId,
    double? playbackSpeed,
    int? ayahRepeatCount,
    int? rangeRepeatCount,
    QuranRepeatScope? repeatScope,
    QuranReviewMode? reviewMode,
    bool? playWordOnTap,
    bool? autoTurnPage,
    bool? useHighAccuracyVoiceModel,
    bool? strictCorrectionHold,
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
      reciterId: reciterId ?? this.reciterId,
      playbackSpeed: (playbackSpeed ?? this.playbackSpeed).clamp(0.5, 1.75),
      ayahRepeatCount: (ayahRepeatCount ?? this.ayahRepeatCount).clamp(1, 20),
      rangeRepeatCount: (rangeRepeatCount ?? this.rangeRepeatCount).clamp(0, 50),
      repeatScope: repeatScope ?? this.repeatScope,
      reviewMode: reviewMode ?? this.reviewMode,
      playWordOnTap: playWordOnTap ?? this.playWordOnTap,
      autoTurnPage: autoTurnPage ?? this.autoTurnPage,
      useHighAccuracyVoiceModel:
          useHighAccuracyVoiceModel ?? this.useHighAccuracyVoiceModel,
      strictCorrectionHold:
          strictCorrectionHold ?? this.strictCorrectionHold,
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
        'reciterId': reciterId,
        'playbackSpeed': playbackSpeed,
        'ayahRepeatCount': ayahRepeatCount,
        'rangeRepeatCount': rangeRepeatCount,
        'repeatScope': repeatScope.name,
        'reviewMode': reviewMode.name,
        'playWordOnTap': playWordOnTap,
        'autoTurnPage': autoTurnPage,
        'useHighAccuracyVoiceModel': useHighAccuracyVoiceModel,
        'strictCorrectionHold': strictCorrectionHold,
      };

  factory QuranReaderSettings.fromJson(Map<String, dynamic> map) {
    final modeStr = map['readingMode'] as String?;
    final themeStr = map['paperTheme'] as String?;
    final editionStr = map['edition'] as String?;
    final scopeStr = map['repeatScope'] as String?;
    final reviewStr = map['reviewMode'] as String?;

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
      reciterId: QuranReciter.byId(map['reciterId'] as String?).id,
      playbackSpeed:
          ((map['playbackSpeed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 1.75),
      ayahRepeatCount:
          ((map['ayahRepeatCount'] as num?)?.toInt() ?? 1).clamp(1, 20),
      rangeRepeatCount:
          ((map['rangeRepeatCount'] as num?)?.toInt() ?? 1).clamp(0, 50),
      repeatScope: QuranRepeatScope.values.firstWhere(
        (s) => s.name == scopeStr,
        orElse: () => QuranRepeatScope.continuous,
      ),
      reviewMode: QuranReviewMode.values.firstWhere(
        (r) => r.name == reviewStr,
        orElse: () => QuranReviewMode.off,
      ),
      playWordOnTap: map['playWordOnTap'] as bool? ?? true,
      autoTurnPage: map['autoTurnPage'] as bool? ?? true,
      useHighAccuracyVoiceModel:
          map['useHighAccuracyVoiceModel'] as bool? ?? false,
      strictCorrectionHold:
          map['strictCorrectionHold'] as bool? ?? false,
    );
  }
}
