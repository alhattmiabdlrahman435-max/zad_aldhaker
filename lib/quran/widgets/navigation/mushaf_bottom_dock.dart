import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../services/quran_audio_service.dart';
import '../../services/quran_review_controller.dart';
import '../../services/quran_riwayah_audio_service.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_riwayah_tasmee_controller.dart';
import '../quran_audio_player_bar.dart';
import 'mushaf_review_dock.dart';
import 'mushaf_riwayah_review_dock.dart';

/// Single Contextual Bottom Dock switching cleanly inside `Column` between:
/// 1) 4-Action Normal Bar (`التلاوة` | `المراجعة` | `الفهرس` | `الأدوات`)
/// 2) Unified Review / Voice Tasmee Bar ([MushafReviewDock])
/// 3) Audio Player Bar ([QuranAudioPlayerBar])
class MushafBottomDock extends StatelessWidget {
  final MushafPaperTheme paper;
  final QuranReaderSettings settings;
  final QuranReviewController reviewController;
  final int currentPage;
  final int currentSurah;
  final int fallbackAyah;
  final bool chromeVisible;
  final bool playerBarOpen;
  final VoidCallback onToggleAudioOrSettings;
  final VoidCallback onOpenReviewSheet;
  final VoidCallback onOpenQuickJump;
  final VoidCallback onOpenSidebar;
  final VoidCallback onStartAudioReview;
  final VoidCallback onToggleVoiceRecitation;
  final VoidCallback onExitReviewMode;
  final VoidCallback onOpenAudioSettings;
  final VoidCallback onCloseAudioBar;
  final ValueChanged<QuranRecitationMistake>? onExplainMistake;

  const MushafBottomDock({
    super.key,
    required this.paper,
    required this.settings,
    required this.reviewController,
    required this.currentPage,
    required this.currentSurah,
    required this.fallbackAyah,
    required this.chromeVisible,
    required this.playerBarOpen,
    required this.onToggleAudioOrSettings,
    required this.onOpenReviewSheet,
    required this.onOpenQuickJump,
    required this.onOpenSidebar,
    required this.onStartAudioReview,
    required this.onToggleVoiceRecitation,
    required this.onExitReviewMode,
    required this.onOpenAudioSettings,
    required this.onCloseAudioBar,
    this.onExplainMistake,
  });

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioService.instance;
    final rStore = QuranRiwayahMushafStore.instance;
    final rTasmee = QuranRiwayahTasmeeController.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([rStore, rTasmee]),
      builder: (context, _) {
        final showRiwayahReview = rStore.isRiwayahActive && rTasmee.isActive;
        final showAudio = !rStore.isRiwayahActive &&
            (playerBarOpen || audio.hasActiveSession) &&
            settings.reviewMode != QuranReviewMode.testBeforeAudio;
        final showReview =
            !rStore.isRiwayahActive && settings.reviewMode.isEnabled && !showAudio;

        if (!chromeVisible && !showAudio && !showReview && !showRiwayahReview) {
          return const SizedBox.shrink();
        }

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: showRiwayahReview
              ? KeyedSubtree(
                  key: const ValueKey('dock_riwayah_review'),
                  child: MushafRiwayahReviewDock(
                    paper: paper,
                    onOpenReviewSheet: onOpenReviewSheet,
                    onStartAudioReview: onStartAudioReview,
                    onExitReviewMode: onExitReviewMode,
                  ),
                )
              : showAudio
                  ? KeyedSubtree(
                      key: const ValueKey('dock_audio'),
                      child: ListenableBuilder(
                        listenable: audio,
                        builder: (context, _) {
                          return QuranAudioPlayerBar(
                            paper: paper,
                            settings: settings,
                            currentPage: currentPage,
                            currentSurah: currentSurah,
                            fallbackAyah: fallbackAyah,
                            onOpenAudioSettings: onOpenAudioSettings,
                            onCloseBar: onCloseAudioBar,
                          );
                        },
                      ),
                    )
                  : showReview
                      ? KeyedSubtree(
                          key: const ValueKey('dock_review'),
                          child: MushafReviewDock(
                            paper: paper,
                            settings: settings,
                            reviewController: reviewController,
                            currentPage: currentPage,
                            onStartAudioReview: onStartAudioReview,
                            onToggleVoiceRecitation: onToggleVoiceRecitation,
                            onOpenReviewSheet: onOpenReviewSheet,
                            onExitReviewMode: onExitReviewMode,
                            onExplainMistake: onExplainMistake,
                          ),
                        )
                      : KeyedSubtree(
                          key: const ValueKey('dock_normal'),
                          child: _FourActionBottomBar(
                            paper: paper,
                            settings: settings,
                            playerBarOpen: playerBarOpen,
                            onToggleAudioOrSettings: onToggleAudioOrSettings,
                            onOpenReviewSheet: onOpenReviewSheet,
                            onOpenQuickJump: onOpenQuickJump,
                            onOpenSidebar: onOpenSidebar,
                          ),
                        ),
        );
      },
    );
  }
}

class _FourActionBottomBar extends StatelessWidget {
  final MushafPaperTheme paper;
  final QuranReaderSettings settings;
  final bool playerBarOpen;
  final VoidCallback onToggleAudioOrSettings;
  final VoidCallback onOpenReviewSheet;
  final VoidCallback onOpenQuickJump;
  final VoidCallback onOpenSidebar;

  const _FourActionBottomBar({
    required this.paper,
    required this.settings,
    required this.playerBarOpen,
    required this.onToggleAudioOrSettings,
    required this.onOpenReviewSheet,
    required this.onOpenQuickJump,
    required this.onOpenSidebar,
  });

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioService.instance;
    final rActive = QuranRiwayahMushafStore.instance.isRiwayahActive;
    final rAudio = QuranRiwayahAudioService.instance;
    final rTasmee = QuranRiwayahTasmeeController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([rAudio, rTasmee]),
      builder: (context, _) {
        final playingAudio = rActive ? rAudio.isPlaying : audio.isPlaying;
        final audioActive =
            rActive ? rAudio.hasActiveSession : (playerBarOpen || audio.hasActiveSession);
        final reviewActive =
            rActive ? rTasmee.isActive : settings.reviewMode.isEnabled;
        return Container(
          padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
          decoration: BoxDecoration(
            color: paper.bannerBgColor.withValues(alpha: 0.98),
            border: Border(
              top: BorderSide(
                color: paper.borderColor.withValues(alpha: 0.35),
                width: 0.9,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _DockButton(
                  paper: paper,
                  icon: playingAudio
                      ? CupertinoIcons.pause_fill
                      : CupertinoIcons.speaker_2_fill,
                  label: playingAudio ? 'إيقاف' : 'التلاوة',
                  isActive: audioActive,
                  onTap: onToggleAudioOrSettings,
                ),
              ),
              Expanded(
                child: _DockButton(
                  paper: paper,
                  icon: reviewActive
                      ? CupertinoIcons.eye_slash_fill
                      : CupertinoIcons.eye_slash,
                  label: 'المراجعة',
                  isActive: reviewActive,
                  onTap: onOpenReviewSheet,
                ),
              ),
              Expanded(
                child: _DockButton(
                  paper: paper,
                  icon: CupertinoIcons.book_fill,
                  label: 'الفهرس',
                  onTap: onOpenQuickJump,
                ),
              ),
              Expanded(
                child: _DockButton(
                  paper: paper,
                  icon: Icons.menu_rounded,
                  label: 'الأدوات',
                  onTap: onOpenSidebar,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DockButton extends StatelessWidget {
  final MushafPaperTheme paper;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  const _DockButton({
    required this.paper,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = paper.isDark
        ? paper.accentColor.withValues(alpha: 0.22)
        : AppColors.primary.withValues(alpha: 0.14);
    final activeFg = paper.isDark ? paper.accentColor : AppColors.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: isActive ? activeBg : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: isActive
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: activeFg.withValues(alpha: 0.45),
                    ),
                  )
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isActive ? activeFg : paper.accentColor,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w700,
                    color: isActive
                        ? activeFg
                        : paper.inkColor.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
