import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../services/quran_audio_service.dart';
import '../../services/quran_review_controller.dart';
import '../../services/quran_voice_recitation_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

export 'mushaf_review_overlays.dart'
    show MushafAutoScrollPill, showMushafMistakeExplanationSheet;

class MushafReviewDock extends StatelessWidget {
  final MushafPaperTheme paper;
  final QuranReaderSettings settings;
  final QuranReviewController reviewController;
  final int currentPage;
  final VoidCallback onStartAudioReview;
  final VoidCallback onToggleVoiceRecitation;
  final VoidCallback onOpenReviewSheet;
  final VoidCallback onExitReviewMode;
  final ValueChanged<QuranRecitationMistake>? onExplainMistake;

  const MushafReviewDock({
    super.key,
    required this.paper,
    required this.settings,
    required this.reviewController,
    required this.currentPage,
    required this.onStartAudioReview,
    required this.onToggleVoiceRecitation,
    required this.onOpenReviewSheet,
    required this.onExitReviewMode,
    this.onExplainMistake,
  });

  @override
  Widget build(BuildContext context) {
    final voice = QuranVoiceRecitationService.instance;
    final audio = QuranAudioService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([
        reviewController.bannerNotifier,
        audio,
        voice,
      ]),
      builder: (context, _) {
        final prog = reviewController.pageProgress(currentPage);
        final isVoiceMode = settings.reviewMode.usesVoiceMic;
        final isAudioPlaying = audio.isPlaying || audio.isWaitingTestDelay;
        final isVoiceOrTestAudioActive =
            voice.isActive ||
            (settings.reviewMode == QuranReviewMode.testBeforeAudio &&
                audio.hasActiveSession);
        final modeAccent = paper.isDark ? paper.accentColor : AppColors.primary;

        return Container(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
          decoration: BoxDecoration(
            color: paper.bannerBgColor.withValues(alpha: 0.98),
            border: Border(
              top: BorderSide(
                color: modeAccent.withValues(alpha: 0.45),
                width: 1.0,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isVoiceMode &&
                  (voice.isActive ||
                      (settings.reviewMode == QuranReviewMode.testBeforeAudio &&
                          audio.hasActiveSession) ||
                      voice.errorMessage != null))
                _LiveVoiceTranscriptBar(
                  paper: paper,
                  settings: settings,
                  reviewController: reviewController,
                  voice: voice,
                  audio: audio,
                  onExplainMistake: onExplainMistake,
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
                                color: (isVoiceMode && isVoiceOrTestAudioActive
                                        ? Colors.redAccent
                                        : modeAccent)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isVoiceMode
                                    ? (isVoiceOrTestAudioActive
                                          ? CupertinoIcons.mic_fill
                                          : CupertinoIcons.mic)
                                    : CupertinoIcons.eye_slash_fill,
                                size: 15,
                                color: isVoiceMode && isVoiceOrTestAudioActive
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
                                          settings.reviewMode.shortLabelAr,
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
                                    'كُشفت ${toArabicIndicDigits(prog.revealed)} من ${toArabicIndicDigits(prog.total)} آيات',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: paper.inkColor.withValues(
                                        alpha: 0.72,
                                      ),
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
                  const SizedBox(width: 6),
                  if (isVoiceMode)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        backgroundColor: isVoiceOrTestAudioActive
                            ? Colors.redAccent
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onToggleVoiceRecitation,
                      icon: Icon(
                        isVoiceOrTestAudioActive
                            ? CupertinoIcons.stop_fill
                            : CupertinoIcons.mic_fill,
                        size: 14,
                      ),
                      label: Text(
                        voice.isInitializing
                            ? 'جاري...'
                            : (isVoiceOrTestAudioActive
                                  ? 'إيقاف'
                                  : 'ابدأ بصوتك'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  else if (!isAudioPlaying &&
                      settings.reviewMode != QuranReviewMode.tapToReveal)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: onStartAudioReview,
                      icon: const Icon(Icons.play_arrow_rounded, size: 15),
                      label: const Text(
                        'ابدأ التسميع',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  const SizedBox(width: 2),
                  Tooltip(
                    message: 'تلميح: نقرة لكلمة واحدة (٣ ث) • مطوّل لآية (٣ ث)',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () =>
                          reviewController.peekNextWordOnPage(currentPage),
                      onLongPress: () =>
                          reviewController.peekCurrentAyahOnPage(currentPage),
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          reviewController.hasTemporaryPeek
                              ? CupertinoIcons.lightbulb_fill
                              : CupertinoIcons.lightbulb,
                          size: 18,
                          color: reviewController.hasTemporaryPeek
                              ? AppColors.accent
                              : paper.inkColor,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: reviewController.isPeekAllActive
                        ? 'إخفاء الآيات مجدداً'
                        : 'معاينة الصفحة كاملة مؤقتاً',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: reviewController.togglePeekAll,
                    icon: Icon(
                      reviewController.isPeekAllActive
                          ? CupertinoIcons.eye_fill
                          : CupertinoIcons.eye,
                      size: 18,
                      color: reviewController.isPeekAllActive
                          ? AppColors.accent
                          : paper.inkColor,
                    ),
                  ),
                  IconButton(
                    tooltip: 'إعادة إخفاء آيات الصفحة',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () {
                      reviewController.resetPage(currentPage);
                      if (isVoiceMode && voice.isActive) {
                        voice.bindToPage(
                          currentPage,
                          startAyahIdx: 0,
                          isTajweed: settings.isTajweed,
                        );
                      }
                    },
                    icon: Icon(
                      CupertinoIcons.refresh,
                      size: 17,
                      color: paper.inkColor,
                    ),
                  ),
                  IconButton(
                    tooltip: 'إنهاء وضع المراجعة',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: onExitReviewMode,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: paper.inkColor.withValues(alpha: 0.65),
                    ),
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

class _LiveVoiceTranscriptBar extends StatelessWidget {
  final MushafPaperTheme paper;
  final QuranReaderSettings settings;
  final QuranReviewController reviewController;
  final QuranVoiceRecitationService voice;
  final QuranAudioService audio;
  final ValueChanged<QuranRecitationMistake>? onExplainMistake;

  const _LiveVoiceTranscriptBar({
    required this.paper,
    required this.settings,
    required this.reviewController,
    required this.voice,
    required this.audio,
    required this.onExplainMistake,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap:
          reviewController.latestMistake != null && onExplainMistake != null
          ? () => onExplainMistake!(reviewController.latestMistake!)
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: paper.paperColor.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: paper.borderColor.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            ValueListenableBuilder<double>(
              valueListenable: voice.soundLevelNotifier,
              builder: (_, lvl, _) => Icon(
                CupertinoIcons.waveform,
                size: 14,
                color: lvl > 1.5
                    ? AppColors.primary
                    : paper.accentColor.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ValueListenableBuilder<String>(
                valueListenable: voice.transcriptNotifier,
                builder: (_, transcript, _) {
                  final strictPaused =
                      settings.reviewMode != QuranReviewMode.voiceFollowOnly &&
                      settings.strictCorrectionHold &&
                      reviewController.currentMistake != null;
                  final isTestAudioPlaying =
                      settings.reviewMode == QuranReviewMode.testBeforeAudio &&
                      audio.hasActiveSession;
                  final statusText =
                      voice.errorMessage ??
                      (isTestAudioPlaying
                          ? 'جاري الاستماع للآية التي قرأتها — ستعود القراءة بعدها...'
                          : (strictPaused
                                ? 'أعد نطق الكلمة الحمراء أو المسها للمتابعة'
                                : (transcript.isNotEmpty
                                      ? transcript
                                      : (settings.reviewMode ==
                                                QuranReviewMode.testBeforeAudio
                                            ? 'اقرأ الآية كاملة بصوتك، وسيفتح الاستماع لها عند إتمامها'
                                            : (settings.reviewMode ==
                                                      QuranReviewMode
                                                          .voiceFollowOnly
                                                  ? 'اقرأ بصوتك — متابعة وعرض الكلمات دون أخطاء'
                                                  : 'اقرأ الآن بصوتك — ستظهر كل كلمة تقرأها فوراً...')))));
                  return Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: voice.errorMessage != null || strictPaused
                          ? Colors.redAccent
                          : paper.accentColor,
                    ),
                  );
                },
              ),
            ),
            if (reviewController.latestMistake != null &&
                onExplainMistake != null)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(
                  CupertinoIcons.info_circle,
                  size: 14,
                  color: Colors.redAccent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

