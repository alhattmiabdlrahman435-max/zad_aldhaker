/// Single morphological segment (prefix, stem, or suffix) of a Quranic word.
class WordMorphSegment {
  final String text;
  final String posTag;
  final String posAr;
  final bool isPrefix;
  final bool isSuffix;
  final String? irabClauseAr;

  const WordMorphSegment({
    required this.text,
    required this.posTag,
    required this.posAr,
    this.isPrefix = false,
    this.isSuffix = false,
    this.irabClauseAr,
  });
}

/// Complete offline Morphology (الصرف) & structured Arabic I'rab (الإعراب)
/// for a single Quranic word `(surah, ayah, wordPos)`.
class WordLinguisticAnalysis {
  static const String sourceAttribution =
      'Quranic Arabic Corpus v0.4 (mustafa0x/quran-morphology)';

  final int surah;
  final int ayah;
  final int wordPos; // 1-based canonical Quranic word index
  final String wordText;

  // Morphology (الصرف)
  final String? root;
  final String? lemma;
  final String? pattern;
  final String posAr;
  final List<WordMorphSegment> segments;
  final List<String> morphFeaturesAr;

  // I'rab (الإعراب)
  final String? grammaticalRoleAr;
  final String? grammaticalCaseAr;
  final String? governorAr;
  final String irabSummaryAr;

  const WordLinguisticAnalysis({
    required this.surah,
    required this.ayah,
    required this.wordPos,
    required this.wordText,
    this.root,
    this.lemma,
    this.pattern,
    required this.posAr,
    required this.segments,
    this.morphFeaturesAr = const [],
    this.grammaticalRoleAr,
    this.grammaticalCaseAr,
    this.governorAr,
    required this.irabSummaryAr,
  });

  String get spacedRoot =>
      root == null ? '' : root!.split('').join(' ');
}

/// A single Quranic occurrence sharing a morphological root (الجذر).
class RootOccurrence {
  final int surah;
  final int ayah;
  final int wordPos; // 1-based
  final int pageNumber;
  final String wordText;

  const RootOccurrence({
    required this.surah,
    required this.ayah,
    required this.wordPos,
    required this.pageNumber,
    required this.wordText,
  });
}
