import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../sanaa_mushaf_chrome.dart';

/// Offline 604-page Madinah Mushaf view with subtle book-spine edge borders
/// and a clickable bottom page-number medallion for Quick Jump.
class MushafPageCanvas extends StatelessWidget {
  final MushafEdition edition;
  final PageController pageController;
  final MushafPaperTheme paper;
  final List<HighlightVerse> highlights;
  final List<WordHighlight> wordHighlights;
  final AyahHighlightStyle highlightStyle;
  final bool isTajweed;
  final List<QuranBookmark> bookmarks;
  final int Function(int page) firstSurahOnPage;
  final ValueChanged<int> onPageChanged;
  final void Function(int surah, int ayah, int wordIndex, String wordText)
      onWordTap;
  final void Function(int surah, int ayah) onAyahTap;
  final VoidCallback onOpenQuickJump;
  final ValueChanged<int> onOpenSurahInfo;

  const MushafPageCanvas({
    super.key,
    required this.edition,
    required this.pageController,
    required this.paper,
    required this.highlights,
    required this.wordHighlights,
    required this.highlightStyle,
    required this.isTajweed,
    required this.bookmarks,
    required this.firstSurahOnPage,
    required this.onPageChanged,
    required this.onWordTap,
    required this.onAyahTap,
    required this.onOpenQuickJump,
    required this.onOpenSurahInfo,
  });

  @override
  Widget build(BuildContext context) {
    return QuranPageView(
      key: ValueKey('mushaf_${edition.name}'),
      pageController: pageController,
      onPageChanged: onPageChanged,
      highlights: highlights,
      wordHighlights: wordHighlights,
      ayahHighlightStyle: highlightStyle,
      isDarkMode: paper.isDark,
      isTajweed: isTajweed,
      pageBackgroundColor: paper.paperColor,
      ayahStyle: isTajweed
          ? QuranTextStyles.tajweedHafsStyle(color: paper.inkColor)
          : QuranTextStyles.hafsStyle(color: paper.inkColor),
      enableTwoPageLayout: true,
      twoPageMinWidth: 750,
      pagePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      twoPagePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      onWordTap: onWordTap,
      onAyahNumberTap: onAyahTap,
      onLongPressStart: (surah, verse, _) => onAyahTap(surah, verse),
      surahHeaderBuilder: (ctx, surahNum) => SanaaSurahHeaderBanner(
        surahNumber: surahNum,
        paperTheme: paper,
        onInfoTap: () => onOpenSurahInfo(surahNum),
      ),
      basmallahBuilder: (ctx, surahNum) => SanaaBasmallahBanner(
        surahNumber: surahNum,
        paperTheme: paper,
      ),
      pageBackgroundBuilder: (ctx, pageContent) {
        return Container(
          decoration: BoxDecoration(
            color: paper.paperColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: paper.borderColor.withValues(alpha: 0.52),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: paper.isDark ? 0.25 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 2.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: paper.borderColor.withValues(alpha: 0.24),
                width: 0.75,
              ),
            ),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              decoration: BoxDecoration(
                border: Border.symmetric(
                  vertical: BorderSide(
                    color: paper.borderColor.withValues(alpha: 0.14),
                    width: 0.75,
                  ),
                ),
              ),
              child: pageContent,
            ),
          ),
        );
      },
      topBarBuilder: (ctx, pageNum) {
        final pageJuz = getCurrentJuzNumberForPage(pageNum);
        String hizb = '';
        try {
          hizb = getCurrentHizbTextForPage(pageNum, isArabic: true);
        } catch (_) {}
        final hasPageBookmark = bookmarks.any((b) => b.pageNumber == pageNum);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Row(
            children: [
              Text(
                'الجزء ${toArabicIndicDigits(pageJuz)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: paper.accentColor,
                ),
              ),
              if (hizb.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    hizb,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: paper.inkColor.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (hasPageBookmark)
                const Icon(
                  CupertinoIcons.bookmark_fill,
                  size: 13,
                  color: AppColors.accent,
                ),
            ],
          ),
        );
      },
      bottomBarBuilder: (ctx, pageNum) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onOpenQuickJump,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(
                  color: paper.bannerBgColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: paper.borderColor.withValues(alpha: 0.45),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      toArabicIndicDigits(pageNum),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: paper.accentColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 13,
                      color: paper.accentColor.withValues(alpha: 0.72),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
