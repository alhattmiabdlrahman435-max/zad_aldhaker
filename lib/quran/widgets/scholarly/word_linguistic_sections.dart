import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_linguistic_models.dart';
import '../../models/quran_qiraat_models.dart';
import '../../models/quran_syntax_tree_models.dart';
import '../../services/quran_gharib_store.dart';
import '../../services/quran_linguistic_store.dart';
import '../../services/quran_qiraat_store.dart';
import '../../services/quran_syntax_tree_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import '../sheets/mushaf_qiraat_sheet.dart';
import 'root_occurrences_sheet.dart';

/// Renders the Morphology (الصرف) tab inside `UnifiedWordCardSheet`.
class WordMorphologySection extends StatelessWidget {
  final WordLinguisticAnalysis? analysis;
  final bool isDark;
  final Color primary;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;

  const WordMorphologySection({
    super.key,
    required this.analysis,
    required this.isDark,
    required this.primary,
    this.onJumpToAyah,
  });

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    if (a == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text('لا تتوفر بيانات صرفية لهذه الكلمة حالياً.')),
      );
    }

    final rootCount = a.root != null
        ? QuranLinguisticStore.instance.totalOccurrencesForRoot(a.root!)
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _InfoBadge(label: 'نوع الكلمة', value: a.posAr, primary: primary),
            if (a.root != null)
              _InfoBadge(label: 'الجذر', value: a.spacedRoot, primary: primary),
            if (a.lemma != null)
              _InfoBadge(
                label: 'المدخل المعجمي',
                value: a.lemma!,
                primary: primary,
              ),
            if (a.pattern != null)
              _InfoBadge(
                label: 'الوزن / الصيغة',
                value: a.pattern!,
                primary: primary,
              ),
          ],
        ),
        if (a.segments.length > 1) ...[
          const SizedBox(height: 12),
          Text(
            'التحليل المقطعي:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: a.segments
                .map(
                  (seg) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      '${seg.text} (${seg.posAr})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        if (a.morphFeaturesAr.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'السمات الصرفية:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: a.morphFeaturesAr
                .map(
                  (f) => Chip(
                    label: Text(f, style: const TextStyle(fontSize: 11.5)),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ],
        if (a.root != null && rootCount > 0) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: primary,
              side: BorderSide(color: primary.withValues(alpha: 0.45)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => showRootOccurrencesSheet(
              context: context,
              root: a.root!,
              onJumpToAyah: (p, s, ay) {
                Navigator.of(context).pop();
                onJumpToAyah?.call(p, s, ay);
              },
            ),
            icon: const Icon(CupertinoIcons.search, size: 16),
            label: Text(
              'آيات بنفس الجذر «${a.spacedRoot}» (${toArabicIndicDigits(rootCount)} موضع)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          'المصدر: ${WordLinguisticAnalysis.sourceAttribution}',
          style: const TextStyle(fontSize: 10.5, color: Colors.grey),
        ),
      ],
    );
  }
}

/// Renders the I'rab (الإعراب) tab inside `UnifiedWordCardSheet`.
class WordIrabSection extends StatelessWidget {
  final WordLinguisticAnalysis? analysis;
  final bool isDark;
  final Color primary;

  const WordIrabSection({
    super.key,
    required this.analysis,
    required this.isDark,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    if (a == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text('لا تتوفر بيانات إعرابية لهذه الكلمة حالياً.')),
      );
    }

    return FutureBuilder<List<WordSyntaxEdge>>(
      future: QuranSyntaxTreeStore.instance.getWordEdges(
        a.surah,
        a.ayah,
        a.wordPos,
      ),
      builder: (ctx, edgeSnap) {
        final edges = edgeSnap.data ?? const <WordSyntaxEdge>[];
        final primaryEdge = edges.isNotEmpty ? edges.first : null;
        final roleValue = primaryEdge?.displayRelationAr ?? a.grammaticalRoleAr;
        final governorValue = (primaryEdge != null &&
                !primaryEdge.isRoot &&
                primaryEdge.displayHeadAr.isNotEmpty)
            ? primaryEdge.displayHeadAr
            : a.governorAr;
        final caseSign = QuranSyntaxTreeStore.inferVisibleCaseSignAr(
          a.wordText,
          a.grammaticalCaseAr,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (roleValue != null)
                  _InfoBadge(
                    label: 'الموقع الإعرابي',
                    value: roleValue,
                    primary: primary,
                  ),
                if (a.grammaticalCaseAr != null)
                  _InfoBadge(
                    label: 'الحالة الإعرابية',
                    value: a.grammaticalCaseAr!,
                    primary: primary,
                  ),
                if (caseSign != null)
                  _InfoBadge(
                    label: 'علامة الإعراب',
                    value: caseSign,
                    primary: primary,
                  ),
                if (governorValue != null)
                  _InfoBadge(
                    label: 'العامل / المتعلق به',
                    value: governorValue,
                    primary: primary,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'التحليل الإعرابي والنحوي الموثّق:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final e in edges)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${e.explanationAr}',
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.65,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  Text(
                    a.irabSummaryAr,
                    style: const TextStyle(fontSize: 13.5, height: 1.65),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'المصدر النحوي: ${QuranSyntaxTreeStore.sourceAttribution}',
              style: TextStyle(fontSize: 10.5, color: Colors.grey),
            ),
            const SizedBox(height: 2),
            Text(
              'المصدر الصرفي: ${WordLinguisticAnalysis.sourceAttribution}',
              style: const TextStyle(fontSize: 10.5, color: Colors.grey),
            ),
          ],
        );
      },
    );
  }
}

class _InfoBadge extends StatelessWidget {
  final String label;
  final String value;
  final Color primary;

  const _InfoBadge({
    required this.label,
    required this.value,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: primary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Concise word-level Gharib Al-Quran & Ten Qiraat summary inside Word Card.
class WordGharibAndQiraatSection extends StatelessWidget {
  final int surahNumber;
  final int ayahNumber;
  final String displayWord;
  final bool isDark;
  final Color primary;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;

  const WordGharibAndQiraatSection({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.displayWord,
    required this.isDark,
    required this.primary,
    this.onJumpToAyah,
  });

  @override
  Widget build(BuildContext context) {
    final gharibMatches = QuranGharibStore.instance.isInstalled
        ? QuranGharibStore.instance
            .getWordEntries(surahNumber, ayahNumber, displayWord)
        : const <GharibWordEntry>[];
    final qiraatStore = QuranQiraatStore.instance;
    final qiraatSpots = qiraatStore.isInstalled
        ? qiraatStore.getWordSpots(
            surahNumber,
            ayahNumber,
            displayWord,
            rawiId: qiraatStore.selectedRawiId,
          )
        : const <QiraatWordSpot>[];

    if (gharibMatches.isEmpty && qiraatSpots.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gharibMatches.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'غريب القرآن (معنى الكلمة):',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
          ),
          ...gharibMatches.take(3).map((g) {
            final book = QuranGharibStore.bookMeta(g.bookId);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primary.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    g.meaning,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'المصدر: ${book.nameAr} — ${book.authorAr}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
        if (qiraatSpots.isNotEmpty)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.of(context).pop();
              showMushafQiraatSheet(
                context,
                surahNumber: surahNumber,
                ayahNumber: ayahNumber,
                onJumpToAyah: onJumpToAyah,
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF7B2D8E)
                    .withValues(alpha: isDark ? 0.16 : 0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF7B2D8E).withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'القراءات العشر في هذه الكلمة (اضغط للتفاصيل):',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF7B2D8E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    qiraatSpots.first.variants.first.readingText,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
