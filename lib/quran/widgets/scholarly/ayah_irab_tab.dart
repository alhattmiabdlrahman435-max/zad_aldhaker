import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_linguistic_models.dart';
import '../../models/quran_syntax_tree_models.dart';
import '../../services/quran_syntax_tree_store.dart';
import 'ayah_syntax_tree_view.dart';
import 'classical_irab_books_section.dart';
import 'unified_word_card_sheet.dart';

/// Full-ayah I'rab & Interactive Syntactic Dependency Tree tab inside
/// `AyahDetailsSheet`, backed offline by [QuranSyntaxTreeStore] (MIT-licensed
/// NoorBayan EQTB) and [QuranLinguisticStore].
class AyahIrabTab extends StatefulWidget {
  final int surah;
  final int ayah;
  final bool isDark;
  final Color primary;
  final VoidCallback onOpenFullAyahSheet;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;

  const AyahIrabTab({
    super.key,
    required this.surah,
    required this.ayah,
    required this.isDark,
    required this.primary,
    required this.onOpenFullAyahSheet,
    this.onJumpToAyah,
  });

  @override
  State<AyahIrabTab> createState() => _AyahIrabTabState();
}

class _AyahIrabTabState extends State<AyahIrabTab> {
  late Future<List<AyahSyntaxTreeNode>> _future;
  int _viewMode = 0; // 0: شجرة الإعراب التفاعلية, 1: إعراب الكلمات التفصيلي

  @override
  void initState() {
    super.initState();
    _future = QuranSyntaxTreeStore.instance.getAyahSyntaxNodes(
      widget.surah,
      widget.ayah,
    );
  }

  @override
  void didUpdateWidget(covariant AyahIrabTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surah != widget.surah || oldWidget.ayah != widget.ayah) {
      _future = QuranSyntaxTreeStore.instance.getAyahSyntaxNodes(
        widget.surah,
        widget.ayah,
      );
    }
  }

  void _openCard(BuildContext ctx, AyahSyntaxTreeNode node) {
    showUnifiedWordCardSheet(
      context: ctx,
      surahNumber: widget.surah,
      ayahNumber: widget.ayah,
      wordIndex: (node.wordPos - 1).clamp(0, 999),
      wordText: node.wordText,
      isTajweed: true,
      onOpenFullAyahSheet: widget.onOpenFullAyahSheet,
      onJumpToAyah: (p, s, a) {
        Navigator.of(ctx).pop();
        widget.onJumpToAyah?.call(p, s, a);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AyahSyntaxTreeNode>>(
      future: _future,
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CupertinoActivityIndicator()),
          );
        }
        final nodes = snap.data ?? const <AyahSyntaxTreeNode>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: const Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('شجرة الإعراب التفاعلية'),
                      ),
                    ),
                    selected: _viewMode == 0,
                    onSelected: (_) => setState(() => _viewMode = 0),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: const Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('إعراب الكلمات التفصيلي'),
                      ),
                    ),
                    selected: _viewMode == 1,
                    onSelected: (_) => setState(() => _viewMode = 1),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: const Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('كتب الإعراب التراثية'),
                      ),
                    ),
                    selected: _viewMode == 2,
                    onSelected: (_) => setState(() => _viewMode = 2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_viewMode == 2)
              ClassicalIrabBooksSection(
                surah: widget.surah,
                ayah: widget.ayah,
                isDark: widget.isDark,
                primary: widget.primary,
              )
            else if (nodes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'لا تتوفر بيانات إعراب وصرف لهذه الآية حالياً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: widget.isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              )
            else if (_viewMode == 0)
              AyahSyntaxTreeView(
                nodes: nodes,
                isDark: widget.isDark,
                primary: widget.primary,
                onOpenWordCard: (n) => _openCard(ctx, n),
              )
            else ...[
              ...nodes.map(
                (w) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openCard(ctx, w),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                w.wordText,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: widget.isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: widget.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    w.grammaticalCaseAr != null
                                        ? '${w.syntacticRoleAr} • ${w.grammaticalCaseAr}'
                                        : w.syntacticRoleAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: widget.primary,
                                    ),
                                  ),
                                ),
                              ),
                              if (w.root != null) ...[
                                const SizedBox(width: 6),
                                Text(
                                  'جذر: ${w.root!.split('').join(' ')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          for (final e in w.edges)
                            Text(
                              '• ${e.explanationAr}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (w.caseSignAr != null)
                            Text(
                              'علامة الإعراب: ${w.caseSignAr}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: widget.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'المصادر: ${QuranSyntaxTreeStore.sourceAttribution} • ${WordLinguisticAnalysis.sourceAttribution}',
                style: TextStyle(fontSize: 10.5, color: Colors.grey),
              ),
            ],
          ],
        );
      },
    );
  }
}
