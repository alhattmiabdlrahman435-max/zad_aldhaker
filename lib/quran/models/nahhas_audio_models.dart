import 'quran_nahhas_page_models.dart';

enum NahhasReciterKind { ayahByAyah, fullSurah }

enum NahhasPlayMode { ayahOnly, currentPage, fullSurah, hifzRange }

/// Exact ayah-numbering scheme used by a reciter's audio files so the
/// highlighted ayah on the Mushaf page matches the spoken words 100%.
enum NahhasAyahNumbering { kufi, madani }

/// HTTP-200 verified reciter metadata strictly for Section 3 (Ali Al-Nahhas).
class NahhasQaloonReciter {
  const NahhasQaloonReciter({
    required this.id,
    required this.nameAr,
    required this.subtitleAr,
    required this.kind,
    required this.baseUrl,
    required this.rawiIndices,
    this.numbering = NahhasAyahNumbering.kufi,
  });

  final String id;
  final String nameAr;
  final String subtitleAr;
  final NahhasReciterKind kind;
  final String baseUrl;
  final List<int> rawiIndices;
  final NahhasAyahNumbering numbering;

  bool get isAyahByAyah => kind == NahhasReciterKind.ayahByAyah;

  /// Maps a page `NahhasAyahObject` to the exact ayah number expected by this
  /// reciter's audio server (prevents off-by-1 highlight mismatch).
  int ayahNumberFor(NahhasAyahObject ayah) =>
      numbering == NahhasAyahNumbering.madani ? ayah.ayahMadani : ayah.ayahKufi;

  String urlForAyah(int surah, int mappedAyah) {
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    final a = mappedAyah.clamp(1, 286).toString().padLeft(3, '0');
    return '$baseUrl/$s$a.mp3';
  }

  String urlForSurah(int surah) {
    final s = surah.clamp(1, 114).toString().padLeft(3, '0');
    return '$baseUrl/$s.mp3';
  }

  // ==================== Qaloon (rawiIndex = 1) ====================
  static const NahhasQaloonReciter hudhaifyQaloonAyah = NahhasQaloonReciter(
    id: 'quranicaudio_hudhaify_qaloon_ayah',
    nameAr: 'علي الحذيفي — قالون (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية وتقليب الصفحات • قالون عن نافع',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://mirrors.quranicaudio.com/everyayah/qaloon_hudhayfi_96kbps',
    rawiIndices: [1],
    numbering: NahhasAyahNumbering.kufi,
  );

  static const NahhasQaloonReciter quranpediaQaloon = NahhasQaloonReciter(
    id: 'quranpedia_257_qaloon',
    nameAr: 'مصحف قالون عن نافع (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية وتقليب الصفحات • Quranpedia',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://files.quranpedia.net/recitations/257',
    rawiIndices: [1],
    numbering: NahhasAyahNumbering.madani,
  );

  static const NahhasQaloonReciter husaryQaloon = NahhasQaloonReciter(
    id: 'mp3quran_husary_qaloon',
    nameAr: 'محمود خليل الحصري (قالون)',
    subtitleAr: 'سورة كاملة برواية قالون عن نافع • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://server13.mp3quran.net/husr/Rewayat-Qalon-A-n-Nafi',
    rawiIndices: [1],
  );

  static const NahhasQaloonReciter hudhaifyQaloon = NahhasQaloonReciter(
    id: 'mp3quran_hudhaify_qaloon',
    nameAr: 'علي الحذيفي (قالون)',
    subtitleAr: 'سورة كاملة برواية قالون عن نافع • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://server9.mp3quran.net/hthfi/Rewayat-Qalon-A-n-Nafi',
    rawiIndices: [1],
  );

  static const NahhasQaloonReciter trabelsiQaloon = NahhasQaloonReciter(
    id: 'mp3quran_trabelsi_qaloon',
    nameAr: 'أحمد خضر الطرابلسي (قالون)',
    subtitleAr: 'سورة كاملة برواية قالون عن نافع • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://server10.mp3quran.net/trabulsi/Rewayat-Qalon-A-n-Nafi',
    rawiIndices: [1],
  );

  static const NahhasQaloonReciter dukaliQaloon = NahhasQaloonReciter(
    id: 'mp3quran_dukali_qaloon',
    nameAr: 'الدوكالي محمد العالم (قالون)',
    subtitleAr: 'سورة كاملة برواية قالون عن نافع • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://server7.mp3quran.net/dokali/Rewayat-Qalon-A-n-Nafi',
    rawiIndices: [1],
  );

  // ==================== Warsh (rawiIndex = 2) ====================
  static const NahhasQaloonReciter abdulBasitWarshAyah = NahhasQaloonReciter(
    id: 'everyayah_abdulbasit_warsh',
    nameAr: 'عبدالباسط عبدالصمد — ورش (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية ورش عن نافع',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://www.everyayah.com/data/warsh/warsh_Abdul_Basit_128kbps',
    rawiIndices: [2],
    numbering: NahhasAyahNumbering.madani,
  );

  static const NahhasQaloonReciter dosaryWarshAyah = NahhasQaloonReciter(
    id: 'everyayah_dosary_warsh',
    nameAr: 'إبراهيم الدوسري — ورش (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية ورش عن نافع',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://www.everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps',
    rawiIndices: [2],
    numbering: NahhasAyahNumbering.madani,
  );

  static const NahhasQaloonReciter yassinWarshAyah = NahhasQaloonReciter(
    id: 'everyayah_yassin_warsh',
    nameAr: 'ياسين الجزائري — ورش (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية ورش عن نافع',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://www.everyayah.com/data/warsh/warsh_yassin_al_jazaery_64kbps',
    rawiIndices: [2],
    numbering: NahhasAyahNumbering.madani,
  );

  static const NahhasQaloonReciter husaryWarsh = NahhasQaloonReciter(
    id: 'mp3quran_husary_warsh',
    nameAr: 'محمود خليل الحصري (ورش)',
    subtitleAr: 'سورة كاملة برواية ورش عن نافع • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r3',
    rawiIndices: [2],
  );

  static const NahhasQaloonReciter abdulkareemAsbahani = NahhasQaloonReciter(
    id: 'mp3quran_abdulkareem_asbahani',
    nameAr: 'محمد عبدالكريم (الأصبهاني عن ورش)',
    subtitleAr: 'سورة كاملة بطريق الأصبهاني عن ورش • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-abdulkareem/r2',
    rawiIndices: [2],
  );

  // ==================== Hafs (rawiIndex = 0) ====================
  static const NahhasQaloonReciter husaryHafsAyah = NahhasQaloonReciter(
    id: 'everyayah_husary_hafs',
    nameAr: 'محمود خليل الحصري — حفص (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية حفص عن عاصم',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://www.everyayah.com/data/Husary_128kbps',
    rawiIndices: [0],
    numbering: NahhasAyahNumbering.kufi,
  );

  static const NahhasQaloonReciter minshawiHafsAyah = NahhasQaloonReciter(
    id: 'everyayah_minshawi_hafs',
    nameAr: 'محمد صديق المنشاوي — حفص (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية حفص عن عاصم',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://www.everyayah.com/data/Minshawy_Murattal_128kbps',
    rawiIndices: [0],
    numbering: NahhasAyahNumbering.kufi,
  );

  static const NahhasQaloonReciter afasyHafsAyah = NahhasQaloonReciter(
    id: 'everyayah_afasy_hafs',
    nameAr: 'مشاري العفاسي — حفص (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية حفص عن عاصم',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://www.everyayah.com/data/Alafasy_128kbps',
    rawiIndices: [0],
    numbering: NahhasAyahNumbering.kufi,
  );

  static const NahhasQaloonReciter kouchiWarsh = NahhasQaloonReciter(
    id: 'mp3quran_kouchi_warsh',
    nameAr: 'العيون الكوشي (ورش)',
    subtitleAr: 'سورة كاملة برواية ورش عن نافع • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/laayoun-kouchi/r1',
    rawiIndices: [2],
  );

  static const NahhasQaloonReciter deebanWarshAzraq = NahhasQaloonReciter(
    id: 'mp3quran_deeban_warsh_azraq',
    nameAr: 'أحمد ديبان (ورش طريق الأزرق)',
    subtitleAr: 'سورة كاملة برواية ورش طريق الأزرق • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r7',
    rawiIndices: [2],
  );

  static const NahhasQaloonReciter okashaBazzi = NahhasQaloonReciter(
    id: 'mp3quran_okasha_bazzi',
    nameAr: 'عكاشة كميني (البزي عن ابن كثير)',
    subtitleAr: 'سورة كاملة برواية البزي عن ابن كثير • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/okasha-kameny/r2',
    rawiIndices: [3],
  );

  static const NahhasQaloonReciter saltaniDouriAbuAmr = NahhasQaloonReciter(
    id: 'mp3quran_saltani_douri_abu_amr',
    nameAr: 'مفتاح السلطني (الدوري عن أبي عمرو)',
    subtitleAr: 'سورة كاملة برواية الدوري عن أبي عمرو • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/muftah-saltani/r1',
    rawiIndices: [5],
  );

  static const NahhasQaloonReciter noreenDouriAbuAmr = NahhasQaloonReciter(
    id: 'mp3quran_noreen_douri_abu_amr',
    nameAr: 'نورين محمد صديق (الدوري عن أبي عمرو)',
    subtitleAr: 'سورة كاملة برواية الدوري عن أبي عمرو • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/noreen-siddiq/r1',
    rawiIndices: [5],
  );

  static const NahhasQaloonReciter deebanShubah = NahhasQaloonReciter(
    id: 'mp3quran_deeban_shubah',
    nameAr: 'أحمد ديبان (شعبة عن عاصم)',
    subtitleAr: 'سورة كاملة برواية شعبة عن عاصم • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r2',
    rawiIndices: [9],
  );

  static const NahhasQaloonReciter saltaniDouriKisai = NahhasQaloonReciter(
    id: 'mp3quran_saltani_douri_kisai',
    nameAr: 'مفتاح السلطني (الدوري عن الكسائي)',
    subtitleAr: 'سورة كاملة برواية الدوري عن الكسائي • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/muftah-saltani/r2',
    rawiIndices: [12, 13],
  );

  static const NahhasQaloonReciter sheimyDouriKisai = NahhasQaloonReciter(
    id: 'mp3quran_sheimy_douri_kisai',
    nameAr: 'محمود الشيمي (الدوري عن الكسائي)',
    subtitleAr: 'سورة كاملة برواية الدوري عن الكسائي • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-sheimy/r1',
    rawiIndices: [12, 13],
  );

  // ==================== Other Qira'at ====================
  static const NahhasQaloonReciter abdullahIbnKathir = NahhasQaloonReciter(
    id: 'mp3quran_abdullah_ibn_kathir',
    nameAr: 'محمد عبدالحكيم سعيد (ابن كثير)',
    subtitleAr: 'سورة كاملة بقراءة ابن كثير (البزي وقنبل) • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-abdullah/r1',
    rawiIndices: [3, 4],
  );

  static const NahhasQaloonReciter doryAyah = NahhasQaloonReciter(
    id: 'contabo_dory_ayah',
    nameAr: 'الدوري عن أبي عمرو (آية بآية)',
    subtitleAr: 'تتبع دقيق لكلمات الآية برواية الدوري عن أبي عمرو',
    kind: NahhasReciterKind.ayahByAyah,
    baseUrl: 'https://vmi655799.contaboserver.net/data/audio/dory',
    rawiIndices: [5],
    numbering: NahhasAyahNumbering.kufi,
  );

  static const NahhasQaloonReciter husaryDouriAbuAmr = NahhasQaloonReciter(
    id: 'mp3quran_husary_douri_abu_amr',
    nameAr: 'محمود خليل الحصري (الدوري عن أبي عمرو)',
    subtitleAr: 'سورة كاملة برواية الدوري عن أبي عمرو • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r4',
    rawiIndices: [5],
  );

  static const NahhasQaloonReciter sufiSousi = NahhasQaloonReciter(
    id: 'mp3quran_sufi_sousi',
    nameAr: 'عبدالرشيد صوفي (السوسي عن أبي عمرو)',
    subtitleAr: 'سورة كاملة برواية السوسي عن أبي عمرو • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r2',
    rawiIndices: [6],
  );

  static const NahhasQaloonReciter saltaniIbnDhakwan = NahhasQaloonReciter(
    id: 'mp3quran_saltani_ibn_dhakwan',
    nameAr: 'مفتاح السلطني (ابن ذكوان عن ابن عامر)',
    subtitleAr: 'سورة كاملة برواية ابن ذكوان عن ابن عامر • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/muftah-saltani/r5',
    rawiIndices: [7, 8],
  );

  static const NahhasQaloonReciter hudhaifiShubah = NahhasQaloonReciter(
    id: 'mp3quran_hudhaifi_shubah',
    nameAr: 'علي الحذيفي (شعبة عن عاصم)',
    subtitleAr: 'سورة كاملة برواية شعبة عن عاصم • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ali-hudhaifi/r3',
    rawiIndices: [9],
  );

  static const NahhasQaloonReciter sufiKhalaf = NahhasQaloonReciter(
    id: 'mp3quran_sufi_khalaf',
    nameAr: 'عبدالرشيد صوفي (خلف عن حمزة)',
    subtitleAr: 'سورة كاملة برواية خلف عن حمزة • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/abdulrasheed-sufi/r1',
    rawiIndices: [10, 11],
  );

  static const NahhasQaloonReciter abdullahDouriKisai = NahhasQaloonReciter(
    id: 'mp3quran_abdullah_douri_kisai',
    nameAr: 'محمد عبدالحكيم سعيد (الدوري عن الكسائي)',
    subtitleAr: 'سورة كاملة برواية الدوري عن الكسائي • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-abdullah/r2',
    rawiIndices: [12, 13],
  );

  static const NahhasQaloonReciter mazroueiYaqub = NahhasQaloonReciter(
    id: 'mp3quran_mazrouei_yaqub',
    nameAr: 'ياسر المزروعي (يعقوب الحضرمي)',
    subtitleAr: 'سورة كاملة بقراءة يعقوب (رويس وروح) • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/yasser-mazrouei/r1',
    rawiIndices: [16, 17],
  );

  static const NahhasQaloonReciter deebanAbuJafar = NahhasQaloonReciter(
    id: 'mp3quran_deeban_abu_jafar',
    nameAr: 'أحمد ديبان (ابن جماز عن أبي جعفر)',
    subtitleAr: 'سورة كاملة بقراءة أبي جعفر المدني • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r13',
    rawiIndices: [14, 15],
  );

  static const NahhasQaloonReciter deebanHisham = NahhasQaloonReciter(
    id: 'mp3quran_deeban_hisham',
    nameAr: 'أحمد ديبان (هشام عن ابن عامر)',
    subtitleAr: 'سورة كاملة برواية هشام عن ابن عامر • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r12',
    rawiIndices: [7],
  );

  static const NahhasQaloonReciter deebanDouriKisai = NahhasQaloonReciter(
    id: 'mp3quran_deeban_douri_kisai',
    nameAr: 'أحمد ديبان (الدوري عن الكسائي)',
    subtitleAr: 'سورة كاملة برواية الدوري عن الكسائي • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r10',
    rawiIndices: [12, 13],
  );

  static const NahhasQaloonReciter deebanBazzi = NahhasQaloonReciter(
    id: 'mp3quran_deeban_bazzi',
    nameAr: 'أحمد ديبان (البزي عن ابن كثير)',
    subtitleAr: 'سورة كاملة برواية البزي عن ابن كثير • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r4',
    rawiIndices: [3],
  );

  static const NahhasQaloonReciter deebanQunbul = NahhasQaloonReciter(
    id: 'mp3quran_deeban_qunbul',
    nameAr: 'أحمد ديبان (قنبل عن ابن كثير)',
    subtitleAr: 'سورة كاملة برواية قنبل عن ابن كثير • mp3quran',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://cdn.mp3quran.net/audio/ahmad-deeban/r3',
    rawiIndices: [4],
  );

  static const NahhasQaloonReciter saltaniIdrisKhalafAshir = NahhasQaloonReciter(
    id: 'archive_saltani_idris_khalaf',
    nameAr: 'مفتاح السلطني (إدريس عن خلف العاشر)',
    subtitleAr: 'مصحف كامل ١١٤ سورة بقراءة خلف العاشر • Archive.org',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://archive.org/download/002_20210423',
    rawiIndices: [18, 19],
  );

  static const NahhasQaloonReciter saltaniIbnJammazAbuJafar = NahhasQaloonReciter(
    id: 'archive_saltani_ibnjammaz_abujafar',
    nameAr: 'مفتاح السلطني (ابن جماز عن أبي جعفر)',
    subtitleAr: 'مصحف كامل ١١٤ سورة بقراءة أبي جعفر المدني • Archive.org',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://archive.org/download/ibngmmazsaltani',
    rawiIndices: [14, 15],
  );

  static const NahhasQaloonReciter saltaniHishamIbnAmir = NahhasQaloonReciter(
    id: 'archive_saltani_hisham_ibnamir',
    nameAr: 'مفتاح السلطني (هشام عن ابن عامر)',
    subtitleAr: 'مصحف كامل ١١٤ سورة برواية هشام عن ابن عامر • Archive.org',
    kind: NahhasReciterKind.fullSurah,
    baseUrl: 'https://archive.org/download/heshamsaltani',
    rawiIndices: [7],
  );

  static const List<NahhasQaloonReciter> all = [
    hudhaifyQaloonAyah,
    quranpediaQaloon,
    husaryQaloon,
    hudhaifyQaloon,
    trabelsiQaloon,
    dukaliQaloon,
    abdulBasitWarshAyah,
    dosaryWarshAyah,
    yassinWarshAyah,
    husaryWarsh,
    kouchiWarsh,
    deebanWarshAzraq,
    abdulkareemAsbahani,
    husaryHafsAyah,
    minshawiHafsAyah,
    afasyHafsAyah,
    abdullahIbnKathir,
    deebanBazzi,
    okashaBazzi,
    deebanQunbul,
    doryAyah,
    husaryDouriAbuAmr,
    saltaniDouriAbuAmr,
    noreenDouriAbuAmr,
    sufiSousi,
    saltaniHishamIbnAmir,
    deebanHisham,
    saltaniIbnDhakwan,
    hudhaifiShubah,
    deebanShubah,
    sufiKhalaf,
    abdullahDouriKisai,
    saltaniDouriKisai,
    sheimyDouriKisai,
    deebanDouriKisai,
    saltaniIbnJammazAbuJafar,
    deebanAbuJafar,
    mazroueiYaqub,
    saltaniIdrisKhalafAshir,
  ];

  static NahhasQaloonReciter byId(String? id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return hudhaifyQaloonAyah;
  }

  /// Returns ONLY verified reciters belonging to the opened Mushaf's `rawiIndices`.
  /// Strictly returns an empty list if no verified recording exists for that
  /// riwayah (never substitutes another riwayah's audio).
  static List<NahhasQaloonReciter> forRawiIndices(
    List<int> targetRawis, {
    String? preferredId,
  }) {
    final targetSet = targetRawis.toSet();
    return <NahhasQaloonReciter>[
      for (final r in all)
        if (r.rawiIndices.any(targetSet.contains)) r,
    ];
  }
}

class NahhasQueuedAyah {
  const NahhasQueuedAyah({
    required this.pageNumber,
    required this.ayah,
  });

  final int pageNumber;
  final NahhasAyahObject ayah;
}
