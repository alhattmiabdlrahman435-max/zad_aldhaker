import 'package:qcf_quran_lite/qcf_quran_lite.dart';

/// Canonical, scholar-verified metadata for all 114 Surahs of the Holy Quran
/// following the Madinah Mushaf (King Fahd Complex) orthography and classification.
///
/// Overrides third-party package typos (such as `ابراهيم`, `سبأ`/`سبإ`, `الانسان`,
/// `الإنفطار`, `الإنشقاق`, lowercase `makkah` on Surah 72 الجن, and `Manidah` on
/// Surah 59 الحشر).
class QuranSurahMetadata {
  const QuranSurahMetadata._();

  static const Map<int, String> _verifiedArabicNames = {
    1: 'الفاتحة',
    2: 'البقرة',
    3: 'آل عمران',
    4: 'النساء',
    5: 'المائدة',
    6: 'الأنعام',
    7: 'الأعراف',
    8: 'الأنفال',
    9: 'التوبة',
    10: 'يونس',
    11: 'هود',
    12: 'يوسف',
    13: 'الرعد',
    14: 'إبراهيم',
    15: 'الحجر',
    16: 'النحل',
    17: 'الإسراء',
    18: 'الكهف',
    19: 'مريم',
    20: 'طه',
    21: 'الأنبياء',
    22: 'الحج',
    23: 'المؤمنون',
    24: 'النور',
    25: 'الفرقان',
    26: 'الشعراء',
    27: 'النمل',
    28: 'القصص',
    29: 'العنكبوت',
    30: 'الروم',
    31: 'لقمان',
    32: 'السجدة',
    33: 'الأحزاب',
    34: 'سبإ',
    35: 'فاطر',
    36: 'يس',
    37: 'الصافات',
    38: 'ص',
    39: 'الزمر',
    40: 'غافر',
    41: 'فصلت',
    42: 'الشورى',
    43: 'الزخرف',
    44: 'الدخان',
    45: 'الجاثية',
    46: 'الأحقاف',
    47: 'محمد',
    48: 'الفتح',
    49: 'الحجرات',
    50: 'ق',
    51: 'الذاريات',
    52: 'الطور',
    53: 'النجم',
    54: 'القمر',
    55: 'الرحمن',
    56: 'الواقعة',
    57: 'الحديد',
    58: 'المجادلة',
    59: 'الحشر',
    60: 'الممتحنة',
    61: 'الصف',
    62: 'الجمعة',
    63: 'المنافقون',
    64: 'التغابن',
    65: 'الطلاق',
    66: 'التحريم',
    67: 'الملك',
    68: 'القلم',
    69: 'الحاقة',
    70: 'المعارج',
    71: 'نوح',
    72: 'الجن',
    73: 'المزمل',
    74: 'المدثر',
    75: 'القيامة',
    76: 'الإنسان',
    77: 'المرسلات',
    78: 'النبإ',
    79: 'النازعات',
    80: 'عبس',
    81: 'التكوير',
    82: 'الانفطار',
    83: 'المطففين',
    84: 'الانشقاق',
    85: 'البروج',
    86: 'الطارق',
    87: 'الأعلى',
    88: 'الغاشية',
    89: 'الفجر',
    90: 'البلد',
    91: 'الشمس',
    92: 'الليل',
    93: 'الضحى',
    94: 'الشرح',
    95: 'التين',
    96: 'العلق',
    97: 'القدر',
    98: 'البينة',
    99: 'الزلزلة',
    100: 'العاديات',
    101: 'القارعة',
    102: 'التكاثر',
    103: 'العصر',
    104: 'الهمزة',
    105: 'الفيل',
    106: 'قريش',
    107: 'الماعون',
    108: 'الكوثر',
    109: 'الكافرون',
    110: 'النصر',
    111: 'المسد',
    112: 'الإخلاص',
    113: 'الفلق',
    114: 'الناس',
  };

  /// Madinah Surahs according to the Madinah Mushaf classification.
  static const Set<int> _madinahSurahs = {
    2,
    3,
    4,
    5,
    8,
    9,
    13,
    22,
    24,
    33,
    47,
    48,
    49,
    55,
    57,
    58,
    59,
    60,
    61,
    62,
    63,
    64,
    65,
    66,
    76,
    98,
    99,
    110,
  };

  /// Returns the orthographically verified Arabic name of [surahNumber].
  static String nameAr(int surahNumber) =>
      _verifiedArabicNames[surahNumber] ?? getSurahNameArabic(surahNumber);

  /// Returns `true` if [surahNumber] is Makki (`مكية`), `false` if Madani (`مدنية`).
  static bool isMakkah(int surahNumber) {
    if (surahNumber >= 1 && surahNumber <= 114) {
      return !_madinahSurahs.contains(surahNumber);
    }
    return getPlaceOfRevelation(surahNumber).toLowerCase() == 'makkah';
  }

  /// Returns `'مكية'` or `'مدنية'`.
  static String revelationLabel(int surahNumber) =>
      isMakkah(surahNumber) ? 'مكية' : 'مدنية';

  /// Formats an Arabic ayah count unit (`آيات` vs `آية`) according to
  /// classical Arabic grammar (`3..10` and compound `..03..10` take `آيات`).
  static String ayahUnit(int count) {
    final rem = count % 100;
    if (count >= 3 && count <= 10) return 'آيات';
    if (count > 100 && rem >= 3 && rem <= 10) return 'آيات';
    return 'آية';
  }

  /// Normalizes Arabic text for hamzah- and tashkeel-tolerant search.
  static String normalizeArabicForSearch(String input) {
    return input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll(RegExp(r'[أإآٱءؤئ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .trim();
  }
}
