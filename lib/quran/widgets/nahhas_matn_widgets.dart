import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/nahhas_books_models.dart';
import 'sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Poetic two-hemistich verse card used in `NahhasMatnReaderScreen`.
class NahhasMatnVerseCard extends StatelessWidget {
  const NahhasMatnVerseCard({
    super.key,
    required this.verse,
    required this.showHeader,
    required this.isBookmarked,
    required this.fontSize,
    required this.cardBg,
    required this.fgColor,
    required this.mutedColor,
    required this.onTap,
  });

  final NahhasMatnVerse verse;
  final bool showHeader;
  final bool isBookmarked;
  final double fontSize;
  final Color cardBg;
  final Color fgColor;
  final Color mutedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF174C3C).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              verse.chapter,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF174C3C),
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isBookmarked
                    ? const Color(0xFFB4842E)
                    : mutedColor.withValues(alpha: 0.14),
                width: isBookmarked ? 1.4 : 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB4842E).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        toArabicIndicDigits(verse.number),
                        style: const TextStyle(
                          color: Color(0xFFB4842E),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (isBookmarked)
                      const Icon(
                        CupertinoIcons.bookmark_fill,
                        size: 14,
                        color: Color(0xFFB4842E),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  verse.sadr,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: fontSize,
                    height: 1.65,
                  ),
                ),
                if (verse.ajuz.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    verse.ajuz,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: fontSize,
                      height: 1.65,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

void showNahhasMatnChaptersSheet({
  required BuildContext context,
  required List<NahhasMatnChapter> chapters,
  required Color cardBg,
  required Color fgColor,
  required Color mutedColor,
  required ValueChanged<int> onSelectVerse,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.65,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Text(
                      'فهرس الأبواب (${toArabicIndicDigits(chapters.length)})',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: fgColor,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(
                        CupertinoIcons.xmark_circle_fill,
                        color: mutedColor,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: chapters.length,
                  itemBuilder: (_, i) {
                    final ch = chapters[i];
                    return ListTile(
                      dense: true,
                      title: Text(
                        ch.title,
                        style: TextStyle(
                          color: fgColor,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Text(
                        'بيت ${toArabicIndicDigits(ch.startVerse)}',
                        style: TextStyle(color: mutedColor, fontSize: 12),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        onSelectVerse(ch.startVerse);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showNahhasMatnVerseActions({
  required BuildContext context,
  required String matnTitle,
  required NahhasMatnVerse verse,
  required bool isBookmarked,
  required Color cardBg,
  required Color fgColor,
  required VoidCallback onToggleBookmark,
}) {
  final shareText = '${verse.fullText}\n($matnTitle — بيت ${verse.number})';
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                isBookmarked
                    ? CupertinoIcons.bookmark_fill
                    : CupertinoIcons.bookmark,
                color: const Color(0xFFB4842E),
              ),
              title: Text(
                isBookmarked
                    ? 'إزالة العلامة المرجعية'
                    : 'حفظ علامة على هذا البيت',
                style: TextStyle(color: fgColor),
              ),
              onTap: () {
                Navigator.of(ctx).pop();
                onToggleBookmark();
              },
            ),
            ListTile(
              leading: Icon(CupertinoIcons.doc_on_doc, color: fgColor),
              title: Text('نسخ البيت', style: TextStyle(color: fgColor)),
              onTap: () async {
                Navigator.of(ctx).pop();
                await Clipboard.setData(ClipboardData(text: shareText));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ البيت')),
                  );
                }
              },
            ),
            ListTile(
              leading: Icon(CupertinoIcons.share, color: fgColor),
              title: Text('مشاركة البيت', style: TextStyle(color: fgColor)),
              onTap: () {
                Navigator.of(ctx).pop();
                SharePlus.instance.share(ShareParams(text: shareText));
              },
            ),
          ],
        ),
      ),
    ),
  );
}
