import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show QuranTextStyles;
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_audio_service.dart';
import '../../services/quran_notes_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Header row for `UnifiedWordCardSheet` with word-by-word navigation,
/// live word-note count badge, and word audio pronunciation button.
class WordCardHeaderBar extends StatelessWidget {
  final int surahNumber;
  final int ayahNumber;
  final int activeWordIndex;
  final int totalWords;
  final String displayWord;
  final bool isDark;
  final Color primary;
  final Color goldAccent;
  final ValueChanged<int> onSwitchWord;
  final VoidCallback onOpenNoteEditor;

  const WordCardHeaderBar({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.activeWordIndex,
    required this.totalWords,
    required this.displayWord,
    required this.isDark,
    required this.primary,
    required this.goldAccent,
    required this.onSwitchWord,
    required this.onOpenNoteEditor,
  });

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioService.instance;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayWord,
                style: QuranTextStyles.tajweedHafsStyle(
                  fontSize: 30,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      'سورة ${QuranSurahMetadata.nameAr(surahNumber)} • الآية ${toArabicIndicDigits(ayahNumber)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: goldAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (totalWords > 1) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: activeWordIndex > 0
                          ? () => onSwitchWord(activeWordIndex - 1)
                          : null,
                      child: Icon(
                        CupertinoIcons.chevron_right_circle,
                        size: 18,
                        color: activeWordIndex > 0
                            ? primary
                            : Colors.grey.withValues(alpha: 0.4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${toArabicIndicDigits(activeWordIndex + 1)}/${toArabicIndicDigits(totalWords)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: activeWordIndex < totalWords - 1
                          ? () => onSwitchWord(activeWordIndex + 1)
                          : null,
                      child: Icon(
                        CupertinoIcons.chevron_left_circle,
                        size: 18,
                        color: activeWordIndex < totalWords - 1
                            ? primary
                            : Colors.grey.withValues(alpha: 0.4),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        ValueListenableBuilder<int>(
          valueListenable: QuranNotesStore.instance.notesChangedNotifier,
          builder: (ctx, _, _) {
            final count = QuranNotesStore.instance.cachedNoteCountForWord(
              surahNumber,
              ayahNumber,
              activeWordIndex,
            );
            return IconButton(
              tooltip: count > 0
                  ? 'ملاحظات الكلمة (${toArabicIndicDigits(count)})'
                  : 'ملاحظة على الكلمة',
              onPressed: onOpenNoteEditor,
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    CupertinoIcons.pencil_ellipsis_rectangle,
                    color: primary,
                    size: 22,
                  ),
                  if (count > 0)
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          toArabicIndicDigits(count),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        ListenableBuilder(
          listenable: audio,
          builder: (ctx, _) {
            final speaking = audio.speakingWord?.surah == surahNumber &&
                audio.speakingWord?.ayah == ayahNumber &&
                audio.speakingWord?.wordIndex == activeWordIndex;
            return FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => audio.playWord(
                surah: surahNumber,
                ayah: ayahNumber,
                wordIndex: activeWordIndex,
                isTajweed: true,
              ),
              icon: speaking && audio.isWordLoading
                  ? const CupertinoActivityIndicator(
                      color: Colors.white,
                      radius: 7,
                    )
                  : Icon(
                      speaking
                          ? CupertinoIcons.speaker_3_fill
                          : CupertinoIcons.speaker_2_fill,
                      size: 16,
                    ),
              label: const Text(
                'نطق',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            );
          },
        ),
      ],
    );
  }
}
