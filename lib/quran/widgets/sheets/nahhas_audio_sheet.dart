import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_audio_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'nahhas_hifz_loop_sheet.dart';

/// Modal sheet strictly for Section 3: per-riwayah reciter picker, 3 playback
/// modes, and offline page/surah download management.
Future<void> showNahhasAudioSheet({
  required BuildContext context,
  required int currentPage,
  required int currentSurah,
  required NahhasAyahRectsData ayahRects,
  NahhasAyahObject? selectedAyah,
  String rawiLabel = 'قالون عن نافع',
  List<NahhasQaloonReciter>? availableReciters,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasAudioSheetBody(
      currentPage: currentPage,
      currentSurah: currentSurah,
      ayahRects: ayahRects,
      selectedAyah: selectedAyah,
      rawiLabel: rawiLabel,
      availableReciters:
          availableReciters ?? NahhasAudioController.instance.allowedReciters,
    ),
  );
}

class _NahhasAudioSheetBody extends StatefulWidget {
  const _NahhasAudioSheetBody({
    required this.currentPage,
    required this.currentSurah,
    required this.ayahRects,
    required this.rawiLabel,
    required this.availableReciters,
    this.selectedAyah,
  });

  final int currentPage;
  final int currentSurah;
  final NahhasAyahRectsData ayahRects;
  final String rawiLabel;
  final List<NahhasQaloonReciter> availableReciters;
  final NahhasAyahObject? selectedAyah;

  @override
  State<_NahhasAudioSheetBody> createState() => _NahhasAudioSheetBodyState();
}

class _NahhasAudioSheetBodyState extends State<_NahhasAudioSheetBody> {
  int _cachedBytes = 0;

  @override
  void initState() {
    super.initState();
    _refreshSize();
  }

  Future<void> _refreshSize() async {
    final ctrl = NahhasAudioController.instance;
    final b = await ctrl.downloadedBytes(ctrl.reciter.id);
    if (mounted) setState(() => _cachedBytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = NahhasAudioController.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
    final surahName = QuranSurahMetadata.nameAr(widget.currentSurah);
    final pageAyahs = widget.ayahRects.ayahsOnPage(widget.currentPage);
    final targetAyah =
        widget.selectedAyah ?? (pageAyahs.isNotEmpty ? pageAyahs.first : null);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: ctrl,
          builder: (_, _) {
            final mb = (_cachedBytes / 1048576).toStringAsFixed(1);
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.speaker_2_fill,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تلاوة وتحميل — ${widget.rawiLabel}',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'أوضاع التشغيل (ص ${toArabicIndicDigits(widget.currentPage)} • سورة $surahName)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _modeBtn(
                            key: const Key('nahhas_play_ayah_mode_btn'),
                            icon: CupertinoIcons.play_circle_fill,
                            label: 'الآية',
                            onTap: targetAyah == null
                                ? null
                                : () {
                                    Navigator.of(context).pop();
                                    unawaited(
                                      ctrl.playAyah(
                                        pageNumber: widget.currentPage,
                                        ayah: targetAyah,
                                      ),
                                    );
                                  },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _modeBtn(
                            key: const Key('nahhas_play_page_mode_btn'),
                            icon: CupertinoIcons.doc_text_fill,
                            label: 'الصفحة',
                            onTap: () {
                              Navigator.of(context).pop();
                              unawaited(
                                ctrl.playPage(
                                  pageNumber: widget.currentPage,
                                  rects: widget.ayahRects,
                                  startAtMadaniAyah: targetAyah?.ayahMadani,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _modeBtn(
                            key: const Key('nahhas_play_surah_mode_btn'),
                            icon: CupertinoIcons.book_fill,
                            label: 'السورة',
                            onTap: () {
                              Navigator.of(context).pop();
                              unawaited(
                                ctrl.playSurah(
                                  surah: widget.currentSurah,
                                  rects: widget.ayahRects,
                                  startAtMadaniAyah: targetAyah?.ayahMadani,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      key: const Key('nahhas_repeat_ayah_switch'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'تكرار الآية تلقائياً (عند وضع تشغيل الآية)',
                        style: TextStyle(fontSize: 12.5),
                      ),
                      value: ctrl.repeatAyah,
                      onChanged: (_) => ctrl.toggleRepeatAyah(),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      key: const Key('nahhas_open_hifz_loop_btn'),
                      onPressed: () {
                        final nav = Navigator.of(context);
                        final initAyah = targetAyah?.ayahMadani ?? 1;
                        final initSurah = targetAyah?.surah ?? widget.currentSurah;
                        nav.pop();
                        unawaited(showNahhasHifzLoopSheet(
                          context: nav.context,
                          initialSurah: initSurah,
                          initialAyah: initAyah,
                          ayahRects: widget.ayahRects,
                        ));
                      },
                      icon: const Icon(CupertinoIcons.repeat, size: 17),
                      label: Text(
                        ctrl.hifzBadge != null
                            ? 'مُكرّر الحفظ والنطاق (${ctrl.hifzBadge})'
                            : 'مُكرّر الحفظ والنطاق الصوتي (آية ← آية)',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Divider(height: 16),
                    Text(
                      'قراء ${widget.rawiLabel} (${toArabicIndicDigits(widget.availableReciters.length)})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.availableReciters.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: muted.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          'لا تتوفر حالياً تلاوة صوتية كاملة موثّقة برواية ${widget.rawiLabel} على خوادم التلاوة العامة، ولم يتم استبدالها برواية أخرى حفاظاً على دقة القراءة.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.55,
                            color: muted,
                          ),
                        ),
                      ),
                    for (final r in widget.availableReciters)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: ctrl.reciter.id == r.id
                                ? AppColors.primary
                                : muted.withValues(alpha: 0.18),
                            width: ctrl.reciter.id == r.id ? 1.5 : 1.0,
                          ),
                        ),
                        child: ListTile(
                          key: Key('nahhas_reciter_${r.id}'),
                          dense: true,
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r.nameAr,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: r.isAyahByAyah
                                      ? AppColors.primary.withValues(alpha: 0.14)
                                      : muted.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  r.isAyahByAyah ? 'تتبع الآيات' : 'سورة كاملة',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: r.isAyahByAyah
                                        ? AppColors.primary
                                        : muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            r.subtitleAr,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                          trailing: ctrl.reciter.id == r.id
                              ? const Icon(
                                  CupertinoIcons.checkmark_circle_fill,
                                  color: AppColors.primary,
                                  size: 20,
                                )
                              : null,
                          onTap: () async {
                            await ctrl.selectReciter(r);
                            await _refreshSize();
                          },
                        ),
                      ),
                    const Divider(height: 16),
                    Text(
                      'التحميل الأوفلاين (${ctrl.reciter.nameAr} • المحفوظ: $mb MB)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (ctrl.isDownloading) ...[
                      LinearProgressIndicator(
                        value: ctrl.downloadProgress > 0
                            ? ctrl.downloadProgress
                            : null,
                        borderRadius: BorderRadius.circular(6),
                        minHeight: 7,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ctrl.downloadStatus,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ),
                          TextButton(
                            onPressed: ctrl.cancelDownload,
                            child: const Text('إلغاء'),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('nahhas_dl_page_btn'),
                              onPressed: () async {
                                await ctrl.downloadPage(
                                  pageNumber: widget.currentPage,
                                  rects: widget.ayahRects,
                                  fallbackSurah: widget.currentSurah,
                                );
                                await _refreshSize();
                              },
                              icon: const Icon(
                                CupertinoIcons.arrow_down_doc,
                                size: 16,
                              ),
                              label: const Text(
                                'تحميل الصفحة',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('nahhas_dl_surah_btn'),
                              onPressed: () async {
                                await ctrl.downloadSurah(
                                  surah: widget.currentSurah,
                                  rects: widget.ayahRects,
                                );
                                await _refreshSize();
                              },
                              icon: const Icon(
                                CupertinoIcons.cloud_download,
                                size: 16,
                              ),
                              label: const Text(
                                'تحميل السورة',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_cachedBytes > 0)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const Key('nahhas_del_audio_btn'),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFDC0000),
                            ),
                            onPressed: () async {
                              await ctrl.deleteReciterDownloads(ctrl.reciter.id);
                              await _refreshSize();
                            },
                            icon: const Icon(CupertinoIcons.trash, size: 15),
                            label: Text('حذف تنزيلات القارئ ($mb MB)'),
                          ),
                        ),
                    ],
                    if (ctrl.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          ctrl.error!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFFDC0000),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _modeBtn({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return FilledButton.icon(
      key: key,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}
