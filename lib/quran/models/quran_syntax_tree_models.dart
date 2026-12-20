/// Syntactic dependency edge for a Quranic word segment sourced from the
/// MIT-licensed NoorBayan Extended Quranic Treebank (EQTB).
class WordSyntaxEdge {
  /// `'S'` = stem, `'P'` = prefix, `'U'` = suffix.
  final String segmentType;
  final String segmentText;

  /// Canonical Arabic syntactic role/relation (e.g. `مضاف إليه`, `صفة`, `فاعل`).
  final String relationAr;

  /// Arabic relational phrasing from `RelLabels.csv` (e.g. `صفة ل`, `مجرور ب`).
  final String relationPhraseAr;

  /// 1-based word position of the governing/head word in the same ayah,
  /// or `0` if the head is elided `(*)` or in a preceding ayah.
  final int headWordPos;

  /// Uthmani text of the governing/head word (or `(*)` if elided).
  final String headText;

  /// Arabic part-of-speech of the governing/head word.
  final String headPosAr;

  const WordSyntaxEdge({
    required this.segmentType,
    required this.segmentText,
    required this.relationAr,
    required this.relationPhraseAr,
    required this.headWordPos,
    required this.headText,
    required this.headPosAr,
  });

  bool get isRoot => relationAr == 'root';
  bool get isElidedHead => headText == '(*)';

  String get displayRelationAr => isRoot ? 'رأس الجملة' : relationAr;

  String get displayHeadAr {
    if (isRoot) return 'أصل التركيب في الجملة';
    if (isElidedHead) {
      return headPosAr.isNotEmpty
          ? 'محذوف مقدّر ($headPosAr)'
          : 'محذوف مقدّر';
    }
    if (headText.isEmpty) return '';
    return headPosAr.isNotEmpty ? '«$headText» ($headPosAr)' : '«$headText»';
  }

  /// Clear, natural Arabic syntactic explanation built strictly from the
  /// verified source relation and head word (never fabricated).
  String get explanationAr {
    if (isRoot) {
      return '«$segmentText»: رأس الجملة وعمدتها في التركيب النحوي.';
    }
    final head = displayHeadAr;
    if (head.isEmpty) {
      return '«$segmentText»: $relationAr.';
    }
    if (relationAr == 'مجرور') {
      return '«$segmentText»: اسم مجرور بـ $head.';
    }
    if (relationAr == 'متعلق') {
      return '«$segmentText»: متعلق بـ $head.';
    }
    return '«$segmentText»: $relationAr مرتبط بـ $head.';
  }
}

/// Complete word-level node in an ayah's interactive syntactic dependency tree.
class AyahSyntaxTreeNode {
  final int surah;
  final int ayah;
  final int wordPos;
  final String wordText;
  final String posAr;
  final String? root;
  final String? grammaticalCaseAr;
  final String? caseSignAr;
  final String morphSummaryAr;
  final List<WordSyntaxEdge> edges;
  final List<int> dependentWordPositions;

  const AyahSyntaxTreeNode({
    required this.surah,
    required this.ayah,
    required this.wordPos,
    required this.wordText,
    required this.posAr,
    this.root,
    this.grammaticalCaseAr,
    this.caseSignAr,
    required this.morphSummaryAr,
    required this.edges,
    required this.dependentWordPositions,
  });

  WordSyntaxEdge? get primaryEdge => edges.isEmpty ? null : edges.first;

  int get primaryHeadWordPos {
    for (final e in edges) {
      if (e.headWordPos > 0 && e.headWordPos != wordPos) return e.headWordPos;
    }
    return 0;
  }

  String get syntacticRoleAr =>
      primaryEdge?.displayRelationAr ?? posAr;
}
