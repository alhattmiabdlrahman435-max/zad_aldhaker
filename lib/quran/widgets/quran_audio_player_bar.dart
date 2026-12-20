import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_audio_service.dart';
import 'sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

export 'audio/quran_audio_settings_sheet.dart' show showQuranAudioSettingsSheet;
export 'audio/quran_review_mode_sheet.dart' show showQuranReviewModeSheet;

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
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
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
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 30,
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
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 30,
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
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 30,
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
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 26,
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
