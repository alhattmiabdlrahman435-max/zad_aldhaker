import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_audio_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Compact mini player bar for Section 3 Nahhas Qaloon recitation.
class NahhasAudioMiniBar extends StatelessWidget {
  const NahhasAudioMiniBar({
    super.key,
    required this.barBg,
    required this.textColor,
    required this.mutedColor,
    required this.onOpenAudioSheet,
  });

  final Color barBg;
  final Color textColor;
  final Color mutedColor;
  final VoidCallback onOpenAudioSheet;

  @override
  Widget build(BuildContext context) {
    final ctrl = NahhasAudioController.instance;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (_, _) {
        if (!ctrl.hasActiveSession) return const SizedBox.shrink();
        final ayah = ctrl.activeAyah;
        final modeLabel = switch (ctrl.mode) {
          NahhasPlayMode.ayahOnly => 'الآية',
          NahhasPlayMode.currentPage => 'الصفحة',
          NahhasPlayMode.fullSurah => 'السورة',
          NahhasPlayMode.hifzRange => 'حفظ',
        };
        final hifzBadge = ctrl.hifzBadge;
        final subLine = hifzBadge != null
            ? '${ctrl.reciter.nameAr} • $hifzBadge'
            : ctrl.reciter.nameAr;
        final title = ayah != null
            ? '${QuranSurahMetadata.nameAr(ayah.surah)} • آية ${toArabicIndicDigits(ayah.ayahMadani)} ($modeLabel)'
            : ctrl.activeFullSurah != null
                ? 'سورة ${QuranSurahMetadata.nameAr(ctrl.activeFullSurah!)} ($modeLabel)'
                : ctrl.reciter.nameAr;

        return Container(
          key: const Key('nahhas_audio_mini_bar'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: barBg,
            border: Border(
              top: BorderSide(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: ctrl.isLoading
                    ? null
                    : () => unawaited(ctrl.togglePauseResume()),
                icon: ctrl.isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        ctrl.isPlaying
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_arrow_solid,
                        color: AppColors.primary,
                        size: 20,
                      ),
              ),
              Expanded(
                child: InkWell(
                  onTap: onOpenAudioSheet,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      Text(
                        subLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.5, color: mutedColor),
                      ),
                    ],
                  ),
                ),
              ),
              if (ctrl.mode == NahhasPlayMode.ayahOnly)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'تكرار الآية',
                  onPressed: ctrl.toggleRepeatAyah,
                  icon: Icon(
                    CupertinoIcons.repeat,
                    size: 18,
                    color: ctrl.repeatAyah ? AppColors.primary : mutedColor,
                  ),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => unawaited(ctrl.stop()),
                icon: Icon(
                  CupertinoIcons.xmark_circle,
                  size: 19,
                  color: mutedColor,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 3-mode Qaloon play buttons row (Ayah / Page / Surah) for Ayah Action Sheet.
class NahhasThreeModeAudioRow extends StatelessWidget {
  const NahhasThreeModeAudioRow({
    super.key,
    required this.pdfPage,
    required this.surah,
    required this.ayahObject,
    required this.ayahRects,
    required this.onCloseSheet,
  });

  final int pdfPage;
  final int surah;
  final NahhasAyahObject ayahObject;
  final NahhasAyahRectsData? ayahRects;
  final VoidCallback onCloseSheet;

  @override
  Widget build(BuildContext context) {
    final ctrl = NahhasAudioController.instance;
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            key: const Key('nahhas_ayah_play_qaloon_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              onCloseSheet();
              unawaited(ctrl.playAyah(pageNumber: pdfPage, ayah: ayahObject));
            },
            icon: const Icon(CupertinoIcons.play_arrow_solid, size: 15),
            label: const Text(
              'الآية',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('nahhas_ayah_play_page_btn'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: ayahRects == null
                ? null
                : () {
                    onCloseSheet();
                    unawaited(
                      ctrl.playPage(
                        pageNumber: pdfPage,
                        rects: ayahRects!,
                        startAtMadaniAyah: ayahObject.ayahMadani,
                      ),
                    );
                  },
            icon: const Icon(CupertinoIcons.doc_text_fill, size: 14),
            label: const Text(
              'الصفحة',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('nahhas_ayah_play_surah_btn'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: ayahRects == null
                ? null
                : () {
                    onCloseSheet();
                    unawaited(
                      ctrl.playSurah(
                        surah: surah,
                        rects: ayahRects!,
                        startAtMadaniAyah: ayahObject.ayahMadani,
                      ),
                    );
                  },
            icon: const Icon(CupertinoIcons.book_fill, size: 14),
            label: const Text(
              'السورة',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}
