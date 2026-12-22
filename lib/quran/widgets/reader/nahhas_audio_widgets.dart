import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_audio_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Polished live playback mini-bar for Section 3 Nahhas recitation.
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
    const emerald = Color(0xFF174C3C);
    const gold = Color(0xFFB4842E);

    return ListenableBuilder(
      listenable: ctrl,
      builder: (_, _) {
        if (!ctrl.hasActiveSession) return const SizedBox.shrink();
        final ayah = ctrl.activeAyah;
        final (modeLabel, modeColor) = switch (ctrl.mode) {
          NahhasPlayMode.ayahOnly => ('الآية', emerald),
          NahhasPlayMode.currentPage => ('الصفحة', const Color(0xFF0D9488)),
          NahhasPlayMode.fullSurah => ('السورة', const Color(0xFF1E56A0)),
          NahhasPlayMode.hifzRange => ('حفظ', gold),
        };
        final hifzBadge = ctrl.hifzBadge;
        final subLine = hifzBadge != null
            ? '${ctrl.reciter.nameAr} • $hifzBadge'
            : ctrl.reciter.nameAr;
        final title = ayah != null
            ? 'سورة ${QuranSurahMetadata.nameAr(ayah.surah)} • آية ${toArabicIndicDigits(ayah.ayahMadani)}'
            : ctrl.activeFullSurah != null
                ? 'سورة ${QuranSurahMetadata.nameAr(ctrl.activeFullSurah!)}'
                : ctrl.reciter.nameAr;

        return Container(
          key: const Key('nahhas_audio_mini_bar'),
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: barBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: modeColor.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Material(
                color: emerald,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: ctrl.isLoading
                      ? null
                      : () => unawaited(ctrl.togglePauseResume()),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: ctrl.isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              ctrl.isPlaying
                                  ? CupertinoIcons.pause_fill
                                  : CupertinoIcons.play_arrow_solid,
                              color: Colors.white,
                              size: 18,
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onOpenAudioSheet,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: modeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              modeLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: modeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10.8, color: mutedColor),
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
                    color: ctrl.repeatAyah ? emerald : mutedColor,
                  ),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'إيقاف التلاوة',
                onPressed: () => unawaited(ctrl.stop()),
                icon: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 20,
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

/// 3-mode playback cards row (Ayah / Page / Surah) for Ayah Action Sheet.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const emerald = Color(0xFF174C3C);

    Widget buildCard({
      required Key tileKey,
      required IconData icon,
      required String title,
      required String subtitle,
      required bool primary,
      required VoidCallback? onTap,
    }) {
      final bg = primary
          ? emerald
          : (isDark ? const Color(0xFF1F2723) : const Color(0xFFF3F6F4));
      final fg = primary
          ? Colors.white
          : (isDark ? AppColors.darkTextPrimary : emerald);
      final subColor = primary
          ? Colors.white.withValues(alpha: 0.82)
          : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary);

      return Expanded(
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: tileKey,
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: primary
                    ? null
                    : Border.all(color: emerald.withValues(alpha: 0.25)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: fg),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: subColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        buildCard(
          tileKey: const Key('nahhas_ayah_play_qaloon_btn'),
          icon: CupertinoIcons.play_circle_fill,
          title: 'الآية',
          subtitle: 'آية ${toArabicIndicDigits(ayahObject.ayahMadani)}',
          primary: true,
          onTap: () {
            onCloseSheet();
            unawaited(ctrl.playAyah(pageNumber: pdfPage, ayah: ayahObject));
          },
        ),
        const SizedBox(width: 8),
        buildCard(
          tileKey: const Key('nahhas_ayah_play_page_btn'),
          icon: CupertinoIcons.doc_text_fill,
          title: 'الصفحة',
          subtitle: 'ص ${toArabicIndicDigits(pdfPage)}',
          primary: false,
          onTap: ayahRects == null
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
        ),
        const SizedBox(width: 8),
        buildCard(
          tileKey: const Key('nahhas_ayah_play_surah_btn'),
          icon: CupertinoIcons.book_fill,
          title: 'السورة',
          subtitle: QuranSurahMetadata.nameAr(surah),
          primary: false,
          onTap: ayahRects == null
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
        ),
      ],
    );
  }
}
