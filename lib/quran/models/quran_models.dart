import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show MushafEdition;
import 'quran_reciters.dart';

export 'quran_reciters.dart';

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
  warm(
    labelAr: 'ورق دافئ',
    paperColor: Color(0xFFFFF5E1),
    inkColor: Color(0xFF2B1E12),
    accentColor: Color(0xFF174C3C),
    borderColor: Color(0xFFC89B54),
    bannerBgColor: Color(0xFFF7E9CE),
    highlightColor: Color(0xFFC89B54),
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
  final int riwayahId;
  final int surahNumber;
  final int ayahNumber;
  final int pageNumber;
  final String surahNameAr;
  final String excerpt;
  final DateTime createdAt;

  const QuranBookmark({
    this.riwayahId = 0,
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    required this.surahNameAr,
    this.excerpt = '',
    required this.createdAt,
  });

  String get key => riwayahId == 0
      ? '$surahNumber:$ayahNumber'
      : 'r$riwayahId:$surahNumber:$ayahNumber';

  Map<String, dynamic> toJson() => {
        'riwayahId': riwayahId,
        'surahNumber': surahNumber,
        'ayahNumber': ayahNumber,
        'pageNumber': pageNumber,
        'surahNameAr': surahNameAr,
        'excerpt': excerpt,
        'createdAt': createdAt.toIso8601String(),
      };

  factory QuranBookmark.fromJson(Map<String, dynamic> map) {
    return QuranBookmark(
      riwayahId: (map['riwayahId'] as num?)?.toInt() ?? 0,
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
  final int interAyahPauseSeconds;
  final int autoScrollSpeed;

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
    this.interAyahPauseSeconds = 0,
    this.autoScrollSpeed = 2,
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
    int? interAyahPauseSeconds,
    int? autoScrollSpeed,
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
      interAyahPauseSeconds:
          (interAyahPauseSeconds ?? this.interAyahPauseSeconds).clamp(0, 15),
      autoScrollSpeed: (autoScrollSpeed ?? this.autoScrollSpeed).clamp(1, 3),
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
        'interAyahPauseSeconds': interAyahPauseSeconds,
        'autoScrollSpeed': autoScrollSpeed,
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
      interAyahPauseSeconds:
          ((map['interAyahPauseSeconds'] as num?)?.toInt() ?? 0).clamp(0, 15),
      autoScrollSpeed:
          ((map['autoScrollSpeed'] as num?)?.toInt() ?? 2).clamp(1, 3),
    );
  }
}

/// Persisted memorization mastery record for a Mushaf page (`1..604`).
class QuranPageMastery {
  final int pageNumber;
  final int bestAccuracyPct;
  final int lastAccuracyPct;
  final int attemptsCount;
  final int lastMistakesCount;
  final DateTime lastPracticedAt;

  const QuranPageMastery({
    required this.pageNumber,
    required this.bestAccuracyPct,
    required this.lastAccuracyPct,
    required this.attemptsCount,
    required this.lastMistakesCount,
    required this.lastPracticedAt,
  });

  String get ratingLabelAr {
    if (bestAccuracyPct >= 95) return 'متقن ممتاز';
    if (bestAccuracyPct >= 80) return 'جيد جداً';
    if (bestAccuracyPct >= 60) return 'بحاجة لمراجعة';
    return 'قيد التثبيت';
  }

  Map<String, dynamic> toJson() => {
        'pageNumber': pageNumber,
        'bestAccuracyPct': bestAccuracyPct,
        'lastAccuracyPct': lastAccuracyPct,
        'attemptsCount': attemptsCount,
        'lastMistakesCount': lastMistakesCount,
        'lastPracticedAt': lastPracticedAt.toIso8601String(),
      };

  factory QuranPageMastery.fromJson(Map<String, dynamic> map) {
    return QuranPageMastery(
      pageNumber: ((map['pageNumber'] as num?)?.toInt() ?? 1).clamp(1, 604),
      bestAccuracyPct:
          ((map['bestAccuracyPct'] as num?)?.toInt() ?? 0).clamp(0, 100),
      lastAccuracyPct:
          ((map['lastAccuracyPct'] as num?)?.toInt() ?? 0).clamp(0, 100),
      attemptsCount:
          ((map['attemptsCount'] as num?)?.toInt() ?? 1).clamp(1, 9999),
      lastMistakesCount:
          ((map['lastMistakesCount'] as num?)?.toInt() ?? 0).clamp(0, 999),
      lastPracticedAt:
          DateTime.tryParse(map['lastPracticedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
