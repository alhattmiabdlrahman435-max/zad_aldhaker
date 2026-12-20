import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_mutashabihat_pack_store.dart';
import '../../services/quran_similarity_service.dart';
import '../../services/quran_tafsir_service.dart';
import '../../../theme/app_colors.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_gharib_mutashabihat_tabs.dart';

/// Lightweight bottom drawer inspired by Madinah Mushaf & Wahy combining:
/// 1) Direct Gharib / Word Meanings (`غريب القرآن ومعاني الكلمات`)
/// 2) Offline Mutashabihat (`المتشابهات اللفظية`) with tap-to-jump comparison
/// 3) Cumulative multi-ayah copy (`نسخ` & `إلحاق بالنسخ`)
Future<void> showAyahGharibAndMutashabihatSheet({
  required BuildContext context,
  required int surahNumber,
  required int ayahNumber,
  required void Function(int surah, int ayah) onJumpToSimilarAyah,
  int initialTab = 0,
}) async {
  final bundleFuture = QuranTafsirService.getScholarlyBundle(
    surahNumber,
    ayahNumber,
  );
  unawaited(QuranMutashabihatPackStore.instance.ensureLoaded());
  final matches = QuranMutashabihatService.findSimilarAyahs(
    surahNumber,
    ayahNumber,
  );

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      int activeTab = initialTab;
      final accumulator = QuranCopyAccumulator.instance;

      return Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final ayahText =
                QuranTafsirService.getArabicAyahText(surahNumber, ayahNumber) ??
                '';

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'سورة ${QuranSurahMetadata.nameAr(surahNumber)} • الآية ${toArabicIndicDigits(ayahNumber)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (ayahText.isNotEmpty)
                                  Text(
                                    ayahText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          ListenableBuilder(
                            listenable: accumulator,
                            builder: (_, _) {
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                    ),
                                    onPressed: () async {
                                      await accumulator.copySingleAyah(
                                        surahNumber,
                                        ayahNumber,
                                      );
                                      if (!ctx.mounted) return;
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        const SnackBar(
                                          content: Text('تم نسخ الآية'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      CupertinoIcons.doc_on_doc,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'نسخ',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                    ),
                                    onPressed: () async {
                                      accumulator.appendAyah(
                                        surahNumber,
                                        ayahNumber,
                                      );
                                      await accumulator.copyAllToClipboard();
                                      if (!ctx.mounted) return;
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'أُلحقت الآية — المجموع المنسوخ: ${toArabicIndicDigits(accumulator.count)} آيات',
                                          ),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      CupertinoIcons.plus_square_on_square,
                                      size: 14,
                                    ),
                                    label: Text(
                                      accumulator.count > 0
                                          ? 'إلحاق (${toArabicIndicDigits(accumulator.count)})'
                                          : 'إلحاق بالنسخ',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  if (accumulator.count > 0)
                                    IconButton(
                                      tooltip: 'تفريغ حافظة النسخ',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: accumulator.clear,
                                      icon: const Icon(
                                        Icons.clear_all_rounded,
                                        size: 18,
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: ValueListenableBuilder<bool>(
                        valueListenable:
                            QuranMutashabihatPackStore.instance.installedNotifier,
                        builder: (_, packInstalled, _) {
                          final packRulesCount = packInstalled
                              ? QuranMutashabihatPackStore.instance
                                  .getAyahRules(surahNumber, ayahNumber)
                                  .length
                              : 0;
                          final totalMutashabihat =
                              packRulesCount + matches.length;
                          return SegmentedButton<int>(
                            showSelectedIcon: false,
                            segments: [
                              const ButtonSegment(
                                value: 0,
                                icon: Icon(
                                  CupertinoIcons.book_circle,
                                  size: 15,
                                ),
                                label: Text(
                                  'غريب الكلمات',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                              ButtonSegment(
                                value: 1,
                                icon: const Icon(
                                  CupertinoIcons.arrow_branch,
                                  size: 15,
                                ),
                                label: Text(
                                  'المتشابهات (${toArabicIndicDigits(totalMutashabihat)})',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                            selected: {activeTab},
                            onSelectionChanged: (sel) =>
                                setSheetState(() => activeTab = sel.first),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: activeTab == 0
                          ? MushafGharibTabBody(
                              surahNumber: surahNumber,
                              ayahNumber: ayahNumber,
                              isDark: isDark,
                              bundleFuture: bundleFuture,
                            )
                          : MushafMutashabihatTabBody(
                              surahNumber: surahNumber,
                              ayahNumber: ayahNumber,
                              isDark: isDark,
                              localMatches: matches,
                              onJumpToAyah: onJumpToSimilarAyah,
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
