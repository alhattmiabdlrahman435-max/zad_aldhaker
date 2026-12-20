/// Canonical metadata for the Ten Qaris (`القراء العشرة`) and Twenty Rawis
/// (`الرواة العشرون`) aligned with `api.quranpedia.net/dumps/qiraat.json.gz`.
class QiraatQariMeta {
  final int id;
  final String shortNameAr;
  final String fullNameAr;

  const QiraatQariMeta({
    required this.id,
    required this.shortNameAr,
    required this.fullNameAr,
  });
}

class QiraatRawiMeta {
  final int id;
  final String nameAr;
  final String fullNameAr;
  final int qariId;

  const QiraatRawiMeta({
    required this.id,
    required this.nameAr,
    required this.fullNameAr,
    required this.qariId,
  });
}

/// One distinct reading/pronunciation variant with its attributing Rawis and
/// exact per-Rawi audio URLs (preserving traditional Ayah-counting offsets).
class QiraatReadingVariant {
  final String readingText;
  final List<int> rawiIds;
  final Map<int, String> audioUrlsByRawi;

  const QiraatReadingVariant({
    required this.readingText,
    required this.rawiIds,
    this.audioUrlsByRawi = const {},
  });

  bool matchesRawi(int? rawiId) => rawiId == null || rawiIds.contains(rawiId);
}

/// A single word/phrase spot in `(surah, ayah)` where Qiraat diverge.
class QiraatWordSpot {
  final int surah;
  final int ayah;
  final String ayahWord;
  final List<QiraatReadingVariant> variants;

  const QiraatWordSpot({
    required this.surah,
    required this.ayah,
    required this.ayahWord,
    required this.variants,
  });

  QiraatWordSpot? filteredByRawi(int? rawiId) {
    if (rawiId == null) return this;
    final matching =
        variants.where((v) => v.matchesRawi(rawiId)).toList(growable: false);
    if (matching.isEmpty) return null;
    return QiraatWordSpot(
      surah: surah,
      ayah: ayah,
      ayahWord: ayahWord,
      variants: matching,
    );
  }
}

const List<QiraatQariMeta> kTenQaris = [
  QiraatQariMeta(id: 1, shortNameAr: 'نافع', fullNameAr: 'نافع بن عبد الرحمن المدني'),
  QiraatQariMeta(id: 2, shortNameAr: 'ابن كثير', fullNameAr: 'عبد الله بن كثير الداري المكي'),
  QiraatQariMeta(id: 3, shortNameAr: 'أبو عمرو', fullNameAr: 'أبو عمرو بن العلاء البصري'),
  QiraatQariMeta(id: 4, shortNameAr: 'ابن عامر', fullNameAr: 'عبد الله بن عامر اليحصبي الشامي'),
  QiraatQariMeta(id: 5, shortNameAr: 'عاصم', fullNameAr: 'عاصم بن أبي النَّجود الأسدي الكوفي'),
  QiraatQariMeta(id: 6, shortNameAr: 'حمزة', fullNameAr: 'حمزة بن حبيب الزيات الكوفي'),
  QiraatQariMeta(id: 7, shortNameAr: 'الكسائي', fullNameAr: 'أبو الحسن علي بن حمزة الكسائي الكوفي'),
  QiraatQariMeta(id: 8, shortNameAr: 'أبو جعفر', fullNameAr: 'أبو جعفر يزيد بن القعقاع المدني'),
  QiraatQariMeta(id: 9, shortNameAr: 'يعقوب', fullNameAr: 'يعقوب بن إسحاق الحضرمي البصري'),
  QiraatQariMeta(id: 10, shortNameAr: 'خلف', fullNameAr: 'خلف بن هشام البزّار (العاشر)'),
];

const List<QiraatRawiMeta> kTwentyRawis = [
  QiraatRawiMeta(id: 1, nameAr: 'قالون', fullNameAr: 'قالون عيسى بن مينا المدني', qariId: 1),
  QiraatRawiMeta(id: 2, nameAr: 'ورش', fullNameAr: 'ورش عثمان بن سعيد المصري', qariId: 1),
  QiraatRawiMeta(id: 3, nameAr: 'البزي', fullNameAr: 'أحمد بن محمد البزي المكي', qariId: 2),
  QiraatRawiMeta(id: 4, nameAr: 'قنبل', fullNameAr: 'محمد بن عبد الرحمن قنبل المكي', qariId: 2),
  QiraatRawiMeta(id: 5, nameAr: 'الدوري عن أبي عمرو', fullNameAr: 'حفص بن عمر الدوري البصري', qariId: 3),
  QiraatRawiMeta(id: 6, nameAr: 'السوسي', fullNameAr: 'صالح بن زياد السوسي الرقي', qariId: 3),
  QiraatRawiMeta(id: 7, nameAr: 'هشام', fullNameAr: 'هشام بن عمار الدمشقي', qariId: 4),
  QiraatRawiMeta(id: 8, nameAr: 'ابن ذكوان', fullNameAr: 'عبد الله بن أحمد بن ذكوان الدمشقي', qariId: 4),
  QiraatRawiMeta(id: 9, nameAr: 'شعبة', fullNameAr: 'أبو بكر شعبة بن عياش الكوفي', qariId: 5),
  QiraatRawiMeta(id: 10, nameAr: 'حفص', fullNameAr: 'حفص بن سليمان الأسدي الكوفي', qariId: 5),
  QiraatRawiMeta(id: 11, nameAr: 'خلف عن حمزة', fullNameAr: 'خلف بن هشام البزار', qariId: 6),
  QiraatRawiMeta(id: 12, nameAr: 'خلاد', fullNameAr: 'خلاد بن خالد الصيرفي الكوفي', qariId: 6),
  QiraatRawiMeta(id: 13, nameAr: 'أبو الحارث', fullNameAr: 'الليث بن خالد المروزي البغدادي', qariId: 7),
  QiraatRawiMeta(id: 14, nameAr: 'الدوري عن الكسائي', fullNameAr: 'حفص بن عمر الدوري', qariId: 7),
  QiraatRawiMeta(id: 15, nameAr: 'ابن وردان', fullNameAr: 'عيسى بن وردان الحذاء المدني', qariId: 8),
  QiraatRawiMeta(id: 16, nameAr: 'ابن جمّاز', fullNameAr: 'سليمان بن مسلم بن جماز المدني', qariId: 8),
  QiraatRawiMeta(id: 17, nameAr: 'رويس', fullNameAr: 'محمد بن المتوكل اللؤلؤي (رويس)', qariId: 9),
  QiraatRawiMeta(id: 18, nameAr: 'روح', fullNameAr: 'روح بن عبد المؤمن الهذلي البصري', qariId: 9),
  QiraatRawiMeta(id: 19, nameAr: 'إسحاق', fullNameAr: 'إسحاق بن إبراهيم الوراق المروزي', qariId: 10),
  QiraatRawiMeta(id: 20, nameAr: 'إدريس', fullNameAr: 'إدريس بن عبد الكريم الحداد البغدادي', qariId: 10),
];

QiraatQariMeta? qiraatQariById(int id) {
  for (final q in kTenQaris) {
    if (q.id == id) return q;
  }
  return null;
}

QiraatRawiMeta? qiraatRawiById(int id) {
  for (final r in kTwentyRawis) {
    if (r.id == id) return r;
  }
  return null;
}
