/// Data models and static catalog strictly for Section 3:
/// «مكتبة الكتب والمتون العلمية» (3 offline classical Mutoon + 17 on-demand PDF books).
library;

enum NahhasBookKind { matn, pdf }

enum NahhasBookCategory { mutoon, usool, qiraat, performance }

extension NahhasBookCategoryLabel on NahhasBookCategory {
  String get arabicLabel => switch (this) {
    NahhasBookCategory.mutoon => 'المتون العلمية',
    NahhasBookCategory.usool => 'كتب الأصول',
    NahhasBookCategory.qiraat => 'شروح وجمع القراءات',
    NahhasBookCategory.performance => 'المنظومات والأداء',
  };
}

class NahhasMatnChapter {
  const NahhasMatnChapter({
    required this.title,
    required this.startVerse,
  });

  final String title;
  final int startVerse;

  factory NahhasMatnChapter.fromJson(Map<String, dynamic> j) =>
      NahhasMatnChapter(
        title: (j['title'] ?? '').toString(),
        startVerse: (j['startVerse'] as num?)?.toInt() ?? 1,
      );
}

class NahhasMatnVerse {
  const NahhasMatnVerse({
    required this.number,
    required this.sadr,
    required this.ajuz,
    required this.chapter,
  });

  final int number;
  final String sadr;
  final String ajuz;
  final String chapter;

  String get fullText => ajuz.isEmpty ? sadr : '$sadr ... $ajuz';

  factory NahhasMatnVerse.fromJson(Map<String, dynamic> j) => NahhasMatnVerse(
    number: (j['n'] as num?)?.toInt() ?? 0,
    sadr: (j['s'] ?? '').toString(),
    ajuz: (j['a'] ?? '').toString(),
    chapter: (j['c'] ?? '').toString(),
  );
}

class NahhasMatnContent {
  const NahhasMatnContent({
    required this.id,
    required this.title,
    required this.author,
    required this.description,
    required this.verseCount,
    required this.chapters,
    required this.verses,
  });

  final String id;
  final String title;
  final String author;
  final String description;
  final int verseCount;
  final List<NahhasMatnChapter> chapters;
  final List<NahhasMatnVerse> verses;

  factory NahhasMatnContent.fromJson(Map<String, dynamic> j) {
    final chRaw = (j['chapters'] as List?) ?? const [];
    final vRaw = (j['verses'] as List?) ?? const [];
    return NahhasMatnContent(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      author: (j['author'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      verseCount: (j['verseCount'] as num?)?.toInt() ?? vRaw.length,
      chapters: chRaw
          .whereType<Map<String, dynamic>>()
          .map(NahhasMatnChapter.fromJson)
          .toList(growable: false),
      verses: vRaw
          .whereType<Map<String, dynamic>>()
          .map(NahhasMatnVerse.fromJson)
          .toList(growable: false),
    );
  }
}

class NahhasBookEntry {
  const NahhasBookEntry({
    required this.id,
    required this.title,
    required this.author,
    required this.description,
    required this.kind,
    required this.category,
    required this.pagesOrVerses,
    this.sizeMb = 0,
    this.remoteUrl = '',
    this.assetFileName = '',
  });

  final String id;
  final String title;
  final String author;
  final String description;
  final NahhasBookKind kind;
  final NahhasBookCategory category;
  final int pagesOrVerses;
  final double sizeMb;
  final String remoteUrl;
  final String assetFileName;

  bool get isOfflineBundled => kind == NahhasBookKind.matn;

  static const String _releaseBase =
      'https://github.com/f2363692-commits/nahhas-moshaf-packs/releases/download/books-v1.0';
  static const String _nahhasAuthor = 'الشيخ علي محمد توفيق النحاس / علي صالح';

  static const List<NahhasBookEntry> catalog = [
    // ── 1) Classical Mutoon (100% Offline, bundled in APK ~127 KB gz) ──
    NahhasBookEntry(
      id: 'shatibiyyah',
      title: 'حرز الأماني ووجه التهاني (متن الشاطبية)',
      author: 'الإمام القاسم بن فيرُّه الشاطبي (ت ٥٩٠ هـ)',
      description:
          'الأصل المعتمد في القراءات السبع، منظومة لامية كاملة في الأصول والفرش مرتّبة بأبوابها.',
      kind: NahhasBookKind.matn,
      category: NahhasBookCategory.mutoon,
      pagesOrVerses: 1173,
    ),
    NahhasBookEntry(
      id: 'durrah',
      title: 'الدرة المضية في القراءات الثلاث المتممة للعشر',
      author: 'الإمام محمد بن محمد ابن الجزري (ت ٨٣٣ هـ)',
      description:
          'المنظومة المتمّمة للشاطبية في قراءات الأئمة الثلاثة: أبي جعفر ويعقوب وخلف العاشر.',
      kind: NahhasBookKind.matn,
      category: NahhasBookCategory.mutoon,
      pagesOrVerses: 241,
    ),
    NahhasBookEntry(
      id: 'tayyibah',
      title: 'متن طيبة النشر في القراءات العشر',
      author: 'الإمام محمد بن محمد ابن الجزري (ت ٨٣٣ هـ)',
      description:
          'الأرجوزة الجامعة لأصول وفرش القراءات العشر الكبرى وطرقها المتواترة كاملةً بأبوابها.',
      kind: NahhasBookKind.matn,
      category: NahhasBookCategory.mutoon,
      pagesOrVerses: 1015,
    ),
    NahhasBookEntry(
      id: 'jazariyyah',
      title: 'المقدمة الجزرية',
      author: 'الإمام محمد بن محمد ابن الجزري (ت ٨٣٣ هـ)',
      description:
          'المنظومة الجامعة في مخارج الحروف وصفاتها وأحكام التجويد والوقف والابتداء والرسم.',
      kind: NahhasBookKind.matn,
      category: NahhasBookCategory.mutoon,
      pagesOrVerses: 109,
    ),
    NahhasBookEntry(
      id: 'tuhfat_al_atfal',
      title: 'تحفة الأطفال والغلمان في تجويد القرآن',
      author: 'الشيخ سليمان بن حسين الجمزوري (ت بعد ١٢٠٨ هـ)',
      description:
          'متن تعليمي ميسّر في أحكام النون الساكنة والتنوين والميم الساكنة والمدود.',
      kind: NahhasBookKind.matn,
      category: NahhasBookCategory.mutoon,
      pagesOrVerses: 61,
    ),

    // ── 2) Performance & Versifications (3 PDFs, on-demand) ──
    NahhasBookEntry(
      id: 'book_01',
      title: 'إتحاف الناس بمنظومات النحاس',
      author: 'الشيخ د. علي بن محمد توفيق النحاس',
      description:
          'مجموع منظومات الشيخ علي النحاس في الأوجه الراجحة والإدغام الصغير وزيادات الطيبة وقصر المنفصل.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.performance,
      pagesOrVerses: 77,
      sizeMb: 4.41,
      assetFileName: 'nahhas_book_01.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_01.pdf',
    ),
    NahhasBookEntry(
      id: 'book_12',
      title: 'المقدم في الأداء',
      author: 'الشيخ د. علي بن محمد توفيق النحاس',
      description:
          'بيان الأوجه المقدمة في الأداء من طريقي الشاطبية والدرة ومواضع التحرير المعتمدة.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.performance,
      pagesOrVerses: 44,
      sizeMb: 1.77,
      assetFileName: 'nahhas_book_12.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_12.pdf',
    ),
    NahhasBookEntry(
      id: 'book_15',
      title: 'جداول تحريرات التحفة السنية',
      author: _nahhasAuthor,
      description:
          'جداول عملية مبوّبة لتحريرات القراءات وتيسير ضبط الأوجه للمقرئين والطلاب.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.performance,
      pagesOrVerses: 77,
      sizeMb: 4.40,
      assetFileName: 'nahhas_book_15.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_15.pdf',
    ),

    // ── 3) Usool Books (6 PDFs, on-demand) ──
    NahhasBookEntry(
      id: 'book_02',
      title: 'أصول الأصحاب من الشاطبية والدرة',
      author: _nahhasAuthor,
      description: 'مختصر أصول حمزة والكسائي وخلف العاشر من طريقي الصغرى.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.usool,
      pagesOrVerses: 23,
      sizeMb: 2.60,
      assetFileName: 'nahhas_book_02.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_02.pdf',
    ),
    NahhasBookEntry(
      id: 'book_03',
      title: 'أصول البصريان من الشاطبية والطيبة',
      author: _nahhasAuthor,
      description: 'أصول أبي عمرو البصري ويعقوب الحضرمي من الصغرى والكبرى.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.usool,
      pagesOrVerses: 24,
      sizeMb: 2.22,
      assetFileName: 'nahhas_book_03.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_03.pdf',
    ),
    NahhasBookEntry(
      id: 'book_04',
      title: 'أصول البصريان من الصغرى',
      author: _nahhasAuthor,
      description: 'تقرير مختصر لأصول البصريين من طريقي الشاطبية والدرة.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.usool,
      pagesOrVerses: 20,
      sizeMb: 1.89,
      assetFileName: 'nahhas_book_04.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_04.pdf',
    ),
    NahhasBookEntry(
      id: 'book_05',
      title: 'أصول الكسائي وخلف العاشر',
      author: _nahhasAuthor,
      description: 'ملخص أصول الإمامين الكسائي وخلف العاشر فيما خالفا فيه حفصاً.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.usool,
      pagesOrVerses: 9,
      sizeMb: 1.62,
      assetFileName: 'nahhas_book_05.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_05.pdf',
    ),
    NahhasBookEntry(
      id: 'book_06',
      title: 'أصول قراءة عاصم وابن عامر',
      author: _nahhasAuthor,
      description: 'ضبط أصول الإمامين عاصم الكوفي وابن عامر الشامي بأسلوب جدولي واضح.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.usool,
      pagesOrVerses: 21,
      sizeMb: 2.33,
      assetFileName: 'nahhas_book_06.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_06.pdf',
    ),
    NahhasBookEntry(
      id: 'book_07',
      title: 'أصول رواية ورش عن نافع',
      author: _nahhasAuthor,
      description: 'أصول رواية ورش فيما خالف فيه حفصاً من طريق الشاطبية.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.usool,
      pagesOrVerses: 6,
      sizeMb: 1.50,
      assetFileName: 'nahhas_book_07.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_07.pdf',
    ),

    // ── 4) Riwayah & Jam3 Books (8 PDFs, on-demand) ──
    NahhasBookEntry(
      id: 'book_08',
      title: 'البدر المنير في قراءة ابن كثير',
      author: _nahhasAuthor,
      description: 'جمع قراءة الإمام ابن كثير المكي من طريقي الشاطبية والطيبة.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 156,
      sizeMb: 4.87,
      assetFileName: 'nahhas_book_08.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_08.pdf',
    ),
    NahhasBookEntry(
      id: 'book_09',
      title: 'الخير الأوفر في قراءة أبي جعفر',
      author: _nahhasAuthor,
      description: 'جمع قراءة الإمام أبي جعفر المدني من طريقي الدرة والطيبة.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 174,
      sizeMb: 5.67,
      assetFileName: 'nahhas_book_09.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_09.pdf',
    ),
    NahhasBookEntry(
      id: 'book_10',
      title: 'الفيض الغامر في قراءتي عاصم وابن عامر',
      author: _nahhasAuthor,
      description: 'جمع قراءتي عاصم وابن عامر من طريق طيبة النشر.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 157,
      sizeMb: 5.29,
      assetFileName: 'nahhas_book_10.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_10.pdf',
    ),
    NahhasBookEntry(
      id: 'book_11',
      title: 'اللؤلؤ المكنون في رواية قالون',
      author: _nahhasAuthor,
      description: 'تفصيل رواية الإمام قالون عن نافع من الشاطبية والطيبة.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 104,
      sizeMb: 3.73,
      assetFileName: 'nahhas_book_11.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_11.pdf',
    ),
    NahhasBookEntry(
      id: 'book_13',
      title: 'المنافع الحاصلة في أصحاب الصلة',
      author: _nahhasAuthor,
      description: 'جمع أصحاب الصلة من طريق طيبة النشر.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 147,
      sizeMb: 5.39,
      assetFileName: 'nahhas_book_13.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_13.pdf',
    ),
    NahhasBookEntry(
      id: 'book_14',
      title: 'الورود الزاهرة بما ورد لأصحاب الصلة',
      author: _nahhasAuthor,
      description: 'مرجع موسّع يجمع خلافات أصحاب الصلة بتفصيل وتحرير.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 400,
      sizeMb: 11.35,
      assetFileName: 'nahhas_book_14.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_14.pdf',
    ),
    NahhasBookEntry(
      id: 'book_16',
      title: 'نور العصر في جمع قراءات طيبة النشر',
      author: _nahhasAuthor,
      description: 'الكتاب الجامع الكبير لتحرير وجمع القراءات العشر الكبرى من الطيبة.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 595,
      sizeMb: 17.74,
      assetFileName: 'nahhas_book_16.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_16.pdf',
    ),
    NahhasBookEntry(
      id: 'book_17',
      title: 'هدي الأحباب في جمع الأصحاب من الطيبة',
      author: _nahhasAuthor,
      description: 'جمع قراءات الأصحاب من طريق طيبة النشر بترتيب ميسّر للقرّاء.',
      kind: NahhasBookKind.pdf,
      category: NahhasBookCategory.qiraat,
      pagesOrVerses: 175,
      sizeMb: 5.79,
      assetFileName: 'nahhas_book_17.pdf',
      remoteUrl: '$_releaseBase/nahhas_book_17.pdf',
    ),
  ];

  static NahhasBookEntry? findById(String id) {
    for (final e in catalog) {
      if (e.id == id) return e;
    }
    return null;
  }
}
