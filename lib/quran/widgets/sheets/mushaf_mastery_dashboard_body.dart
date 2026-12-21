import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageData;
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_hifz_analytics_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_mistake_history_sheet.dart';
import 'mushaf_smart_quiz_sheet.dart';

/// Interactive body of `لوحة الإتقان والمراجعة الذكية` showing due SRS reviews,
/// mastery map with performance progression, and top repeated mistakes.
class MushafMasteryDashboardBody extends StatefulWidget {
  final BuildContext? hostContext;
  final List<QuranPageMastery> entries;
  final HifzMasteryOverview overview;
  final int currentPage;
  final ValueChanged<int> onJumpToPage;
  final void Function(int surah, int ayah, int page) onJumpToLocation;

  const MushafMasteryDashboardBody({
    super.key,
    this.hostContext,
    required this.entries,
    required this.overview,
    required this.currentPage,
    required this.onJumpToPage,
    required this.onJumpToLocation,
  });

  @override
  State<MushafMasteryDashboardBody> createState() =>
      _MushafMasteryDashboardBodyState();
}

class _MushafMasteryDashboardBodyState
    extends State<MushafMasteryDashboardBody> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.background;
    final cardBg = isDark ? const Color(0xFF212E29) : Colors.white;
    final totalPages = widget.entries.length;
    final masteredPages =
        widget.entries.where((e) => e.bestAccuracyPct >= 85).length;
    final weakPageNums = widget.entries
        .where((e) => e.lastAccuracyPct < 80)
        .map((e) => e.pageNumber)
        .toSet();
    final extraWeakCards = widget.overview.weakCards
        .where((c) => c.cardType != 'page' || !weakPageNums.contains(c.pageNumber))
        .length;
    final needsReviewCount = weakPageNums.length + extraWeakCards;

    void openOnHost(void Function(BuildContext targetCtx) action) {
      final target = widget.hostContext ?? Navigator.of(context).context;
      Navigator.pop(context);
      if (target.mounted) action(target);
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.chart_bar_alt_fill,
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'لوحة الإتقان والمراجعة الذكية',
                      style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'سجل الأخطاء',
                    icon: const Icon(
                      CupertinoIcons.exclamationmark_triangle,
                      size: 20,
                    ),
                    onPressed: () => openOnHost((c) => showMushafMistakeHistorySheet(
                      context: c,
                      onJumpToLocation: widget.onJumpToLocation,
                    )),
                  ),
                  IconButton(
                    tooltip: 'الاختبار الذكي',
                    icon: const Icon(
                      CupertinoIcons.sparkles,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    onPressed: () => openOnHost((c) => showMushafSmartQuizSheet(
                      context: c,
                      currentPage: widget.currentPage,
                      onJumpToLocation: widget.onJumpToLocation,
                    )),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _DashStatTile(
                      label: 'مستحق اليوم',
                      value: toArabicIndicDigits(widget.overview.dueToday.length),
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _DashStatTile(
                      label: 'صفحات متقنة',
                      value:
                          '${toArabicIndicDigits(masteredPages)}/${toArabicIndicDigits(totalPages)}',
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _DashStatTile(
                      label: 'تحتاج مراجعة',
                      value: toArabicIndicDigits(needsReviewCount),
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _DashStatTile(
                      label: 'أخطاء مرصودة',
                      value: toArabicIndicDigits(
                        widget.overview.totalRecordedMistakes,
                      ),
                      isDark: isDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('المستحق اليوم')),
                  ButtonSegment(value: 1, label: Text('خريطة الإتقان')),
                  ButtonSegment(value: 2, label: Text('الأخطاء')),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _tab == 0
                  ? _buildDueList(cardBg)
                  : (_tab == 1
                      ? _buildMasteryMap(cardBg)
                      : _buildMistakesList(cardBg)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDueList(Color cardBg) {
    final due = widget.overview.dueToday;
    if (due.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'لا توجد مراجعات متأخرة حالياً.\nابدأ جلسة مراجعة أو اختباراً ذكياً لبناء جدول التكرار المتباعد.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.6),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () {
                  final target = widget.hostContext ?? Navigator.of(context).context;
                  Navigator.pop(context);
                  if (target.mounted) {
                    showMushafSmartQuizSheet(
                      context: target,
                      currentPage: widget.currentPage,
                      onJumpToLocation: widget.onJumpToLocation,
                    );
                  }
                },
                icon: const Icon(CupertinoIcons.sparkles, size: 17),
                label: const Text('بدء الاختبار الذكي'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: due.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final c = due[i];
        final isWeak = c.mistakesCount > 0 || c.lapseCount > 0;
        return Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: (isWeak ? Colors.redAccent : AppColors.primary)
                  .withValues(alpha: 0.3),
            ),
          ),
          child: ListTile(
            onTap: () {
              Navigator.pop(ctx);
              if (c.surah > 0 && c.ayah > 0) {
                widget.onJumpToLocation(c.surah, c.ayah, c.pageNumber);
              } else {
                widget.onJumpToPage(c.pageNumber);
              }
            },
            leading: CircleAvatar(
              backgroundColor: (isWeak ? Colors.redAccent : AppColors.primary)
                  .withValues(alpha: 0.14),
              child: Text(
                c.cardType == 'page'
                    ? 'ص${toArabicIndicDigits(c.pageNumber)}'
                    : toArabicIndicDigits(c.ayah),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: isWeak ? Colors.redAccent : AppColors.primary,
                ),
              ),
            ),
            title: Text(
              c.cardType == 'page'
                  ? 'صفحة ${toArabicIndicDigits(c.pageNumber)} • ${QuranSurahMetadata.nameAr(c.surah)}'
                  : 'سورة ${QuranSurahMetadata.nameAr(c.surah)} • آية ${toArabicIndicDigits(c.ayah)}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            subtitle: Text(
              'آخر دقة: ${toArabicIndicDigits(c.lastAccuracyPct)}% • أخطاء: ${toArabicIndicDigits(c.mistakesCount)} • فاصل: ${toArabicIndicDigits(c.intervalDays)} ي',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
        );
      },
    );
  }

  Widget _buildMasteryMap(Color cardBg) {
    if (widget.entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لم تُسجَّل جلسات مراجعة بعد.\nابدأ بمراجعة أي صفحة بالصوت أو الاختبار الذكي.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.6),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: widget.entries.map((m) {
            final c = m.bestAccuracyPct >= 85
                ? AppColors.primary
                : (m.bestAccuracyPct >= 60 ? AppColors.accent : Colors.redAccent);
            return InkWell(
              onTap: () {
                Navigator.pop(context);
                widget.onJumpToPage(m.pageNumber);
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.withValues(alpha: 0.4)),
                ),
                child: Text(
                  'ص ${toArabicIndicDigits(m.pageNumber)} (${toArabicIndicDigits(m.bestAccuracyPct)}%)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: c,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        for (final m in widget.entries) ...[
          _buildMasteryRow(m, cardBg),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildMasteryRow(QuranPageMastery m, Color cardBg) {
    int surahNum = 1;
    try {
      final pData = getPageData(m.pageNumber);
      if (pData.isNotEmpty) surahNum = (pData.first['surah'] as num).toInt();
    } catch (_) {}
    final badgeColor = m.bestAccuracyPct >= 85
        ? AppColors.primary
        : (m.bestAccuracyPct >= 60 ? AppColors.accent : Colors.redAccent);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
      ),
      child: ListTile(
        onTap: () {
          Navigator.pop(context);
          widget.onJumpToPage(m.pageNumber);
        },
        leading: CircleAvatar(
          backgroundColor: badgeColor.withValues(alpha: 0.14),
          child: Text(
            '${toArabicIndicDigits(m.bestAccuracyPct)}%',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: badgeColor,
            ),
          ),
        ),
        title: Text(
          'صفحة ${toArabicIndicDigits(m.pageNumber)} • سورة ${QuranSurahMetadata.nameAr(surahNum)}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        subtitle: Text(
          '${m.ratingLabelAr} • آخر محاولة: ${toArabicIndicDigits(m.lastAccuracyPct)}% • أفضل: ${toArabicIndicDigits(m.bestAccuracyPct)}% • محاولات: ${toArabicIndicDigits(m.attemptsCount)}',
          style: const TextStyle(fontSize: 11.5),
        ),
        trailing: const Icon(Icons.chevron_left_rounded, size: 20),
      ),
    );
  }

  Widget _buildMistakesList(Color cardBg) {
    final mistakes = widget.overview.topMistakes;
    if (mistakes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('لا توجد أخطاء مسجلة حتى الآن.', textAlign: TextAlign.center),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: mistakes.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        if (i == mistakes.length) {
          return OutlinedButton.icon(
            onPressed: () {
              final target = widget.hostContext ?? Navigator.of(ctx).context;
              Navigator.pop(ctx);
              if (target.mounted) {
                showMushafMistakeHistorySheet(
                  context: target,
                  onJumpToLocation: widget.onJumpToLocation,
                );
              }
            },
            icon: const Icon(CupertinoIcons.list_bullet, size: 17),
            label: const Text('عرض سجل الأخطاء التاريخي الكامل'),
          );
        }
        final item = mistakes[i];
        return Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25)),
          ),
          child: ListTile(
            onTap: () {
              Navigator.pop(ctx);
              widget.onJumpToLocation(item.surah, item.ayah, item.pageNumber);
            },
            leading: CircleAvatar(
              backgroundColor: Colors.redAccent.withValues(alpha: 0.14),
              child: Text(
                '×${toArabicIndicDigits(item.repeatCount)}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.redAccent,
                ),
              ),
            ),
            title: Text(
              '«${item.expectedText}» — ${QuranSurahMetadata.nameAr(item.surah)}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            subtitle: Text(
              'آية ${toArabicIndicDigits(item.ayah)} • ص ${toArabicIndicDigits(item.pageNumber)}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
        );
      },
    );
  }
}

class _DashStatTile extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _DashStatTile({
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF212E29) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
