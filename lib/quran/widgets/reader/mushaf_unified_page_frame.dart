import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Exact structural replica of Hafs's triple-bordered Mushaf page frame,
/// in-frame Juz/Hizb/Bookmark top bar, and clickable bottom page-number
/// medallion — unifying all non-Hafs Riwayat (SVG and text) with Hafs.
class MushafUnifiedPageFrame extends StatelessWidget {
  final RiwayahMushafMeta meta;
  final MushafPaperTheme paper;
  final int pageNumber;
  final int juzNumber;
  final int hizbNumber;
  final bool hasPageBookmark;
  final Widget child;
  final VoidCallback onOpenQuickJump;
  final VoidCallback onOpenRiwayahPicker;
  final VoidCallback onReturnToHafs;

  const MushafUnifiedPageFrame({
    super.key,
    required this.meta,
    required this.paper,
    required this.pageNumber,
    required this.juzNumber,
    required this.hizbNumber,
    required this.hasPageBookmark,
    required this.child,
    required this.onOpenQuickJump,
    required this.onOpenRiwayahPicker,
    required this.onReturnToHafs,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Container(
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
            child: Column(
              children: [
                _buildInFrameTopBar(),
                Expanded(child: child),
                _buildBottomMedallion(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInFrameTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        children: [
          Text(
            'الجزء ${toArabicIndicDigits(juzNumber)}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: paper.accentColor,
            ),
          ),
          if (hizbNumber > 0) ...[
            const SizedBox(width: 5),
            Text(
              'الحزب ${toArabicIndicDigits(hizbNumber)}',
              style: TextStyle(
                fontSize: 10.5,
                color: paper.inkColor.withValues(alpha: 0.65),
              ),
            ),
          ],
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onOpenRiwayahPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: (meta.isPrintedPageMatched
                        ? paper.accentColor
                        : Colors.amber.shade700)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (meta.isPrintedPageMatched
                          ? paper.accentColor
                          : Colors.amber.shade700)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 155),
                    child: Text(
                      meta.titleAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: meta.isPrintedPageMatched
                            ? paper.accentColor
                            : (paper.isDark
                                ? Colors.amber.shade300
                                : Colors.amber.shade900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 13,
                    color: paper.accentColor,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onReturnToHafs,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: paper.accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'حفص',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: paper.accentColor,
                ),
              ),
            ),
          ),
          if (hasPageBookmark) ...[
            const SizedBox(width: 5),
            const Icon(
              CupertinoIcons.bookmark_fill,
              size: 13,
              color: AppColors.accent,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomMedallion() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onOpenQuickJump,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2.5),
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
                    toArabicIndicDigits(pageNumber),
                    style: TextStyle(
                      fontSize: 12,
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
        ],
      ),
    );
  }
}
