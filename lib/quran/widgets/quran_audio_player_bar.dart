import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getVerseCount;
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_review_controller.dart';
import '../services/quran_voice_recitation_service.dart';
import 'sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Compact, Sana'a-styled synchronized Quran audio player bar displayed inside
/// `MushafReaderScreen` whenever audio is active or toggled open.
class QuranAudioPlayerBar extends StatelessWidget {
  final MushafPaperTheme paper;
  final QuranReaderSettings settings;
  final int currentPage;
  final int currentSurah;
  final int fallbackAyah;
  final VoidCallback onOpenAudioSettings;
  final VoidCallback onCloseBar;

  const QuranAudioPlayerBar({
    super.key,
    required this.paper,
    required this.settings,
    required this.currentPage,
    required this.currentSurah,
    required this.fallbackAyah,
    required this.onOpenAudioSettings,
    required this.onCloseBar,
  });

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioService.instance;

    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        final activeSurah = audio.activeSurah ?? currentSurah;
        final activeAyah = audio.activeAyah ?? fallbackAyah;
        final surahName = QuranSurahMetadata.nameAr(activeSurah);
        final dl = audio.downloadProgress;
        final durMs = audio.duration.inMilliseconds;
        final posMs = audio.position.inMilliseconds;
        final progress = durMs > 0 ? (posMs / durMs).clamp(0.0, 1.0) : 0.0;

        return Container(
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
          decoration: BoxDecoration(
            color: paper.isDark
                ? const Color(0xFF1A2520)
                : Colors.white.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: paper.borderColor.withValues(alpha: 0.6),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: paper.isDark ? 0.35 : 0.10,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  /// Reciter & Active Verse Info (tappable to change reciter/settings)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onOpenAudioSettings,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 2,
                          horizontal: 2,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  CupertinoIcons.mic_fill,
                                  size: 13.5,
                                  color: paper.accentColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    audio.reciter.nameAr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: paper.inkColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: paper.accentColor.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    audio.reciter.riwayahAr,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: paper.accentColor,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  size: 16,
                                  color: paper.accentColor,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    audio.isWaitingTestDelay
                                        ? 'سمّع غيباً الآن: سورة $surahName (${toArabicIndicDigits(activeAyah)})...'
                                        : 'سورة $surahName • الآية ${toArabicIndicDigits(activeAyah)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: audio.isWaitingTestDelay
                                          ? AppColors.accent
                                          : paper.inkColor.withValues(
                                              alpha: 0.72,
                                            ),
                                    ),
                                  ),
                                ),
                                if (audio.ayahRepeatCount > 1) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '• تكرار ${toArabicIndicDigits(audio.currentAyahIteration)}/${toArabicIndicDigits(audio.ayahRepeatCount)}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  /// Transport Controls
                  IconButton(
                    tooltip: 'الآية السابقة',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: audio.hasActiveSession
                        ? audio.skipToPreviousAyah
                        : null,
                    icon: Icon(
                      Icons.skip_next_rounded, // RTL: points right (previous)
                      size: 20,
                      color: paper.inkColor.withValues(
                        alpha: audio.hasActiveSession ? 0.85 : 0.35,
                      ),
                    ),
                  ),
                  _PlayPauseButton(
                    paper: paper,
                    isPlaying: audio.isPlaying,
                    isBuffering: audio.isBuffering,
                    isWaitingTestDelay: audio.isWaitingTestDelay,
                    onTap: () {
                      audio.togglePlayPause(
                        fallbackSurah: activeSurah,
                        fallbackAyah: activeAyah,
                        currentPage: currentPage,
                        isTajweed: settings.isTajweed,
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'الآية التالية',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: audio.hasActiveSession
                        ? audio.skipToNextAyah
                        : null,
                    icon: Icon(
                      Icons.skip_previous_rounded, // RTL: points left (next)
                      size: 20,
                      color: paper.inkColor.withValues(
                        alpha: audio.hasActiveSession ? 0.85 : 0.35,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إعدادات القارئ والتكرار والتحميل',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: onOpenAudioSettings,
                    icon: Icon(
                      CupertinoIcons.repeat,
                      size: 17,
                      color:
                          settings.repeatScope != QuranRepeatScope.continuous ||
                              settings.ayahRepeatCount > 1
                          ? AppColors.accent
                          : paper.inkColor.withValues(alpha: 0.75),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إيقاف وإخفاء المشغل',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    onPressed: () {
                      audio.stop();
                      onCloseBar();
                    },
                    icon: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: paper.inkColor.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),

              /// Progress / Download / Error indicator strip
              if (dl != null && dl.isDownloading) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'جاري تحميل ${dl.labelAr} بدون إنترنت (${toArabicIndicDigits(dl.completedFiles)}/${toArabicIndicDigits(dl.totalFiles)})',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: paper.accentColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: dl.fraction,
                              minHeight: 3.5,
                              backgroundColor: paper.borderColor.withValues(
                                alpha: 0.2,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                paper.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: audio.cancelDownload,
                      child: const Text(
                        'إلغاء',
                        style: TextStyle(fontSize: 11, color: Colors.redAccent),
                      ),
                    ),
                  ],
                ),
              ] else if (audio.errorMessage != null) ...[
                const SizedBox(height: 5),
                Text(
                  audio.errorMessage!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else if (audio.isPlaying || audio.isPaused) ...[
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    backgroundColor: paper.borderColor.withValues(alpha: 0.22),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  final MushafPaperTheme paper;
  final bool isPlaying;
  final bool isBuffering;
  final bool isWaitingTestDelay;
  final VoidCallback onTap;

  const _PlayPauseButton({
    required this.paper,
    required this.isPlaying,
    required this.isBuffering,
    required this.isWaitingTestDelay,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isWaitingTestDelay ? AppColors.accent : AppColors.primary,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Center(
            child: isBuffering
                ? const CupertinoActivityIndicator(
                    color: Colors.white,
                    radius: 9,
                  )
                : Icon(
                    isWaitingTestDelay
                        ? Icons.visibility_rounded
                        : (isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded),
                    color: Colors.white,
                    size: 22,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Interactive status banner displayed at the top of the Mushaf when
/// Memorization / Review Mode (`وضع المراجعة والتسميع`) is active.
class QuranReviewModeBanner extends StatelessWidget {
  final MushafPaperTheme paper;
  final QuranReaderSettings settings;
  final QuranReviewController reviewController;
  final int currentPage;
  final VoidCallback onStartAudioReview;
  final VoidCallback onToggleVoiceRecitation;
  final VoidCallback onOpenReviewSheet;
  final VoidCallback onExitReviewMode;

  const QuranReviewModeBanner({
    super.key,
    required this.paper,
    required this.settings,
    required this.reviewController,
    required this.currentPage,
    required this.onStartAudioReview,
    required this.onToggleVoiceRecitation,
    required this.onOpenReviewSheet,
    required this.onExitReviewMode,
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

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(
              alpha: paper.isDark ? 0.30 : 0.11,
            ),
            border: Border(
              bottom: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onOpenReviewSheet,
                      child: Row(
                        children: [
                          Icon(
                            isVoiceMode
                                ? (isVoiceOrTestAudioActive
                                      ? CupertinoIcons.mic_fill
                                      : CupertinoIcons.mic)
                                : CupertinoIcons.eye_slash_fill,
                            size: 16,
                            color: isVoiceMode && isVoiceOrTestAudioActive
                                ? Colors.redAccent
                                : (paper.isDark
                                      ? AppColors.darkGold
                                      : AppColors.primary),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'المراجعة: ${settings.reviewMode.shortLabelAr}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: paper.inkColor,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_drop_down_rounded,
                                      size: 16,
                                      color: paper.inkColor,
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
                  const SizedBox(width: 4),
                  if (isVoiceMode)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        backgroundColor: isVoiceOrTestAudioActive
                            ? Colors.redAccent
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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
                          fontSize: 11,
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
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: onStartAudioReview,
                      icon: const Icon(Icons.play_arrow_rounded, size: 15),
                      label: const Text(
                        'ابدأ التسميع',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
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
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    onPressed: reviewController.togglePeekAll,
                    icon: Icon(
                      reviewController.isPeekAllActive
                          ? CupertinoIcons.eye_fill
                          : CupertinoIcons.eye,
                      size: 17,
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
                      minWidth: 30,
                      minHeight: 30,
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
                      size: 16,
                      color: paper.inkColor,
                    ),
                  ),
                  IconButton(
                    tooltip: 'إنهاء وضع المراجعة',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: onExitReviewMode,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: paper.inkColor.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
              if (isVoiceMode &&
                  (voice.isActive ||
                      (settings.reviewMode == QuranReviewMode.testBeforeAudio &&
                          audio.hasActiveSession) ||
                      voice.errorMessage != null)) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: paper.paperColor.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      ValueListenableBuilder<double>(
                        valueListenable: voice.soundLevelNotifier,
                        builder: (_, lvl, _) {
                          final active = lvl > 1.5;
                          return Icon(
                            CupertinoIcons.waveform,
                            size: 14,
                            color: active
                                ? AppColors.primary
                                : paper.accentColor.withValues(alpha: 0.6),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ValueListenableBuilder<String>(
                          valueListenable: voice.transcriptNotifier,
                          builder: (_, transcript, _) {
                            final strictPaused =
                                settings.reviewMode !=
                                    QuranReviewMode.voiceFollowOnly &&
                                settings.strictCorrectionHold &&
                                reviewController.currentMistake != null;
                            final isTestAudioPlaying =
                                settings.reviewMode ==
                                    QuranReviewMode.testBeforeAudio &&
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
                                                          QuranReviewMode
                                                              .testBeforeAudio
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
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Modal sheet for choosing the Memorization & Review Mode (`وضع المراجعة والتسميع`).
Future<void> showQuranReviewModeSheet({
  required BuildContext context,
  required QuranReaderSettings settings,
  required ValueChanged<QuranReviewMode> onSelectMode,
  required ValueChanged<bool> onSelectHighAccuracyModel,
  required ValueChanged<bool> onSelectStrictHold,
  required VoidCallback onResetAndStartVoice,
  required VoidCallback onResetAndStartAudio,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      var useFull = settings.useHighAccuracyVoiceModel;
      var strict = settings.strictCorrectionHold;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.90,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SafeArea(
            top: false,
            child: StatefulBuilder(
              builder: (ctx2, setSheetState) {
                return SingleChildScrollView(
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
                      const SizedBox(height: 10),
                      const Row(
                        children: [
                          Icon(
                            CupertinoIcons.mic_circle_fill,
                            color: AppColors.accent,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'وضع المراجعة وتثبيت الحفظ',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'تُخفى كلمات الآيات مع بقاء مواضعها وأرقامها؛ وعندما تقرأ بصوتك أو تستمع تظهر تلقائياً.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...QuranReviewMode.values.map((mode) {
                        final selected = settings.reviewMode == mode;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              onSelectMode(mode);
                              Navigator.pop(ctx);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8.5,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : (isDark
                                          ? const Color(0xFF212E29)
                                          : Colors.white),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.accent.withValues(alpha: 0.25),
                                  width: selected ? 1.8 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? CupertinoIcons.checkmark_circle_fill
                                        : CupertinoIcons.circle,
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.accent,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mode.labelAr,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          mode.descriptionAr,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isDark
                                                ? AppColors.darkTextSecondary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 4),
                      _TwoWaySelectorCard(
                        title: 'أسلوب التعامل مع الأخطاء',
                        subtitle: strict
                            ? 'يتوقف عند الكلمة الحمراء، ويدقق الحركات والمدود والتجويد'
                            : 'يركّز على الأساسيات فقط (الكلمات والحركات الأساسية دون المدود والتجويد) ويكمل',
                        leftLabel: 'مراجعة سريعة',
                        rightLabel: 'توقف صارم',
                        isRightSelected: strict,
                        isDark: isDark,
                        onSelectRight: (val) {
                          setSheetState(() => strict = val);
                          onSelectStrictHold(val);
                        },
                      ),
                      const SizedBox(height: 6),
                      _TwoWaySelectorCard(
                        title: 'محرك التسميع الصوتي',
                        subtitle: useFull
                            ? 'نموذج الدقة العالية (68 MB) — أدق للحركات'
                            : 'النموذج السريع (25 MB) — أنسب للقراءة السريعة',
                        leftLabel: 'سريع (25 MB)',
                        rightLabel: 'دقة عالية (68 MB)',
                        isRightSelected: useFull,
                        isDark: isDark,
                        onSelectRight: (val) {
                          setSheetState(() => useFull = val);
                          onSelectHighAccuracyModel(val);
                        },
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onResetAndStartVoice();
                        },
                        icon: const Icon(CupertinoIcons.mic_fill, size: 18),
                        label: const Text(
                          'إخفاء الصفحة والبدء بالتسميع بصوتك (المايكروفون)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onResetAndStartAudio();
                        },
                        icon: const Icon(Icons.play_circle_outline_rounded),
                        label: const Text(
                          'أو المراجعة بالاستماع مع القارئ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _TwoWaySelectorCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String leftLabel;
  final String rightLabel;
  final bool isRightSelected;
  final bool isDark;
  final ValueChanged<bool> onSelectRight;

  const _TwoWaySelectorCard({
    required this.title,
    required this.subtitle,
    required this.leftLabel,
    required this.rightLabel,
    required this.isRightSelected,
    required this.isDark,
    required this.onSelectRight,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1D2924) : Colors.white;
    final trackBg = isDark
        ? const Color(0xFF131C18)
        : AppColors.primary.withValues(alpha: 0.08);

    Widget buildOption(String label, bool selected, VoidCallback onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 7.5, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? Colors.white
                    : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: trackBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                buildOption(
                  leftLabel,
                  !isRightSelected,
                  () => onSelectRight(false),
                ),
                const SizedBox(width: 4),
                buildOption(
                  rightLabel,
                  isRightSelected,
                  () => onSelectRight(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Comprehensive modal sheet for choosing Reciter (with Riwayat), offline Surah/Page
/// download, playback speed, per-ayah repeat, range loop, and custom Hifz range.
Future<void> showQuranAudioSettingsSheet({
  required BuildContext context,
  required QuranReaderSettings settings,
  required int currentSurah,
  required int currentPage,
  required int currentAyah,
  required ValueChanged<QuranReaderSettings> onUpdateSettings,
  required void Function(QuranAyahRange? customRange) onStartPlayback,
}) async {
  final audio = QuranAudioService.instance;
  QuranReaderSettings draft = settings;
  final maxAyahInSurah = getVerseCount(currentSurah);
  int rangeStartAyah = 1;
  int rangeEndAyah = maxAyahInSurah;

  bool surahDownloaded = await audio.isSurahDownloaded(
    currentSurah,
    reciterId: draft.reciterId,
  );
  bool pageDownloaded = await audio.isPageDownloaded(
    currentPage,
    reciterId: draft.reciterId,
  );

  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surahName = QuranSurahMetadata.nameAr(currentSurah);

      return StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> refreshDownloadFlags() async {
            final sDl = await audio.isSurahDownloaded(
              currentSurah,
              reciterId: draft.reciterId,
            );
            final pDl = await audio.isPageDownloaded(
              currentPage,
              reciterId: draft.reciterId,
            );
            if (ctx.mounted) {
              setModalState(() {
                surahDownloaded = sDl;
                pageDownloaded = pDl;
              });
            }
          }

          void commitDraft(QuranReaderSettings next) {
            draft = next;
            onUpdateSettings(next);
            setModalState(() {});
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.86,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                top: false,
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
                            CupertinoIcons.speaker_2_fill,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'التلاوة الصوتية والحفظ والتحميل',
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(CupertinoIcons.xmark_circle_fill),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        children: [
                          /// Offline Download Card for Current Surah & Page
                          ListenableBuilder(
                            listenable: audio,
                            builder: (ctx, _) {
                              final dl = audio.downloadProgress;
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF212E29)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          CupertinoIcons.arrow_down_circle_fill,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'الاستماع بدون إنترنت (${draft.reciter.nameAr})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    if (dl != null && dl.isDownloading) ...[
                                      Text(
                                        'جاري تحميل ${dl.labelAr}: ${toArabicIndicDigits(dl.completedFiles)} / ${toArabicIndicDigits(dl.totalFiles)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      LinearProgressIndicator(
                                        value: dl.fraction,
                                        backgroundColor: AppColors.accent
                                            .withValues(alpha: 0.18),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                              AppColors.primary,
                                            ),
                                      ),
                                      Align(
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: TextButton(
                                          onPressed: audio.cancelDownload,
                                          child: const Text('إلغاء التحميل'),
                                        ),
                                      ),
                                    ] else ...[
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: surahDownloaded
                                                  ? null
                                                  : () async {
                                                      await audio.downloadSurah(
                                                        currentSurah,
                                                        reciterOverride:
                                                            draft.reciter,
                                                        surahNameAr: surahName,
                                                      );
                                                      await refreshDownloadFlags();
                                                    },
                                              icon: Icon(
                                                surahDownloaded
                                                    ? CupertinoIcons
                                                          .checkmark_seal_fill
                                                    : CupertinoIcons
                                                          .cloud_download,
                                                size: 16,
                                              ),
                                              label: Text(
                                                surahDownloaded
                                                    ? 'سورة $surahName محمّلة'
                                                    : 'تحميل سورة $surahName',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: pageDownloaded
                                                  ? null
                                                  : () async {
                                                      await audio.downloadPage(
                                                        currentPage,
                                                        reciterOverride:
                                                            draft.reciter,
                                                      );
                                                      await refreshDownloadFlags();
                                                    },
                                              icon: Icon(
                                                pageDownloaded
                                                    ? CupertinoIcons
                                                          .checkmark_seal_fill
                                                    : CupertinoIcons
                                                          .doc_on_clipboard,
                                                size: 16,
                                              ),
                                              label: Text(
                                                pageDownloaded
                                                    ? 'صفحة ${toArabicIndicDigits(currentPage)} محمّلة'
                                                    : 'تحميل صفحة ${toArabicIndicDigits(currentPage)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (dl?.error != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            dl!.error!,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 16),

                          /// Repeat Scope & Hifz Loop Controls
                          const Text(
                            'نطاق التلاوة والتكرار للحفظ',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: QuranRepeatScope.values.map((scope) {
                              final selected = draft.repeatScope == scope;
                              return ChoiceChip(
                                label: Text(scope.labelAr),
                                selected: selected,
                                onSelected: (_) => commitDraft(
                                  draft.copyWith(repeatScope: scope),
                                ),
                              );
                            }).toList(),
                          ),

                          if (draft.repeatScope ==
                              QuranRepeatScope.customRange) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF212E29)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.accent.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    'سورة $surahName من آية:',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  DropdownButton<int>(
                                    value: rangeStartAyah,
                                    items: List.generate(
                                      maxAyahInSurah,
                                      (i) => DropdownMenuItem(
                                        value: i + 1,
                                        child: Text(toArabicIndicDigits(i + 1)),
                                      ),
                                    ),
                                    onChanged: (v) {
                                      if (v == null) return;
                                      setModalState(() {
                                        rangeStartAyah = v;
                                        if (rangeEndAyah < v) rangeEndAyah = v;
                                      });
                                    },
                                  ),
                                  const Text(
                                    'إلى آية:',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  DropdownButton<int>(
                                    value: rangeEndAyah,
                                    items: List.generate(
                                      maxAyahInSurah - rangeStartAyah + 1,
                                      (i) {
                                        final val = rangeStartAyah + i;
                                        return DropdownMenuItem(
                                          value: val,
                                          child: Text(toArabicIndicDigits(val)),
                                        );
                                      },
                                    ),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(() => rangeEndAyah = v);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'تكرار كل آية:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [1, 2, 3, 5, 10].map((cnt) {
                                  final sel = draft.ayahRepeatCount == cnt;
                                  return ChoiceChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('${toArabicIndicDigits(cnt)}×'),
                                    selected: sel,
                                    onSelected: (_) => commitDraft(
                                      draft.copyWith(ayahRepeatCount: cnt),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),

                          if (draft.repeatScope !=
                              QuranRepeatScope.continuous) ...[
                            const SizedBox(height: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'تكرار المقطع:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [1, 2, 3, 5, 0].map((cnt) {
                                    final sel = draft.rangeRepeatCount == cnt;
                                    return ChoiceChip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        cnt == 0
                                            ? '∞'
                                            : '${toArabicIndicDigits(cnt)}×',
                                      ),
                                      selected: sel,
                                      onSelected: (_) => commitDraft(
                                        draft.copyWith(rangeRepeatCount: cnt),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'سرعة التلاوة:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [0.75, 1.0, 1.25, 1.5].map((spd) {
                                  final sel =
                                      (draft.playbackSpeed - spd).abs() < 0.05;
                                  return ChoiceChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('${spd}x'),
                                    selected: sel,
                                    onSelected: (_) => commitDraft(
                                      draft.copyWith(playbackSpeed: spd),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'قلب الصفحة تلقائياً مع القارئ',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            value: draft.autoTurnPage,
                            onChanged: (v) =>
                                commitDraft(draft.copyWith(autoTurnPage: v)),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'نطق الكلمة صوتياً عند لمسها',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: const Text(
                              'تشغيل النطق الفردي للكلمة القرآنية مع بطاقة التجويد والمعنى',
                              style: TextStyle(fontSize: 12),
                            ),
                            value: draft.playWordOnTap,
                            onChanged: (v) =>
                                commitDraft(draft.copyWith(playWordOnTap: v)),
                          ),

                          const Divider(height: 22),

                          /// Reciters List (Grouped with Riwayah & Educational badges)
                          const Text(
                            'اختر القارئ والرواية',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...QuranReciter.all.map((rec) {
                            final selected = draft.reciterId == rec.id;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  commitDraft(
                                    draft.copyWith(reciterId: rec.id),
                                  );
                                  await refreshDownloadFlags();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.primary.withValues(
                                            alpha: 0.12,
                                          )
                                        : (isDark
                                              ? const Color(0xFF212E29)
                                              : Colors.white),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.primary
                                          : AppColors.accent.withValues(
                                              alpha: 0.22,
                                            ),
                                      width: selected ? 1.8 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        selected
                                            ? CupertinoIcons
                                                  .checkmark_circle_fill
                                            : CupertinoIcons.mic_circle,
                                        color: selected
                                            ? AppColors.primary
                                            : AppColors.accent,
                                        size: 21,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              rec.nameAr,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${rec.riwayahAr} • ${rec.styleAr}',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: isDark
                                                    ? AppColors
                                                          .darkTextSecondary
                                                    : AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (rec.isEducational)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.accent.withValues(
                                              alpha: 0.18,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Text(
                                            'للحفظ',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.accent,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            final custom =
                                draft.repeatScope ==
                                    QuranRepeatScope.customRange
                                ? QuranAyahRange(
                                    startSurah: currentSurah,
                                    startAyah: rangeStartAyah,
                                    endSurah: currentSurah,
                                    endAyah: rangeEndAyah,
                                  )
                                : null;
                            onStartPlayback(custom);
                          },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            draft.repeatScope == QuranRepeatScope.customRange
                                ? 'بدء التلاوة (آية ${toArabicIndicDigits(rangeStartAyah)} - ${toArabicIndicDigits(rangeEndAyah)})'
                                : 'بدء التلاوة الآن (سورة $surahName • آية ${toArabicIndicDigits(currentAyah)})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
