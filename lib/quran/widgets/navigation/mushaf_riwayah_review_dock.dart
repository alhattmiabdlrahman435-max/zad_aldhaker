import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_riwayah_audio_service.dart';
import '../../services/quran_riwayah_tasmee_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Docked bottom review bar for non-Hafs Riwayat mirroring Hafs's exact
/// `MushafReviewDock` layout: live status/word bar + mode selector dropdown +
/// red/green start/stop pill + Word Peek (💡) + Ayah Peek (👁) + Reset (↻) + Exit (✕).
class MushafRiwayahReviewDock extends StatelessWidget {
  final MushafPaperTheme paper;
  final VoidCallback onOpenReviewSheet;
  final VoidCallback onStartAudioReview;
  final VoidCallback onExitReviewMode;

  const MushafRiwayahReviewDock({
    super.key,
    required this.paper,
    required this.onOpenReviewSheet,
    required this.onStartAudioReview,
    required this.onExitReviewMode,
  });

  @override
  Widget build(BuildContext context) {
    final tasmee = QuranRiwayahTasmeeController.instance;
    final audio = QuranRiwayahAudioService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([tasmee, audio]),
      builder: (context, _) {
        final mode = tasmee.reviewMode;
        final isVoiceMode = mode.usesVoiceMic;
        final isActiveMic = tasmee.isListening;
        final isAudioMode = mode == QuranReviewMode.revealWithAudio;
        final isPlaying = audio.isPlaying;
        final modeAccent = paper.isDark ? paper.accentColor : AppColors.primary;
        final feedback = tasmee.lastFeedback;
        final audioErr = audio.errorMessage;
        final statusText = audioErr ??
            (tasmee.longPauseDetected
                ? (tasmee.statusMessage ?? 'توقف طويل — استكمل القراءة')
                : (feedback?.messageAr ??
                    tasmee.statusMessage ??
                    (isAudioMode
                        ? (isPlaying
                            ? (tasmee.activeMeta?.reciterNameAr ??
                                'جاري تلاوة الرواية...')
                            : 'اضغط ابدأ للاستماع بتلاوة ${tasmee.activeMeta?.rawiNameAr ?? ''}')
                        : (isActiveMic
                            ? 'استمع الآن – ابدأ القراءة...'
                            : 'اضغط ابدأ لتشغيل المراجعة'))));

        final activeAyah = tasmee.activeCursorAyah;
        final allWords = tasmee.activeAyahWords;
        final visibleCount = tasmee.visibleWordCountInActiveAyah;
        final showAyahStrip = allWords.isNotEmpty && visibleCount > 0;

        return Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
          decoration: BoxDecoration(
            color: paper.bannerBgColor.withValues(alpha: 0.98),
            border: Border(
              top: BorderSide(color: modeAccent.withValues(alpha: 0.45)),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isVoiceMode || feedback != null || tasmee.statusMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: paper.paperColor.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: paper.borderColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.waveform,
                        size: 15,
                        color: feedback?.status == RiwayahEvalStatus.genuineMistake
                            ? Colors.redAccent
                            : modeAccent,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: feedback?.status == RiwayahEvalStatus.genuineMistake
                                ? Colors.redAccent
                                : paper.inkColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (showAyahStrip)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: paper.paperColor.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: modeAccent.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (activeAyah != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            'سورة ${QuranSurahMetadata.nameAr(activeAyah.surah)} • آية ${toArabicIndicDigits(activeAyah.ayah)}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: modeAccent,
                            ),
                          ),
                        ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (int i = 0; i < visibleCount; i++)
                              Container(
                                margin: const EdgeInsets.only(left: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: tasmee.mistakenIndicesInAyah.contains(i)
                                      ? Colors.redAccent.withValues(alpha: 0.22)
                                      : (i == tasmee.cursorWordIndex
                                          ? AppColors.accent.withValues(alpha: 0.24)
                                          : (i < tasmee.cursorWordIndex
                                              ? AppColors.primary.withValues(alpha: 0.16)
                                              : Colors.transparent)),
                                  borderRadius: BorderRadius.circular(6),
                                  border: i == tasmee.cursorWordIndex
                                      ? Border.all(color: AppColors.accent)
                                      : null,
                                ),
                                child: Text(
                                  allWords[i],
                                  style: TextStyle(
                                    fontFamily: tasmee.activeMeta?.fontFamily,
                                    fontSize: 15,
                                    color: paper.inkColor,
                                  ),
                                ),
                              ),
                            if (visibleCount < allWords.length)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '•••',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: paper.inkColor.withValues(alpha: 0.45),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onOpenReviewSheet,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: (isVoiceMode && isActiveMic
                                        ? Colors.redAccent
                                        : modeAccent)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isVoiceMode
                                    ? (isActiveMic
                                        ? CupertinoIcons.mic_fill
                                        : CupertinoIcons.mic)
                                    : CupertinoIcons.eye_slash_fill,
                                size: 15,
                                color: isVoiceMode && isActiveMic
                                    ? Colors.redAccent
                                    : modeAccent,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          mode.shortLabelAr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: paper.inkColor,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.arrow_drop_down_rounded,
                                        size: 18,
                                        color: modeAccent,
                                      ),
                                    ],
                                  ),
                                  Text(
                                    'كُشفت ${toArabicIndicDigits(tasmee.revealedCount)} من ${toArabicIndicDigits(tasmee.totalPageAyahs)} آيات',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: paper.inkColor.withValues(alpha: 0.72),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isVoiceMode || isAudioMode) ...[
                    const SizedBox(width: 6),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: (isVoiceMode ? isActiveMic : isPlaying)
                            ? Colors.redAccent
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: const Size(0, 34),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: isVoiceMode
                          ? () => unawaited(
                                isActiveMic
                                    ? tasmee.stopListening()
                                    : tasmee.startListening(),
                              )
                          : onStartAudioReview,
                      icon: Icon(
                        (isVoiceMode ? isActiveMic : isPlaying)
                            ? CupertinoIcons.stop_fill
                            : CupertinoIcons.play_fill,
                        size: 13,
                      ),
                      label: Text(
                        (isVoiceMode ? isActiveMic : isPlaying) ? 'إيقاف' : 'ابدأ',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'كشف كلمة',
                    visualDensity: VisualDensity.compact,
                    onPressed: tasmee.peekNextWord,
                    icon: Icon(CupertinoIcons.lightbulb, size: 19, color: paper.inkColor),
                  ),
                  IconButton(
                    tooltip: 'كشف آية',
                    visualDensity: VisualDensity.compact,
                    onPressed: tasmee.peekNextAyah,
                    icon: Icon(CupertinoIcons.eye, size: 19, color: paper.inkColor),
                  ),
                  IconButton(
                    tooltip: 'إعادة إخفاء الصفحة',
                    visualDensity: VisualDensity.compact,
                    onPressed: tasmee.resetCurrentPage,
                    icon: Icon(CupertinoIcons.refresh, size: 18, color: paper.inkColor),
                  ),
                  IconButton(
                    tooltip: 'إنهاء وحفظ',
                    visualDensity: VisualDensity.compact,
                    onPressed: onExitReviewMode,
                    icon: Icon(CupertinoIcons.xmark, size: 18, color: paper.inkColor),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
