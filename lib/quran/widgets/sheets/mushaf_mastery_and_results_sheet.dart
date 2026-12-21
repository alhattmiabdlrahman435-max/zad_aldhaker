import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show totalPagesCount;
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../services/quran_hifz_analytics_store.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_storage_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_mastery_dashboard_body.dart';

/// Post-session accuracy & mastery card (`بطاقة نتيجة المراجعة والإتقان %`)
/// inspired by `gh_alquranalkareem`, showing page accuracy, mistakes count,
/// mastery status, and quick next-page/replay actions.
Future<void> showQuranSessionSummarySheet({
  required BuildContext context,
  required QuranPageMastery mastery,
  required int revealedAyahs,
  required int totalAyahs,
  required VoidCallback onRetryPage,
  required VoidCallback? onNextPageReview,
  required VoidCallback onOpenMasteryLog,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final scoreColor = mastery.lastAccuracyPct >= 85
          ? AppColors.primary
          : (mastery.lastAccuracyPct >= 60
                ? AppColors.accent
                : Colors.redAccent);

      return Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scoreColor.withValues(alpha: 0.14),
                        border: Border.all(color: scoreColor, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${toArabicIndicDigits(mastery.lastAccuracyPct)}%',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: scoreColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'نتيجة مراجعة صفحة ${toArabicIndicDigits(mastery.pageNumber)}',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'التقييم: ${mastery.ratingLabelAr} • أفضل درجة: ${toArabicIndicDigits(mastery.bestAccuracyPct)}%',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: scoreColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _MetricCard(
                        label: 'الآيات المكتملة',
                        value:
                            '${toArabicIndicDigits(revealedAyahs)} / ${toArabicIndicDigits(totalAyahs)}',
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricCard(
                        label: 'الأخطاء المرصودة',
                        value: toArabicIndicDigits(mastery.lastMistakesCount),
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricCard(
                        label: 'عدد المحاولات',
                        value: toArabicIndicDigits(mastery.attemptsCount),
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (onNextPageReview != null) ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onNextPageReview();
                    },
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(
                      'متابعة إلى صفحة ${toArabicIndicDigits((mastery.pageNumber + 1).clamp(1, totalPagesCount))}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onRetryPage();
                        },
                        icon: const Icon(CupertinoIcons.refresh, size: 16),
                        label: const Text('إعادة الصفحة'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onOpenMasteryLog();
                        },
                        icon: const Icon(
                          CupertinoIcons.chart_bar_alt_fill,
                          size: 16,
                        ),
                        label: const Text('سجل الإتقان'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showQuranMasteryLogSheet({
  required BuildContext context,
  required ValueChanged<int> onJumpToPage,
  void Function(int surah, int ayah, int page)? onJumpToLocation,
  int currentPage = 1,
  int? riwayahId,
}) async {
  final activeId =
      riwayahId ?? QuranRiwayahMushafStore.instance.activeMeta?.mushafId ?? 0;
  final map = await QuranStorageService.loadPageMasteryMap(riwayahId: activeId);
  final overview =
      await QuranHifzAnalyticsStore.instance.loadOverview(riwayahId: activeId);
  if (!context.mounted) return;

  final entries = map.values.toList()
    ..sort((a, b) => b.lastPracticedAt.compareTo(a.lastPracticedAt));

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => MushafMasteryDashboardBody(
      hostContext: context,
      entries: entries,
      overview: overview,
      currentPage: currentPage,
      onJumpToPage: onJumpToPage,
      onJumpToLocation:
          onJumpToLocation ?? (_, _, page) => onJumpToPage(page),
    ),
  );
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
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
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
