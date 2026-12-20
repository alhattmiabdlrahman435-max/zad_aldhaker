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

