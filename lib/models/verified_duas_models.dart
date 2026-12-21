class VerifiedDuaItem {
  final int id;
  final String type; // 'quran' | 'quran-derived' | 'hadith'
  final String text;
  final String source;
  final String grade;
  final String rawi;
  final String mohdith;
  final String book;
  final String number;
  final String takhrij;

  const VerifiedDuaItem({
    required this.id,
    required this.type,
    required this.text,
    required this.source,
    required this.grade,
    this.rawi = '',
    this.mohdith = '',
    this.book = '',
    this.number = '',
    this.takhrij = '',
  });

  bool get isQuran => type == 'quran' || type == 'quran-derived';
  String get favKey => 'd:$id';

  factory VerifiedDuaItem.fromJson(Map<String, dynamic> j) => VerifiedDuaItem(
        id: j['id'] as int,
        type: (j['type'] ?? 'hadith') as String,
        text: (j['t'] ?? '') as String,
        source: (j['src'] ?? '') as String,
        grade: (j['g'] ?? '') as String,
        rawi: (j['rawi'] ?? '') as String,
        mohdith: (j['mohdith'] ?? '') as String,
        book: (j['book'] ?? '') as String,
        number: (j['num'] ?? '') as String,
        takhrij: (j['tk'] ?? '') as String,
      );
}

class VerifiedMorningEveningItem {
  final int id;
  final String text;
  final int count;
  final String countDescription;
  final String fadl;
  final String source;
  final String hadithText;
  final String vocab;
  final int period; // 0=both, 1=morning, 2=evening

  const VerifiedMorningEveningItem({
    required this.id,
    required this.text,
    required this.count,
    required this.countDescription,
    required this.fadl,
    required this.source,
    required this.hadithText,
    required this.vocab,
    required this.period,
  });

  String get periodLabel => switch (period) {
        1 => 'الصباح',
        2 => 'المساء',
        _ => 'الصباح والمساء',
      };

  factory VerifiedMorningEveningItem.fromJson(Map<String, dynamic> j) =>
      VerifiedMorningEveningItem(
        id: j['id'] as int,
        text: (j['t'] ?? '') as String,
        count: (j['c'] as int?) ?? 1,
        countDescription: (j['cd'] ?? '') as String,
        fadl: (j['f'] ?? '') as String,
        source: (j['src'] ?? '') as String,
        hadithText: (j['ht'] ?? '') as String,
        vocab: (j['v'] ?? '') as String,
        period: (j['tp'] as int?) ?? 0,
      );
}

class VerifiedAuditNote {
  final String title;
  final String detail;

  const VerifiedAuditNote({required this.title, required this.detail});

  factory VerifiedAuditNote.fromJson(Map<String, dynamic> j) =>
      VerifiedAuditNote(
        title: (j['title'] ?? '') as String,
        detail: (j['detail'] ?? '') as String,
      );
}

class VerifiedDuasData {
  final String duasSource;
  final String morningEveningSource;
  final List<VerifiedDuaItem> duas;
  final List<VerifiedMorningEveningItem> morningEvening;
  final List<VerifiedAuditNote> auditNotes;

  const VerifiedDuasData({
    required this.duasSource,
    required this.morningEveningSource,
    required this.duas,
    required this.morningEvening,
    required this.auditNotes,
  });
}
