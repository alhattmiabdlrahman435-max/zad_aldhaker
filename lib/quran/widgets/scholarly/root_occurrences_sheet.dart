import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show QuranTextStyles;
import '../../../theme/app_colors.dart';
import '../../models/quran_linguistic_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_linguistic_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Opens a compact RTL sheet listing Quranic occurrences sharing [root]
/// with optional one-tap jump to the verse in the Mushaf.
Future<void> showRootOccurrencesSheet({
  required BuildContext context,
  required String root,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
}) async {
  final occurrences = await QuranLinguisticStore.instance.findByRoot(root);
  final total = QuranLinguisticStore.instance.totalOccurrencesForRoot(root);
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final primary = isDark ? AppColors.darkGold : AppColors.primary;
      final spaced = root.split('').join(' ');

      return Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.70,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx).cardColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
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
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.search_circle_fill,
                            color: primary, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'مواضع الجذر «$spaced»',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'إجمالي المواضع في القرآن: ${toArabicIndicDigits(total)}',
                                style: TextStyle(fontSize: 12, color: primary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'إغلاق',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(CupertinoIcons.xmark_circle_fill),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: occurrences.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, idx) {
                        final RootOccurrence occ = occurrences[idx];
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          title: Text(
                            occ.wordText,
                            style: QuranTextStyles.tajweedHafsStyle(
                              fontSize: 22,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            'سورة ${QuranSurahMetadata.nameAr(occ.surah)} • الآية ${toArabicIndicDigits(occ.ayah)} • ص ${toArabicIndicDigits(occ.pageNumber)}',
                            style: TextStyle(fontSize: 12, color: primary),
                          ),
                          trailing: onJumpToAyah != null
                              ? Icon(CupertinoIcons.chevron_left,
                                  size: 16, color: primary)
                              : null,
                          onTap: onJumpToAyah == null
                              ? null
                              : () {
                                  Navigator.of(ctx).pop();
                                  onJumpToAyah(
                                    occ.pageNumber,
                                    occ.surah,
                                    occ.ayah,
                                  );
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
    },
  );
}
