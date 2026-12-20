import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber;
import '../../../theme/app_colors.dart';
import '../../models/quran_qiraat_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_qiraat_audio_service.dart';
import '../../services/quran_qiraat_store.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_tafsir_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_mutashabihat_tab_body.dart' show GharibMutashabihatDownloadBanner;
import 'mushaf_qiraat_compare_view.dart';
import 'mushaf_qiraat_spot_card.dart';
import 'mushaf_riwayah_picker_sheet.dart';

const Color _kQiraatAccent = Color(0xFF7B2D8E);

/// Opens the Interactive Ten Qiraat (`القراءات العشر التفاعلية`) sheet for
/// exploring divergence spots, reading variants, Rawi selection, and audio.
Future<void> showMushafQiraatSheet(
  BuildContext context, {
  required int surahNumber,
  required int ayahNumber,
  int? pageNumber,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
  VoidCallback? onBeforeActivateNonHafs,
}) async {
  unawaited(QuranQiraatStore.instance.ensureLoaded());
  unawaited(QuranRiwayahMushafStore.instance.ensureInitialized());
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafQiraatSheetBody(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      pageNumber: pageNumber ?? getPageNumber(surahNumber, ayahNumber),
      onJumpToAyah: onJumpToAyah,
      onBeforeActivateNonHafs: onBeforeActivateNonHafs,
    ),
  );
}

class _MushafQiraatSheetBody extends StatefulWidget {
  final int surahNumber;
  final int ayahNumber;
  final int pageNumber;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;
  final VoidCallback? onBeforeActivateNonHafs;

  const _MushafQiraatSheetBody({
    required this.surahNumber,
    required this.ayahNumber,
    required this.pageNumber,
    this.onJumpToAyah,
    this.onBeforeActivateNonHafs,
  });

  @override
  State<_MushafQiraatSheetBody> createState() => _MushafQiraatSheetBodyState();
}

class _MushafQiraatSheetBodyState extends State<_MushafQiraatSheetBody> {
  final _store = QuranQiraatStore.instance;
  final _audio = QuranQiraatAudioService.instance;
  bool _downloadFailed = false;
  bool _showPageSpots = false;
  bool _compareMode = false;
  int? _selectedQariId;
  int _compareRawiA = 10; // حفص
  int _compareRawiB = 1; // قالون

  @override
  void initState() {
    super.initState();
    _store.ensureLoaded();
    final curRawi = _store.selectedRawiId;
    if (curRawi != null) {
      _selectedQariId = qiraatRawiById(curRawi)?.qariId;
      if (curRawi != _compareRawiA) _compareRawiB = curRawi;
    }
  }

  @override
  void dispose() {
    unawaited(_audio.stop());
    super.dispose();
  }

  Future<void> _download() async {
    setState(() => _downloadFailed = false);
    final ok = await _store.downloadAndInstall();
    if (!mounted) return;
    if (!ok) setState(() => _downloadFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1F2B26) : Colors.white;
    final ayahText = QuranTafsirService.getArabicAyahText(
          widget.surahNumber,
          widget.ayahNumber,
        ) ??
        '';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _store,
          _store.installedNotifier,
          _store.downloadProgressNotifier,
          _audio,
          QuranRiwayahMushafStore.instance,
        ]),
        builder: (ctx, _) {
          final isInstalled = _store.isInstalled;
          final progress = _store.downloadProgressNotifier.value;
          final rawiId = _store.selectedRawiId;
          final spots = isInstalled
              ? _store.getAyahSpots(
                  widget.surahNumber,
                  widget.ayahNumber,
                  rawiId: rawiId,
                )
              : const <QiraatWordSpot>[];
          final pageSummary = isInstalled
              ? _store.getPageAyahSpotsSummary(
                  widget.pageNumber,
                  rawiId: rawiId,
                )
              : const <({int surah, int ayah, int spotCount})>[];

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.86,
            ),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'القراءات العشر — سورة ${QuranSurahMetadata.nameAr(widget.surahNumber)} • آية ${toArabicIndicDigits(widget.ayahNumber)}',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (ayahText.isNotEmpty)
                                Text(
                                  ayahText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondary,
                                  ),
                                ),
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
                  if (isInstalled) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('مواضع الخلاف', style: TextStyle(fontSize: 12))),
                          ButtonSegment(value: true, label: Text('مقارنة راويين', style: TextStyle(fontSize: 12))),
                        ],
                        selected: {_compareMode},
                        onSelectionChanged: (s) => setState(() => _compareMode = s.first),
                      ),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      activeThumbColor: _kQiraatAccent,
                      title: const Text('تمييز مواضع القراءات في المصحف', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      value: _store.highlightOnMushaf,
                      onChanged: (v) => unawaited(_store.setHighlightOnMushaf(v)),
                    ),
                    if (!_compareMode) ...[
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: FilterChip(
                                label: const Text('كل القراء', style: TextStyle(fontSize: 11)),
                                selected: _selectedQariId == null,
                                onSelected: (_) {
                                  setState(() => _selectedQariId = null);
                                  unawaited(_store.setSelectedRawiId(null));
                                },
                              ),
                            ),
                            for (final q in kTenQaris)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: FilterChip(
                                  label: Text(q.shortNameAr, style: const TextStyle(fontSize: 11)),
                                  selected: _selectedQariId == q.id,
                                  onSelected: (_) {
                                    setState(() => _selectedQariId = q.id);
                                    final firstRawi = kTwentyRawis.firstWhere((r) => r.qariId == q.id);
                                    unawaited(_store.setSelectedRawiId(firstRawi.id));
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 38,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            if (_selectedQariId == null)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: ChoiceChip(
                                  label: const Text(
                                    'الكل (العشر)',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                  selected: rawiId == null,
                                  onSelected: (_) =>
                                      unawaited(_store.setSelectedRawiId(null)),
                                ),
                              ),
                            for (final r in kTwentyRawis.where(
                              (r) => _selectedQariId == null || r.qariId == _selectedQariId,
                            ))
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    '${r.nameAr} (${qiraatQariById(r.qariId)?.shortNameAr ?? ''})',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: rawiId == r.id,
                                  onSelected: (_) {
                                    setState(() => _selectedQariId = r.qariId);
                                    unawaited(_store.setSelectedRawiId(r.id));
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                  if (_audio.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Text(
                        _audio.errorMessage!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _kQiraatAccent.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      QuranRiwayahMushafStore.instance.isRiwayahActive
                                          ? 'المصحف الحالي: ${QuranRiwayahMushafStore.instance.activeMeta!.titleAr}'
                                          : 'قراءة المصحف الكامل برواية أخرى (٧ روايات)',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'ورش • قالون • شعبة • الدوري • السوسي • البزي • قنبل',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: secondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (QuranRiwayahMushafStore
                                  .instance.isRiwayahActive)
                                TextButton(
                                  onPressed: () => unawaited(
                                    QuranRiwayahMushafStore.instance
                                        .activateRiwayah(null),
                                  ),
                                  child: const Text('حفص'),
                                ),
                              FilledButton.tonal(
                                onPressed: () {
                                  Navigator.of(ctx).pop();
                                  unawaited(
                                    showMushafRiwayahPickerSheet(
                                      context,
                                      onBeforeActivateNonHafs:
                                          widget.onBeforeActivateNonHafs,
                                    ),
                                  );
                                },
                                child: const Text('اختيار الرواية'),
                              ),
                            ],
                          ),
                        ),
                        if (!isInstalled)
                          GharibMutashabihatDownloadBanner(
                            title: 'موسوعة القراءات العشر (١٠ قراء • ٢٠ راوياً)',
                            subtitle:
                                '٣٬٤٥٥ آية • ٥٬٧٨٣ موضع خلاف + صوتيات الرواة (1.0 MB • دون إنترنت للنصوص)',
                            progress: progress,
                            failed: _downloadFailed,
                            isDark: isDark,
                            onDownload: _download,
                            onCancel: _store.cancelDownload,
                          )
                        else if (_compareMode)
                          MushafQiraatCompareView(
                            surahNumber: widget.surahNumber,
                            ayahNumber: widget.ayahNumber,
                            rawiAId: _compareRawiA,
                            rawiBId: _compareRawiB,
                            onChangeRawiA: (v) => setState(() => _compareRawiA = v),
                            onChangeRawiB: (v) => setState(() => _compareRawiB = v),
                            cardBg: cardBg,
                            secondary: secondary,
                          )
                        else if (spots.isEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.accent.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rawiId == null
                                      ? 'لا توجد مواضع خلاف مسجلة في هذه الآية.'
                                      : 'لا يوجد خلاف مسجل لرواية ${qiraatRawiById(rawiId)?.nameAr ?? ''} في هذه الآية.',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (pageSummary.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () => setState(
                                      () => _showPageSpots = !_showPageSpots,
                                    ),
                                    icon: const Icon(
                                      CupertinoIcons.list_bullet,
                                      size: 16,
                                    ),
                                    label: Text(
                                      'مواضع الصفحة ${toArabicIndicDigits(widget.pageNumber)} (${toArabicIndicDigits(pageSummary.length)} آيات)',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (_showPageSpots && pageSummary.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            for (final item in pageSummary)
                              ListTile(
                                dense: true,
                                title: Text(
                                  'سورة ${QuranSurahMetadata.nameAr(item.surah)} • الآية ${toArabicIndicDigits(item.ayah)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                trailing: Text(
                                  '${toArabicIndicDigits(item.spotCount)} مواضع',
                                  style: const TextStyle(
                                    color: _kQiraatAccent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                onTap: widget.onJumpToAyah == null
                                    ? null
                                    : () {
                                        Navigator.pop(ctx);
                                        widget.onJumpToAyah!(
                                          widget.pageNumber,
                                          item.surah,
                                          item.ayah,
                                        );
                                      },
                              ),
                          ],
                        ] else ...[
                          for (final spot in spots)
                            QiraatSpotCard(
                              spot: spot,
                              selectedRawiId: rawiId,
                              cardBg: cardBg,
                              secondary: secondary,
                              playingUrl: _audio.playingUrl,
                              isLoadingAudio: _audio.isLoading,
                              onToggleAudio: (u) => unawaited(_audio.togglePlay(u)),
                            ),
                        ],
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
