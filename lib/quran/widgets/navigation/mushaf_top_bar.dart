import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../models/quran_models.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Minimal single-row top bar for [MushafReaderScreen] keeping focus on reading.
class MushafTopBar extends StatelessWidget {
  final MushafPaperTheme paper;
  final String surahNameAr;
  final int currentPage;
  final VoidCallback onBack;
  final VoidCallback onOpenQuickJump;
  final VoidCallback onOpenSearch;
  final VoidCallback onHideChrome;

  const MushafTopBar({
    super.key,
    required this.paper,
    required this.surahNameAr,
    required this.currentPage,
    required this.onBack,
    required this.onOpenQuickJump,
    required this.onOpenSearch,
    required this.onHideChrome,
  });

  @override
  Widget build(BuildContext context) {
    const btnConstraints = BoxConstraints(minWidth: 42, minHeight: 42);

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      decoration: BoxDecoration(
        color: paper.bannerBgColor.withValues(alpha: 0.96),
        border: Border(
          bottom: BorderSide(
            color: paper.borderColor.withValues(alpha: 0.35),
            width: 0.9,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'رجوع',
            padding: EdgeInsets.zero,
            constraints: btnConstraints,
            onPressed: onBack,
            icon: Icon(
              Icons.arrow_back_rounded,
              color: paper.inkColor,
              size: 21,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onOpenQuickJump,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: paper.paperColor.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: paper.borderColor.withValues(alpha: 0.42),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        'سورة $surahNameAr • ص ${toArabicIndicDigits(currentPage)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: paper.inkColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: paper.accentColor,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'البحث في القرآن',
            padding: EdgeInsets.zero,
            constraints: btnConstraints,
            onPressed: onOpenSearch,
            icon: Icon(CupertinoIcons.search, color: paper.inkColor, size: 19),
          ),
          IconButton(
            tooltip: 'ملء الشاشة',
            padding: EdgeInsets.zero,
            constraints: btnConstraints,
            onPressed: onHideChrome,
            icon: Icon(
              Icons.fullscreen_rounded,
              color: paper.inkColor.withValues(alpha: 0.80),
              size: 21,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive minimal corner pills shown when fullscreen chrome is hidden.
class MushafMinimalPeekPill extends StatelessWidget {
  final MushafPaperTheme paper;
  final String surahNameAr;
  final int currentPage;
  final VoidCallback onOpenQuickJump;
  final VoidCallback onShowChrome;

  const MushafMinimalPeekPill({
    super.key,
    required this.paper,
    required this.surahNameAr,
    required this.currentPage,
    required this.onOpenQuickJump,
    required this.onShowChrome,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
      child: Row(
        children: [
          Material(
            color: paper.bannerBgColor.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onOpenQuickJump,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: paper.borderColor.withValues(alpha: 0.34),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'سورة $surahNameAr • ص ${toArabicIndicDigits(currentPage)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: paper.inkColor.withValues(alpha: 0.82),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 14,
                      color: paper.accentColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          Material(
            color: paper.bannerBgColor.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onShowChrome,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: paper.accentColor.withValues(alpha: 0.38),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.fullscreen_exit_rounded,
                      size: 15,
                      color: paper.accentColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'إظهار الأدوات',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: paper.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
