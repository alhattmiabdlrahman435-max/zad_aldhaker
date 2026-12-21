class AsmaEvidence {
  final String text;
  final String source;
  const AsmaEvidence({required this.text, required this.source});

  factory AsmaEvidence.fromJson(Map<String, dynamic> j) => AsmaEvidence(
        text: (j['t'] ?? '') as String,
        source: (j['s'] ?? '') as String,
      );
}

/// One of the 99 Names of Allah with meaning, evidence and explanation
/// (source: Saeed Al-Qahtani, «شرح أسماء الله الحسنى في ضوء الكتاب والسنة»).
class AsmaHusnaName {
  final int number;
  final String name; // fully vocalized
  final String plain; // without diacritics (for search)
  final String meaning;
  final String explanation;
  final List<AsmaEvidence> quran;
  final List<AsmaEvidence> hadith;
  final int? bookPage;
  final bool explanationTruncated;

  const AsmaHusnaName({
    required this.number,
    required this.name,
    required this.plain,
    required this.meaning,
    required this.explanation,
    required this.quran,
    required this.hadith,
    this.bookPage,
    this.explanationTruncated = false,
  });

  factory AsmaHusnaName.fromJson(Map<String, dynamic> j) => AsmaHusnaName(
        number: j['i'] as int,
        name: j['n'] as String,
        plain: j['p'] as String,
        meaning: (j['m'] ?? '') as String,
        explanation: (j['e'] ?? '') as String,
        quran: [
          for (final q in (j['q'] as List? ?? const []))
            AsmaEvidence.fromJson(q as Map<String, dynamic>),
        ],
        hadith: [
          for (final h in (j['h'] as List? ?? const []))
            AsmaEvidence.fromJson(h as Map<String, dynamic>),
        ],
        bookPage: j['pg'] as int?,
        explanationTruncated: j['t'] == 1,
      );
}

class AsmaHusnaData {
  final String source;
  final String dataset;
  final List<AsmaHusnaName> names;
  const AsmaHusnaData({
    required this.source,
    required this.dataset,
    required this.names,
  });
}
