import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/quran_completion_adhkar.dart';
import '../../../theme/app_colors.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Section 3 — «دعاء ختم القرآن الكريم» bottom sheet accessible directly
/// from the Nahhas Mushaf reader settings.
Future<void> showNahhasKhatmDuaSheet(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1);
  final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
  final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

  final fullText = quranCompletionAdhkar
      .map((z) => z.text.replaceAll('"', '').trim())
      .join('\n\n');

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.sparkles,
                      color: Color(0xFFB4842E),
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'دعاء ختم القرآن الكريم',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'نسخ الدعاء',
                      icon: Icon(CupertinoIcons.doc_on_doc, size: 19, color: muted),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: fullText));
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text('تم نسخ دعاء ختم القرآن الكريم'),
                            ),
                          );
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'مشاركة الدعاء',
                      icon: Icon(CupertinoIcons.share, size: 19, color: muted),
                      onPressed: () => SharePlus.instance.share(
                        ShareParams(text: 'دعاء ختم القرآن الكريم\n\n$fullText'),
                      ),
                    ),
                    IconButton(
                      icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: quranCompletionAdhkar.length,
                  itemBuilder: (_, i) {
                    final item = quranCompletionAdhkar[i];
                    final cleaned = item.text.replaceAll('"', '').trim();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFB4842E).withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB4842E)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                toArabicIndicDigits(i + 1),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFB4842E),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            cleaned,
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.8,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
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
