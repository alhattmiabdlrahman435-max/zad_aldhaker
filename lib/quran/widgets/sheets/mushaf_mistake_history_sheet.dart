import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_hifz_analytics_store.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Displays persistent Hifz mistake history (`سجل الأخطاء التاريخي`) grouped by
/// repeated `surah:ayah:wordIndex` positions and chronological timeline,
/// allowing direct jump to any mistake position in the Mushaf.
Future<void> showMushafMistakeHistorySheet({
  required BuildContext context,
  required void Function(int surah, int ayah, int page) onJumpToLocation,
  int? riwayahId,
}) async {
  final activeId =
      riwayahId ?? QuranRiwayahMushafStore.instance.activeMeta?.mushafId ?? 0;
  final aggregated = await QuranHifzAnalyticsStore.instance
      .loadAggregatedMistakes(riwayahId: activeId, limit: 80);
  final recent = await QuranHifzAnalyticsStore.instance
      .loadRecentMistakes(riwayahId: activeId, limit: 80);
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MistakeHistoryBody(
      aggregated: aggregated,
      recent: recent,
      onJumpToLocation: onJumpToLocation,
    ),
  );
}

class _MistakeHistoryBody extends StatefulWidget {
  final List<AggregatedMistakeLocation> aggregated;
  final List<QuranMistakeRecord> recent;
  final void Function(int surah, int ayah, int page) onJumpToLocation;

  const _MistakeHistoryBody({
    required this.aggregated,
    required this.recent,
    required this.onJumpToLocation,
  });

  @override
  State<_MistakeHistoryBody> createState() => _MistakeHistoryBodyState();
}

class _MistakeHistoryBodyState extends State<_MistakeHistoryBody> {
  int _tab = 0; // 0: grouped by location, 1: chronological timeline

  String _errorTypeLabel(String type) {
    switch (type) {
      case 'harakat':
        return 'تشكيل';
      case 'madd':
        return 'مد';
      case 'tajweed':
        return 'تجويد';
      case 'ayah_start':
        return 'بداية آية';
      case 'skipped':
        return 'تخطي';
      default:
        return 'كلمة';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.background;
    final cardBg = isDark ? const Color(0xFF212E29) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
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
                    CupertinoIcons.exclamationmark_triangle_fill,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'سجل الأخطاء التاريخي',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${toArabicIndicDigits(widget.recent.length)} خطأ',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    label: Text('المجمّعة حسب الموضع'),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text('السجل الزمني'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: widget.aggregated.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'لا توجد أخطاء مسجلة بعد.\nتُسجَّل الأخطاء تلقائياً أثناء التسميع الصوتي والاختبار الذكي.',
                          textAlign: TextAlign.center,
                          style: TextStyle(height: 1.6),
                        ),
                      ),
                    )
                  : _tab == 0
                      ? _buildGroupedList(cardBg)
                      : _buildTimelineList(cardBg),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupedList(Color cardBg) {
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: widget.aggregated.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final item = widget.aggregated[i];
        return Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.28)),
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
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Colors.redAccent,
                ),
              ),
            ),
            title: Text(
              '«${item.expectedText}» — سورة ${QuranSurahMetadata.nameAr(item.surah)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
            subtitle: Text(
              'آية ${toArabicIndicDigits(item.ayah)} • ص ${toArabicIndicDigits(item.pageNumber)} • ${_errorTypeLabel(item.latestErrorType)}'
              '${item.latestSpokenText.isNotEmpty ? ' • نُطق: ${item.latestSpokenText}' : ''}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
        );
      },
    );
  }

  Widget _buildTimelineList(Color cardBg) {
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: widget.recent.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final r = widget.recent[i];
        final dt = r.timestamp;
        final timeStr =
            '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')} '
            '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        return Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
          ),
          child: ListTile(
            onTap: () {
              Navigator.pop(ctx);
              widget.onJumpToLocation(r.surah, r.ayah, r.pageNumber);
            },
            title: Text(
              '«${r.expectedText}» • ${QuranSurahMetadata.nameAr(r.surah)} (${toArabicIndicDigits(r.ayah)})',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            subtitle: Text(
              '${_errorTypeLabel(r.errorType)} • ص ${toArabicIndicDigits(r.pageNumber)} • $timeStr',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
        );
      },
    );
  }
}
