import '../models/quran_linguistic_models.dart';

/// Parses compact QAC / mustafa0x Arabic morphology segment records into
/// structured Arabic Morphology (الصرف) and readable Arabic I'rab (الإعراب).
class QuranLinguisticParser {
  const QuranLinguisticParser._();

  static const Map<String, String> _typesAr = {
    'N': 'اسم',
    'PN': 'اسم علم',
    'PRON': 'ضمير',
    'DEM': 'اسم إشارة',
    'REL': 'اسم موصول',
    'T': 'ظرف زمان',
    'LOC': 'ظرف مكان',
    'V': 'فعل',
    'NV': 'اسم فعل',
    'ADJ': 'صفة / نعت',
    'COND': 'أداة شرط',
    'INTG': 'أداة استفهام',
  };

  static const Map<String, String> _particlesAr = {
    'P': 'حرف جر',
    'DET': 'أل التعريف',
    'EMPH': 'لام التوكيد',
    'IMPV': 'لام الأمر',
    'PRP': 'لام التعليل',
    'CONJ': 'حرف عطف',
    'SUB': 'حرف مصدري',
    'ACC': 'حرف نصب',
    'AMD': 'حرف استدراك',
    'ANS': 'حرف جواب',
    'AVR': 'حرف ردع',
    'CAUS': 'حرف سببية',
    'CERT': 'حرف تحقيق',
    'CIRC': 'حرف حال',
    'COM': 'واو المعية',
    'EQ': 'حرف تسوية',
    'EXH': 'حرف تحضيض',
    'EXL': 'حرف تفصيل',
    'EXP': 'أداة استثناء',
    'FUT': 'حرف استقبال',
    'INC': 'حرف ابتداء',
    'INT': 'حرف تفسير',
    'NEG': 'حرف نفي',
    'PREV': 'حرف كافّ',
    'PRO': 'حرف نهي',
    'REM': 'حرف استئناف',
    'RES': 'أداة حصر',
    'RET': 'حرف إضراب',
    'RSLT': 'فاء الجزاء (جواب الشرط)',
    'SUP': 'حرف زائد',
    'SUR': 'حرف فجاءة',
    'VOC': 'حرف نداء',
    'ATT': 'حرف تنبيه',
    'DIST': 'لام البعد',
    'ADDR': 'حرف خطاب',
    'INL': 'حروف مقطعة',
  };

  static const List<String> _verbFormsTri = [
    'فَعَلَ',
    'فَعَّلَ',
    'فاعَلَ',
    'أَفْعَلَ',
    'تَفَعَّلَ',
    'تَفاعَلَ',
    'انْفَعَلَ',
    'افْتَعَلَ',
    'افْعَلَّ',
    'اسْتَفْعَلَ',
    'افْعالَّ',
  ];

  static const Map<String, String> _tensesAr = {
    'PERF': 'ماضٍ',
    'IMPF': 'مضارع',
    'IMPV': 'أمر',
  };

  static const Map<String, String> _casesAr = {
    'NOM': 'مرفوع',
    'ACC': 'منصوب',
    'GEN': 'مجرور',
    'JUS': 'مجزوم',
    'SUBJ': 'منصوب',
    'MOOD:IND': 'مرفوع',
    'MOOD:SUBJ': 'منصوب',
    'MOOD:JUS': 'مجزوم',
  };

  static const Map<String, String> _familiesAr = {
    'FAM:إِنّ': 'من أخوات إنّ (ناسخ)',
    'FAM:كَان': 'من أخوات كان (فعل ناسخ ناقص)',
    'FAM:كَاد': 'من أخوات كاد (فعل مقاربة/شروع)',
  };

  static const Map<String, String> _nounFormsAr = {
    'ACT_PCPL': 'اسم فاعل',
    'PASS_PCPL': 'اسم مفعول',
    'VN': 'مصدر',
  };

  static WordLinguisticAnalysis parseWord({
    required int surah,
    required int ayah,
    required int wordPos,
    required String rawSegments,
  }) {
    final segRawList = rawSegments.split('\x1e');
    final segments = <WordMorphSegment>[];
    final textBuf = StringBuffer();
    final irabClauses = <String>[];

    String? root;
    String? lemma;
    String? pattern;
    String stemPosAr = 'كلمة';
    String? roleAr;
    String? caseAr;
    String? governorAr;
    final features = <String>[];

    for (final raw in segRawList) {
      final parts = raw.split('\x1f');
      if (parts.length < 3) continue;
      final segText = parts[0];
      final coarsePos = parts[1];
      final tags = parts[2].split('|');
      textBuf.write(segText);

      final isPref = tags.contains('PREF');
      final isSuff = tags.contains('SUFF');
      final segPosAr = _resolveSegPosAr(coarsePos, tags);

      if (isPref) {
        if (tags.contains('P')) {
          governorAr = 'حرف الجر «$segText»';
        } else if (tags.contains('ACC') || tags.contains('PRP')) {
          governorAr = '$segPosAr «$segText»';
        }
        final clause = '«$segText»: $segPosAr مبني لا محل له من الإعراب';
        irabClauses.add(clause);
        segments.add(
          WordMorphSegment(
            text: segText,
            posTag: coarsePos,
            posAr: segPosAr,
            isPrefix: true,
            irabClauseAr: clause,
          ),
        );
        continue;
      }

      if (isSuff) {
        final suffPgn = tags
            .map(_decodePgn)
            .whereType<String>()
            .firstOrNull;
        final suffDesc = suffPgn != null ? ' ($suffPgn)' : '';
        final suffClause = tags.contains('PRON')
            ? '«$segText»: ضمير متصل$suffDesc مبني في محل جر/نصب بحسب السياق'
            : '«$segText»: $segPosAr$suffDesc متصل';
        if (suffPgn != null) {
          features.add('ضمير متصل: $suffPgn');
        }
        irabClauses.add(suffClause);
        segments.add(
          WordMorphSegment(
            text: segText,
            posTag: coarsePos,
            posAr: segPosAr,
            isSuffix: true,
            irabClauseAr: suffClause,
          ),
        );
        continue;
      }

      // Main stem segment
      stemPosAr = segPosAr;
      for (final t in tags) {
        if (t.startsWith('ROOT:')) {
          root = t.substring(5);
        } else if (t.startsWith('LEM:')) {
          lemma = t.substring(4);
        } else if (t.startsWith('VF:')) {
          final vf = int.tryParse(t.substring(3));
          if (vf != null && vf >= 1 && vf <= _verbFormsTri.length) {
            pattern = _verbFormsTri[vf - 1];
          }
        } else if (_nounFormsAr.containsKey(t)) {
          pattern ??= _nounFormsAr[t];
          features.add(_nounFormsAr[t]!);
        } else if (_tensesAr.containsKey(t)) {
          features.add('فعل ${_tensesAr[t]!}');
        } else if (_casesAr.containsKey(t)) {
          caseAr = _casesAr[t];
        } else if (_familiesAr.containsKey(t)) {
          features.add(_familiesAr[t]!);
        } else if (t == 'ADJ') {
          roleAr = 'نعت / صفة';
          features.add('نعت');
        } else if (t == 'PASS') {
          features.add('مبني للمجهول');
        } else if (t == 'INDEF') {
          features.add('نكرة');
        } else {
          final pgn = _decodePgn(t);
          if (pgn != null) features.add(pgn);
        }
      }

      if (roleAr == null) {
        if (governorAr != null && caseAr == 'مجرور') {
          roleAr = 'اسم مجرور';
        } else if (coarsePos == 'V') {
          final tense = tags.firstWhere(
            _tensesAr.containsKey,
            orElse: () => '',
          );
          roleAr = tense.isNotEmpty ? 'فعل ${_tensesAr[tense]!}' : 'فعل';
        } else {
          roleAr = stemPosAr;
        }
      }

      final stemClause = StringBuffer('«$segText»: $roleAr');
      if (caseAr != null) {
        stemClause.write(' $caseAr');
      } else if (coarsePos == 'P' ||
          tags.contains('PRON') ||
          tags.contains('DEM') ||
          tags.contains('REL') ||
          tags.contains('PERF') ||
          tags.contains('IMPV')) {
        caseAr = 'مبني';
        stemClause.write(' مبني');
      }
      if (governorAr != null && caseAr == 'مجرور') {
        stemClause.write(' بـ $governorAr');
      }
      final clauseStr = stemClause.toString();
      irabClauses.add(clauseStr);
      segments.add(
        WordMorphSegment(
          text: segText,
          posTag: coarsePos,
          posAr: stemPosAr,
          irabClauseAr: clauseStr,
        ),
      );
    }

    return WordLinguisticAnalysis(
      surah: surah,
      ayah: ayah,
      wordPos: wordPos,
      wordText: textBuf.toString(),
      root: root,
      lemma: lemma,
      pattern: pattern,
      posAr: stemPosAr,
      segments: segments,
      morphFeaturesAr: features,
      grammaticalRoleAr: roleAr,
      grammaticalCaseAr: caseAr,
      governorAr: governorAr,
      irabSummaryAr: irabClauses.join(' • '),
    );
  }

  static String _resolveSegPosAr(String coarsePos, List<String> tags) {
    if (coarsePos == 'P' || tags.contains('PREF')) {
      for (final t in tags) {
        if (_particlesAr.containsKey(t)) return _particlesAr[t]!;
      }
    }
    for (final t in tags) {
      if (_typesAr.containsKey(t)) return _typesAr[t]!;
    }
    return _typesAr[coarsePos] ?? _particlesAr[coarsePos] ?? 'كلمة';
  }

  static String? _decodePgn(String tag) {
    final m = RegExp(r'^([123])?([MF])?([SDP])?$').firstMatch(tag);
    if (m == null) return null;
    final parts = <String>[];
    if (m.group(1) == '1') parts.add('متكلم');
    if (m.group(1) == '2') parts.add('مخاطب');
    if (m.group(1) == '3') parts.add('غائب');
    if (m.group(2) == 'M') parts.add('مذكر');
    if (m.group(2) == 'F') parts.add('مؤنث');
    if (m.group(3) == 'S') parts.add('مفرد');
    if (m.group(3) == 'D') parts.add('مثنى');
    if (m.group(3) == 'P') parts.add('جمع');
    return parts.isEmpty ? null : parts.join(' ');
  }
}
