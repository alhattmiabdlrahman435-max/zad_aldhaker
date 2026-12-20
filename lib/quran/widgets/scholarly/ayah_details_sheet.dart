import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../ramadan/widgets/ramadan_share_cards.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_tafsir_service.dart';

/// Converts Western digits to Arabic-Indic numerals (`٠١٢٣٤٥٦٧٨٩`).
import 'ayah_details_tabs.dart';
import 'ayah_interactive_header.dart';
import 'ayah_irab_tab.dart';
import 'ayah_scholar_cards.dart';
import 'sanaa_banners.dart';

Future<void> showAyahDetailsSheet({
  required BuildContext context,
  required int surahNumber,
  required int ayahNumber,
  required bool isBookmarked,
  required bool initialShowTranslation,
  required ValueChanged<bool> onShowTranslationChanged,
  required Future<void> Function(QuranBookmark bookmark) onToggleBookmark,
  Future<void> Function(int page)? onSyncKhatma,
  VoidCallback? onPlayAyah,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
  int initialTab = 0,
}) async {
  final surahNameAr = QuranSurahMetadata.nameAr(surahNumber);
  final totalAyahsInSurah = getVerseCount(surahNumber);
  int currentAyah = ayahNumber;

  bool bookmarked = isBookmarked;
  bool showTrans = initialShowTranslation;
  int activeTab = initialTab.clamp(0, 4); // 0: التفسير, 1: تدبر وعمل, 2: النزول والحديث, 3: التجويد, 4: الإعراب
  TajweedRule? expandedRule;

  Future<AyahScholarlyBundle> loadBundleFor(int a) {
    final cached = QuranTafsirService.getCachedBundleIfLoaded(surahNumber, a);
    return cached != null
        ? Future<AyahScholarlyBundle>.value(cached)
        : QuranTafsirService.getScholarlyBundle(surahNumber, a);
  }

  List<TajweedLetterRule> loadTajweedFor(int a) {
    try {
      return getAyahTajweedRules(
        surahNumber,
        a,
        includeNaturalMadd: false,
        includeTafkhim: true,
      ).expand((w) => w).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<AyahScholarlyBundle> bundleFuture = loadBundleFor(currentAyah);
  List<TajweedLetterRule> ayahRules = loadTajweedFor(currentAyah);

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
          final primary = isDark ? AppColors.darkGold : AppColors.primary;
          final pageNum = getPageNumber(surahNumber, currentAyah);
          final juzNum = getJuzNumber(surahNumber, currentAyah);
          final hizbText = getCurrentHizbTextForPage(pageNum, isArabic: true);
          final isSajda = QuranTafsirService.isSajda(surahNumber, currentAyah);
          final uthmaniText =
              getVerse(surahNumber, currentAyah, verseEndSymbol: false);
          final shareCleanText =
              QuranTafsirService.getArabicAyahText(surahNumber, currentAyah) ??
                  uthmaniText;
          final initialBundle = QuranTafsirService.getCachedBundleIfLoaded(
            surahNumber,
            currentAyah,
          );

          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            expand: false,
            builder: (ctx, scrollCtrl) {
              return Container(
                decoration: BoxDecoration(
                  color: Theme.of(ctx).cardColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(26)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color:
                              isDark ? AppColors.darkBorder : AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      /// Sheet Title Row
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'سورة $surahNameAr — الآية ${toArabicIndicDigits(currentAyah)}',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      if (isSajda) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: goldAccent.withValues(
                                              alpha: 0.18,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'سجدة تلاوة ۩',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: goldAccent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'الصفحة ${toArabicIndicDigits(pageNum)} • الجزء ${toArabicIndicDigits(juzNum)} • $hizbText',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(CupertinoIcons.xmark_circle_fill),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),

                      /// Scrollable Content
                      Expanded(
                        child: FutureBuilder<AyahScholarlyBundle>(
                          initialData: initialBundle,
                          future: bundleFuture,
                          builder: (ctx, snapshot) {
                            final bundle = snapshot.data;
                            final isLoadingBundle =
                                snapshot.connectionState == ConnectionState.waiting &&
                                    bundle == null;
                            final hadithOrAsbabCount = bundle == null
                                ? 0
                                : bundle.asbabAlNuzul.length +
                                    bundle.hadiths.length;

                            void selectTab(int idx) {
                              setSheetState(() => activeTab = idx);
                              if (scrollCtrl.hasClients) {
                                scrollCtrl.jumpTo(0);
                              }
                            }

                            return Column(
                              children: [
                                /// Pinned Scholarly Section Selector
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Theme.of(ctx).cardColor,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: (isDark ? AppColors.darkBorder : AppColors.border).withValues(alpha: 0.45),
                                        width: 0.6,
                                      ),
                                    ),
                                  ),
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        SheetTabPill(
                                          label: 'التفسير',
                                          icon: CupertinoIcons.book_fill,
                                          selected: activeTab == 0,
                                          primary: primary,
                                          onTap: () => selectTab(0),
                                        ),
                                        const SizedBox(width: 8),
                                        SheetTabPill(
                                          label: 'تدبر وعمل',
                                          icon: CupertinoIcons.lightbulb_fill,
                                          selected: activeTab == 1,
                                          primary: primary,
                                          onTap: () => selectTab(1),
                                        ),
                                        const SizedBox(width: 8),
                                        SheetTabPill(
                                          label: hadithOrAsbabCount > 0
                                              ? 'النزول والحديث (${toArabicIndicDigits(hadithOrAsbabCount)})'
                                              : 'النزول والحديث',
                                          icon: CupertinoIcons.text_quote,
                                          selected: activeTab == 2,
                                          primary: primary,
                                          onTap: () => selectTab(2),
                                        ),
                                        const SizedBox(width: 8),
                                        SheetTabPill(
                                          label: ayahRules.isNotEmpty
                                              ? 'التجويد (${toArabicIndicDigits(ayahRules.length)})'
                                              : 'التجويد',
                                          icon: CupertinoIcons.color_filter,
                                          selected: activeTab == 3,
                                          primary: primary,
                                          onTap: () => selectTab(3),
                                        ),
                                        const SizedBox(width: 8),
                                        SheetTabPill(
                                          label: 'الإعراب',
                                          icon: CupertinoIcons.textformat_abc,
                                          selected: activeTab == 4,
                                          primary: primary,
                                          onTap: () => selectTab(4),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ListView(
                                    controller: scrollCtrl,
                                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                                    children: [
                                      /// Wahy-inspired Interactive Word-by-Word Ayah Box
                                      AyahInteractiveWordBox(
                                        surahNumber: surahNumber,
                                        ayahNumber: currentAyah,
                                        fallbackText: shareCleanText,
                                        isDark: isDark,
                                        goldAccent: goldAccent,
                                        onOpenFullAyahSheet: () => selectTab(0),
                                        onJumpToAyah: onJumpToAyah,
                                      ),

                                      const SizedBox(height: 12),

                                      /// Quick Action Buttons Strip (single compact horizontal row)
                                      SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: [
                                            if (onPlayAyah != null) ...[
                                              ActionPillButton(
                                                icon: CupertinoIcons.speaker_2_fill,
                                                label: 'استماع',
                                                active: true,
                                                activeColor: primary,
                                                onTap: () {
                                                  Navigator.pop(ctx);
                                                  onPlayAyah();
                                                },
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            ActionPillButton(
                                              icon: bookmarked
                                                  ? CupertinoIcons.bookmark_fill
                                                  : CupertinoIcons.bookmark,
                                              label: bookmarked ? 'محفوظة' : 'علامة',
                                              active: bookmarked,
                                              activeColor: goldAccent,
                                              onTap: () async {
                                                await onToggleBookmark(
                                                  QuranBookmark(
                                                    surahNumber: surahNumber,
                                                    ayahNumber: currentAyah,
                                                    pageNumber: pageNum,
                                                    surahNameAr: surahNameAr,
                                                    excerpt: shareCleanText,
                                                    createdAt: DateTime.now(),
                                                  ),
                                                );
                                                setSheetState(
                                                  () => bookmarked = !bookmarked,
                                                );
                                              },
                                            ),
                                            const SizedBox(width: 6),
                                            ActionPillButton(
                                              icon: CupertinoIcons.doc_on_doc,
                                              label: 'نسخ',
                                              activeColor: primary,
                                              onTap: () {
                                                Clipboard.setData(
                                                  ClipboardData(
                                                    text:
                                                        '﴿$shareCleanText﴾\n[سورة $surahNameAr: $currentAyah]',
                                                  ),
                                                );
                                                ScaffoldMessenger.of(ctx).clearSnackBars();
                                                ScaffoldMessenger.of(ctx).showSnackBar(
                                                  const SnackBar(
                                                    content: Text('تم نسخ الآية الكريمة'),
                                                    duration: Duration(seconds: 2),
                                                  ),
                                                );
                                              },
                                            ),
                                            const SizedBox(width: 6),
                                            ActionPillButton(
                                              icon: CupertinoIcons.share,
                                              label: 'مشاركة',
                                              activeColor: primary,
                                              onTap: () {
                                                Navigator.pop(ctx);
                                                showShareCardPreviewSheet(
                                                  context: context,
                                                  title: 'مشاركة آية كريمة',
                                                  fileName:
                                                      'ayah_${surahNumber}_$currentAyah',
                                                  shareMessage:
                                                      '﴿$shareCleanText﴾ [سورة $surahNameAr: $currentAyah]',
                                                  cardContent: SanaaShareCardFrame(
                                                    badge:
                                                        'القرآن الكريم • سورة $surahNameAr',
                                                    headline: 'الآية $currentAyah',
                                                    body: '﴿ $shareCleanText ﴾',
                                                    footer:
                                                        'سورة $surahNameAr • الجزء $juzNum • صفحة $pageNum',
                                                  ),
                                                );
                                              },
                                            ),
                                            if (onSyncKhatma != null) ...[
                                              const SizedBox(width: 6),
                                              ActionPillButton(
                                                icon:
                                                    CupertinoIcons.checkmark_seal,
                                                label: 'الختمة (ص $pageNum)',
                                                activeColor: AppColors.success,
                                                onTap: () async {
                                                  await onSyncKhatma(pageNum);
                                                  if (ctx.mounted) {
                                                    Navigator.pop(ctx);
                                                  }
                                                },
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),

                                      const SizedBox(height: 14),

                                      if (isLoadingBundle)
                                        const Padding(
                                          padding: EdgeInsets.symmetric(vertical: 28),
                                          child: Center(child: CupertinoActivityIndicator()),
                                        )
                                      else if (activeTab == 0)
                                        ...buildTafsirTab(
                                          ctx: ctx,
                                          bundle: bundle ??
                                              const AyahScholarlyBundle(),
                                          isDark: isDark,
                                          primary: primary,
                                          goldAccent: goldAccent,
                                          showTrans: showTrans,
                                          surahNumber: surahNumber,
                                          ayahNumber: currentAyah,
                                          onJumpToAyah: onJumpToAyah,
                                          onOpenIrabTab: () => selectTab(4),
                                          onToggleTrans: (val) {
                                            setSheetState(
                                              () => showTrans = val,
                                            );
                                            onShowTranslationChanged(val);
                                          },
                                        )
                                      else if (activeTab == 1)
                                        ...buildTadabburTab(
                                          ctx: ctx,
                                          bundle: bundle ??
                                              const AyahScholarlyBundle(),
                                          isDark: isDark,
                                          primary: primary,
                                          goldAccent: goldAccent,
                                        )
                                      else if (activeTab == 2)
                                        ...buildAsbabAndHadithTab(
                                          ctx: ctx,
                                          bundle: bundle ??
                                              const AyahScholarlyBundle(),
                                          isDark: isDark,
                                          primary: primary,
                                          goldAccent: goldAccent,
                                        )
                                      else if (activeTab == 3)
                                        ...buildTajweedTab(
                                          ctx: ctx,
                                          ayahRules: ayahRules,
                                          expandedRule: expandedRule,
                                          isDark: isDark,
                                          primary: primary,
                                          onSelectRule: (r) => setSheetState(
                                            () => expandedRule =
                                                expandedRule == r ? null : r,
                                          ),
                                        )
                                      else
                                        AyahIrabTab(
                                          surah: surahNumber,
                                          ayah: currentAyah,
                                          isDark: isDark,
                                          primary: primary,
                                          onOpenFullAyahSheet: () => selectTab(0),
                                          onJumpToAyah: onJumpToAyah,
                                        ),
                                    ],
                                  ),
                                ),
                                AyahBottomStepperBar(
                                  surahNumber: surahNumber,
                                  ayahNumber: currentAyah,
                                  totalAyahs: totalAyahsInSurah,
                                  isDark: isDark,
                                  primary: primary,
                                  onStepAyah: (nextAyah) {
                                    setSheetState(() {
                                      currentAyah = nextAyah;
                                      bundleFuture = loadBundleFor(nextAyah);
                                      ayahRules = loadTajweedFor(nextAyah);
                                      expandedRule = null;
                                    });
                                    if (scrollCtrl.hasClients) {
                                      scrollCtrl.jumpTo(0);
                                    }
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    },
  );
}

