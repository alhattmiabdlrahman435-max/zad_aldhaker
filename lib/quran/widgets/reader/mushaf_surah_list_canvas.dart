import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../models/quran_models.dart';
import '../sanaa_mushaf_chrome.dart';

/// Scrollable Surah-by-Surah view paired with a bottom Prev / QuickJump / Next
/// Surah navigation strip.
class MushafSurahListCanvas extends StatelessWidget {
  final int currentSurah;
  final int? selectedSurah;
  final int? selectedAyah;
  final MushafEdition edition;
  final MushafPaperTheme paper;
  final bool isTajweed;
  final double listFontSize;
  final List<HighlightVerse> highlights;
  final List<WordHighlight> wordHighlights;
  final AyahHighlightStyle highlightStyle;
  final ItemScrollController itemScrollController;
  final ItemPositionsListener itemPositionsListener;
  final void Function(int surah, int ayah, int wordIndex, String wordText)
      onWordTap;
  final void Function(int surah, int ayah) onAyahTap;
  final ValueChanged<int> onOpenSurahInfo;
  final VoidCallback onPreviousSurah;
  final VoidCallback onNextSurah;
  final VoidCallback onOpenQuickJump;

  const MushafSurahListCanvas({
    super.key,
    required this.currentSurah,
    required this.selectedSurah,
    required this.selectedAyah,
    required this.edition,
    required this.paper,
    required this.isTajweed,
    required this.listFontSize,
    required this.highlights,
    required this.wordHighlights,
    required this.highlightStyle,
    required this.itemScrollController,
    required this.itemPositionsListener,
    required this.onWordTap,
    required this.onAyahTap,
    required this.onOpenSurahInfo,
    required this.onPreviousSurah,
    required this.onNextSurah,
    required this.onOpenQuickJump,
  });

  @override
  Widget build(BuildContext context) {
    final initialIndex =
        (selectedSurah == currentSurah && selectedAyah != null)
            ? selectedAyah!
            : 0;

    return Column(
      children: [
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(6, 4, 6, 4),
            decoration: BoxDecoration(
              color: paper.paperColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: paper.borderColor.withValues(alpha: 0.48),
                width: 1.1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: QuranSurahListView(
                key: ValueKey(
                  'surah_list_${currentSurah}_${edition.name}_$isTajweed',
                ),
                surahNumber: currentSurah,
                highlights: highlights,
                wordHighlights: wordHighlights,
                ayahHighlightStyle: highlightStyle,
                itemScrollController: itemScrollController,
                itemPositionsListener: itemPositionsListener,
                initialScrollIndex: initialIndex,
                isTajweed: isTajweed,
                isDarkMode: paper.isDark,
                fontSize: listFontSize,
                ayahStyle: isTajweed
                    ? QuranTextStyles.tajweedHafsStyle(
                        color: paper.inkColor,
                        fontSize: listFontSize,
                        height: 1.85,
                      )
                    : QuranTextStyles.hafsStyle(
                        color: paper.inkColor,
                        fontSize: listFontSize,
                        height: 1.85,
                      ),
                onWordTap: onWordTap,
                onAyahNumberTap: onAyahTap,
                onLongPress: (surah, verse, _) => onAyahTap(surah, verse),
                surahHeaderBuilder: (ctx, surahNum) => SanaaSurahHeaderBanner(
                  surahNumber: surahNum,
                  paperTheme: paper,
                  onInfoTap: () => onOpenSurahInfo(surahNum),
                ),
                basmallahBuilder: (ctx, surahNum) => SanaaBasmallahBanner(
                  surahNumber: surahNum,
                  paperTheme: paper,
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: paper.bannerBgColor.withValues(alpha: 0.92),
            border: Border(
              top: BorderSide(color: paper.borderColor.withValues(alpha: 0.3)),
            ),
          ),
          child: Row(
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: paper.accentColor,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: currentSurah > 1 ? onPreviousSurah : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 19),
                label: const Text(
                  'السورة السابقة',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onOpenQuickJump,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: paper.paperColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: paper.borderColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    '${toArabicIndicDigits(currentSurah)} / ${toArabicIndicDigits(totalSurahCount)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: paper.accentColor,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: paper.accentColor,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: currentSurah < totalSurahCount ? onNextSurah : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 19),
                label: const Text(
                  'السورة التالية',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
