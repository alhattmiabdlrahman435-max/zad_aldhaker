import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_qiraat_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../../services/quran_riwayah_audio_service.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_riwayah_svg_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_rawi_partial_review_sheet.dart';

/// Unified Ten Qiraat & Twenty Rawis selector with offline SVG pack management.
Future<void> showMushafRiwayahPickerSheet(
  BuildContext context, {
  VoidCallback? onBeforeActivateNonHafs,
}) async {
  unawaited(QuranRiwayahMushafStore.instance.ensureInitialized());
  unawaited(QuranRiwayahSvgStore.instance.refreshCachedCounts());
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _MushafRiwayahPickerSheetBody(
      onBeforeActivateNonHafs: onBeforeActivateNonHafs,
    ),
  );
}

class _MushafRiwayahPickerSheetBody extends StatefulWidget {
  final VoidCallback? onBeforeActivateNonHafs;
  const _MushafRiwayahPickerSheetBody({this.onBeforeActivateNonHafs});

  @override
  State<_MushafRiwayahPickerSheetBody> createState() =>
      _MushafRiwayahPickerSheetBodyState();
}

class _MushafRiwayahPickerSheetBodyState
    extends State<_MushafRiwayahPickerSheetBody> {
  final _store = QuranRiwayahMushafStore.instance;
  final _svgStore = QuranRiwayahSvgStore.instance;
  final Set<int> _failedIds = <int>{};
  bool _showAllTwenty = false;

  Future<void> _handleDownload(int mushafId) async {
    setState(() => _failedIds.remove(mushafId));
    final ok = await _store.downloadAndInstall(mushafId);
    if (!mounted) return;
    if (!ok) setState(() => _failedIds.add(mushafId));
  }

  Future<void> _handleActivate(int? mushafId) async {
    unawaited(QuranRiwayahAudioService.instance.stop());
    if (mushafId != null) widget.onBeforeActivateNonHafs?.call();
    final ok = await _store.activateRiwayah(mushafId);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else if (mushafId != null) {
      setState(() => _failedIds.add(mushafId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1F2B26) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: Listenable.merge([_store, _svgStore]),
        builder: (ctx, _) {
          final activeId = _store.activeMushafId;
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.background,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('القراءات العشر والمصاحف بالروايات',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                              Text('صفحات SVG مطابقة للمطبوع + التلاوة والتسميع والحفظ لكل رواية',
                                  style: TextStyle(fontSize: 11.5)),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(CupertinoIcons.xmark_circle_fill),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      children: [
                        _HafsDefaultCard(
                          isActive: activeId == null,
                          cardBg: cardBg,
                          secondary: secondary,
                          onSelect: activeId == null
                              ? null
                              : () => unawaited(_handleActivate(null)),
                        ),
                        const SizedBox(height: 10),
                        for (final meta in kSupportedRiwayahMushafs) ...[
                          _RiwayahPackCard(
                            meta: meta,
                            isActive: activeId == meta.mushafId,
                            isInstalled: _store.isInstalled(meta.mushafId),
                            progress: _store.downloadProgress(meta.mushafId),
                            svgCachedCount:
                                _svgStore.cachedPageCount(meta.mushafId),
                            svgBatchProgress:
                                _svgStore.batchDownloadProgress(meta.mushafId),
                            failed: _failedIds.contains(meta.mushafId),
                            cardBg: cardBg,
                            secondary: secondary,
                            onDownload: () =>
                                unawaited(_handleDownload(meta.mushafId)),
                            onCancel: () =>
                                _store.cancelDownload(meta.mushafId),
                            onActivate: () =>
                                unawaited(_handleActivate(meta.mushafId)),
                            onDelete: () async {
                              await _svgStore.deleteSvgCache(meta);
                              await _store.deletePack(meta.mushafId);
                            },
                            onDownloadAllSvg: () =>
                                unawaited(_svgStore.downloadAllPages(meta)),
                            onCancelSvg: () =>
                                _svgStore.cancelBatchDownload(meta.mushafId),
                          ),
                          const SizedBox(height: 10),
                        ],
                        _AllTenQiraatSection(
                          expanded: _showAllTwenty,
                          cardBg: cardBg,
                          secondary: secondary,
                          onToggle: () =>
                              setState(() => _showAllTwenty = !_showAllTwenty),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HafsDefaultCard extends StatelessWidget {
  final bool isActive;
  final Color cardBg;
  final Color secondary;
  final VoidCallback? onSelect;
  const _HafsDefaultCard({
    required this.isActive,
    required this.cardBg,
    required this.secondary,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive
              ? AppColors.primary
              : AppColors.accent.withValues(alpha: 0.25),
          width: isActive ? 1.8 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'حفص عن عاصم (المصحف الافتراضي)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                Text(
                  '٦٬٢٣٦ آية • مصحف المدينة ٦٠٤ ص • التسميع والتتبع الصوتي متكاملان',
                  style: TextStyle(fontSize: 11, color: secondary),
                ),
              ],
            ),
          ),
          if (isActive)
            const Chip(label: Text('نشط حالياً', style: TextStyle(fontSize: 11)))
          else
            FilledButton(
              onPressed: onSelect,
              child: const Text('العودة إلى حفص', style: TextStyle(fontSize: 11.5)),
            ),
        ],
      ),
    );
  }
}

class _RiwayahPackCard extends StatelessWidget {
  final RiwayahMushafMeta meta;
  final bool isActive;
  final bool isInstalled;
  final double? progress;
  final int svgCachedCount;
  final double? svgBatchProgress;
  final bool failed;
  final Color cardBg;
  final Color secondary;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onActivate;
  final VoidCallback onDelete;
  final VoidCallback onDownloadAllSvg;
  final VoidCallback onCancelSvg;

  const _RiwayahPackCard({
    required this.meta,
    required this.isActive,
    required this.isInstalled,
    required this.progress,
    required this.svgCachedCount,
    required this.svgBatchProgress,
    required this.failed,
    required this.cardBg,
    required this.secondary,
    required this.onDownload,
    required this.onCancel,
    required this.onActivate,
    required this.onDelete,
    required this.onDownloadAllSvg,
    required this.onCancelSvg,
  });

  @override
  Widget build(BuildContext context) {
    final fullSvgReady = meta.hasSvgPages && svgCachedCount >= meta.totalPages;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive
              ? const Color(0xFF7B2D8E)
              : AppColors.accent.withValues(alpha: 0.22),
          width: isActive ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meta.titleAr,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${toArabicIndicDigits(meta.expectedAyahCount)} آية • ${meta.layoutNoteAr}',
                      style: TextStyle(fontSize: 11, color: secondary),
                    ),
                    if (meta.hasSvgPages)
                      Text(
                        fullSvgReady
                            ? 'SVG محفوظ كاملة دون اتصال (${toArabicIndicDigits(meta.totalPages)} ص)'
                            : 'SVG محفوظ محلياً: ${toArabicIndicDigits(svgCachedCount)}/${toArabicIndicDigits(meta.totalPages)} (~${meta.approxSvgPackMb} MB)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: fullSvgReady ? AppColors.primary : secondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (isInstalled && !isActive)
                IconButton(
                  tooltip: 'حذف الحزمة',
                  onPressed: onDelete,
                  icon: Icon(CupertinoIcons.trash, size: 17, color: secondary),
                ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(value: progress),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: onCancel, child: const Text('إلغاء')),
            ),
          ] else if (svgBatchProgress != null) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(value: svgBatchProgress),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'تنزيل SVG: ${toArabicIndicDigits(svgCachedCount)}/${toArabicIndicDigits(meta.totalPages)}',
                  style: TextStyle(fontSize: 11, color: secondary),
                ),
                TextButton(onPressed: onCancelSvg, child: const Text('إيقاف')),
              ],
            ),
          ] else ...[
            if (failed)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'تعذر التنزيل — تحقق من الاتصال وأعد المحاولة.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6, runSpacing: 6, alignment: WrapAlignment.end,
              children: [
                if (isInstalled && meta.hasSvgPages && !fullSvgReady)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: onDownloadAllSvg,
                    icon: const Icon(CupertinoIcons.arrow_down_doc, size: 14),
                    label: const Text('حفظ الصفحات Offline', style: TextStyle(fontSize: 11)),
                  ),
                if (!isInstalled)
                  FilledButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(CupertinoIcons.cloud_download, size: 15),
                    label: Text('تنزيل (${meta.approxPackKb} KB)', style: const TextStyle(fontSize: 11.5)),
                  )
                else if (isActive)
                  const Chip(label: Text('نشط حالياً', style: TextStyle(fontSize: 11)))
                else
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7B2D8E), foregroundColor: Colors.white,
                    ),
                    onPressed: onActivate,
                    icon: const Icon(CupertinoIcons.book_fill, size: 14),
                    label: const Text('قراءة بهذه الرواية', style: TextStyle(fontSize: 11.5)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AllTenQiraatSection extends StatelessWidget {
  final bool expanded;
  final Color cardBg;
  final Color secondary;
  final VoidCallback onToggle;

  const _AllTenQiraatSection({
    required this.expanded,
    required this.cardBg,
    required this.secondary,
    required this.onToggle,
  });

  String _rawiStatus(int rawiId) {
    if (rawiId == 10) return 'مصحف مطبوع كامل (افتراضي)';
    final m = riwayahMushafByRawiId(rawiId);
    if (m == null) return 'مواضع الخلاف والصوت (بانتظار مصحف كامل موثق)';
    return m.layoutBadgeAr;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'القراء العشرة والرواة العشرون (دليل التغطية الكامل)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
                Icon(
                  expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                  size: 16,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 8),
            for (final q in kTenQaris) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: Text(
                  '${toArabicIndicDigits(q.id)}. ${q.fullNameAr}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
              for (final r in kTwentyRawis.where((x) => x.qariId == q.id))
                Padding(
                  padding: const EdgeInsets.only(right: 10, bottom: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '• ${r.nameAr}: ${_rawiStatus(r.id)}',
                          style: TextStyle(fontSize: 11, color: secondary),
                        ),
                      ),
                      if (r.id != 10 && riwayahMushafByRawiId(r.id) == null)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: const Size(0, 24),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => unawaited(
                            showMushafRawiPartialReviewSheet(context, rawi: r),
                          ),
                          child: const Text(
                            'مراجعة جزئية',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
