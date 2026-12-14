import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../ramadan/widgets/ramadan_share_cards.dart';
import '../../theme/app_colors.dart';
import '../models/quran_models.dart';
import '../models/quran_surah_metadata.dart';
import '../services/quran_audio_service.dart';
import '../services/quran_tafsir_service.dart';

/// Converts Western digits to Arabic-Indic numerals (`٠١٢٣٤٥٦٧٨٩`).
String toArabicIndicDigits(int number) {
  const map = {
    '0': '٠',
    '1': '١',
    '2': '٢',
    '3': '٣',
    '4': '٤',
    '5': '٥',
    '6': '٦',
    '7': '٧',
    '8': '٨',
    '9': '٩',
  };
  return number.toString().split('').map((c) => map[c] ?? c).join();
}

/// Decorative Sana'a Islamic Heritage Surah header designed to fit safely inside
/// both bounded `QuranPageView` header slots and unbounded `QuranSurahListView` headers.
class SanaaSurahHeaderBanner extends StatelessWidget {
  final int surahNumber;
  final MushafPaperTheme paperTheme;
  final VoidCallback? onInfoTap;

  const SanaaSurahHeaderBanner({
    super.key,
    required this.surahNumber,
    required this.paperTheme,
    this.onInfoTap,
  });

  @override
  Widget build(BuildContext context) {
    final isMakkah = QuranSurahMetadata.isMakkah(surahNumber);
    final ayahCount = getVerseCount(surahNumber);
    final placeLabel = isMakkah ? 'مكية' : 'مدنية';
    final countLabel =
        '${toArabicIndicDigits(ayahCount)} ${QuranSurahMetadata.ayahUnit(ayahCount)}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBoundedH = constraints.hasBoundedHeight;
        final double height = hasBoundedH
            ? constraints.maxHeight.clamp(28.0, 62.0)
            : 54.0;
        final double vPad = hasBoundedH && height < 40 ? 2.0 : 4.0;

        return Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: vPad),
          alignment: Alignment.center,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: paperTheme.bannerBgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: paperTheme.borderColor.withValues(alpha: 0.78),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: paperTheme.borderColor.withValues(alpha: 0.12),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                /// Inner hairline frame
                Positioned.fill(
                  top: 2.5,
                  bottom: 2.5,
                  left: 2.5,
                  right: 2.5,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: paperTheme.accentColor.withValues(alpha: 0.25),
                          width: 0.6,
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    _MiniMetaTag(
                      text: placeLabel,
                      color: paperTheme.accentColor,
                      textColor: paperTheme.inkColor,
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: onInfoTap,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome,
                                  size: 11,
                                  color: paperTheme.borderColor.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'سورة ${QuranSurahMetadata.nameAr(surahNumber)}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: (height * 0.40).clamp(13.0, 20.0),
                                    fontWeight: FontWeight.w800,
                                    color: paperTheme.inkColor,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.auto_awesome,
                                  size: 11,
                                  color: paperTheme.borderColor.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    _MiniMetaTag(
                      text: countLabel,
                      color: paperTheme.accentColor,
                      textColor: paperTheme.inkColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniMetaTag extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;

  const _MiniMetaTag({
    required this.text,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 9.5,
            fontWeight: FontWeight.bold,
            color: textColor.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }
}

/// Calligraphic Basmallah banner adapted to the active Mushaf paper theme.
class SanaaBasmallahBanner extends StatelessWidget {
  final int surahNumber;
  final MushafPaperTheme paperTheme;

  const SanaaBasmallahBanner({
    super.key,
    required this.surahNumber,
    required this.paperTheme,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            surahNumber == 97 || surahNumber == 95 ? '齃𧻓𥳐龎' : '齃𧻓𥳐𥉉',
            style: QuranTextStyles.basmallahStyle(
              fontSize: 21,
              color: paperTheme.inkColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Displays rich Surah metadata & classical virtues/exegesis notes
/// (from Al-Shawkani's Fath al-Qadir & Al-Suyuti's Al-Itqan).
Future<void> showSurahInfoSheet(BuildContext context, int surahNumber) async {
  final entry = surah[surahNumber - 1] as Map<String, dynamic>;
  final nameAr = QuranSurahMetadata.nameAr(surahNumber);
  final place = QuranSurahMetadata.revelationLabel(surahNumber);
  final rawCount = entry['aya'];
  final countInt = rawCount is int
      ? rawCount
      : int.tryParse(rawCount?.toString() ?? '') ?? getVerseCount(surahNumber);
  final countLabel =
      '${toArabicIndicDigits(countInt)} ${QuranSurahMetadata.ayahUnit(countInt)}';
  final startPage = getPageNumber(surahNumber, 1);
  final info = entry['surahInfo']?.toString() ?? '';
  final infoSource = entry['surahInfoFromBook']?.toString() ?? '';
  final namesInfo = entry['surahNames']?.toString() ?? '';
  final namesSource = entry['surahNamesFromBook']?.toString() ?? '';

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
      return DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollCtrl) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx).cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'سورة $nameAr',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                '$place • $countLabel • تبدأ في صفحة ${toArabicIndicDigits(startPage)}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: goldAccent,
                                  fontWeight: FontWeight.bold,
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
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(18),
                      children: [
                        if (info.isNotEmpty) ...[
                          Text(
                            'التعريف بالسورة وفضلها',
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkGold : AppColors.primary,
                            ),
                          ),
                          if (infoSource.isNotEmpty)
                            Text(
                              infoSource,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          const SizedBox(height: 10),
                          SelectableText(
                            info,
                            style: const TextStyle(fontSize: 17, height: 1.9),
                          ),
                          const SizedBox(height: 20),
                        ],
                        if (namesInfo.isNotEmpty) ...[
                          Text(
                            'أسماء السورة',
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkGold : AppColors.primary,
                            ),
                          ),
                          if (namesSource.isNotEmpty)
                            Text(
                              namesSource,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          const SizedBox(height: 10),
                          SelectableText(
                            namesInfo,
                            style: const TextStyle(fontSize: 17, height: 1.9),
                          ),
                        ],
                      ],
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
}

/// Interactive Ayah Scholarly Sheet showing:
/// - Tafsir Al-Sa'di (تيسير الكريم الرحمن) & Tafsir Al-Muyassar + English translation
/// - Al-Quran Tadabbur wa 'Amal (الوقفات التدبرية، التوجيهات، العمل بالآيات، معاني الكلمات)
/// - Verified Asbab al-Nuzul & Prophetic Hadiths with explicit sources
/// - Interactive Tajweed breakdown, Bookmark, Copy, Share, and Khatma sync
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
}) async {
  final surahNameAr = QuranSurahMetadata.nameAr(surahNumber);
  final pageNum = getPageNumber(surahNumber, ayahNumber);
  final juzNum = getJuzNumber(surahNumber, ayahNumber);
  final hizbText = getCurrentHizbTextForPage(pageNum, isArabic: true);
  final isSajda = QuranTafsirService.isSajda(surahNumber, ayahNumber);

  final uthmaniText = getVerse(surahNumber, ayahNumber, verseEndSymbol: false);
  final shareCleanText =
      QuranTafsirService.getArabicAyahText(surahNumber, ayahNumber) ??
          uthmaniText;
  final initialBundle =
      QuranTafsirService.getCachedBundleIfLoaded(surahNumber, ayahNumber);
  final bundleFuture = initialBundle != null
      ? Future<AyahScholarlyBundle>.value(initialBundle)
      : QuranTafsirService.getScholarlyBundle(surahNumber, ayahNumber);

  List<TajweedLetterRule> ayahRules = const [];
  try {
    final perWord = getAyahTajweedRules(
      surahNumber,
      ayahNumber,
      includeNaturalMadd: false,
      includeTafkhim: true,
    );
    ayahRules = perWord.expand((w) => w).toList();
  } catch (_) {}

  bool bookmarked = isBookmarked;
  bool showTrans = initialShowTranslation;
  int activeTab = 0; // 0: التفسير, 1: تدبر وعمل, 2: النزول والحديث, 3: التجويد
  TajweedRule? expandedRule;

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
                                        'سورة $surahNameAr — الآية ${toArabicIndicDigits(ayahNumber)}',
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
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(ctx).cardColor,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: (isDark
                                                ? AppColors.darkBorder
                                                : AppColors.border)
                                            .withValues(alpha: 0.45),
                                        width: 0.6,
                                      ),
                                    ),
                                  ),
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        _SheetTabPill(
                                          label: 'التفسير',
                                          icon: CupertinoIcons.book_fill,
                                          selected: activeTab == 0,
                                          primary: primary,
                                          onTap: () => selectTab(0),
                                        ),
                                        const SizedBox(width: 8),
                                        _SheetTabPill(
                                          label: 'تدبر وعمل',
                                          icon: CupertinoIcons.lightbulb_fill,
                                          selected: activeTab == 1,
                                          primary: primary,
                                          onTap: () => selectTab(1),
                                        ),
                                        const SizedBox(width: 8),
                                        _SheetTabPill(
                                          label: hadithOrAsbabCount > 0
                                              ? 'النزول والحديث (${toArabicIndicDigits(hadithOrAsbabCount)})'
                                              : 'النزول والحديث',
                                          icon: CupertinoIcons.text_quote,
                                          selected: activeTab == 2,
                                          primary: primary,
                                          onTap: () => selectTab(2),
                                        ),
                                        const SizedBox(width: 8),
                                        _SheetTabPill(
                                          label: ayahRules.isNotEmpty
                                              ? 'التجويد (${toArabicIndicDigits(ayahRules.length)})'
                                              : 'التجويد',
                                          icon: CupertinoIcons.color_filter,
                                          selected: activeTab == 3,
                                          primary: primary,
                                          onTap: () => selectTab(3),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: ListView(
                                    controller: scrollCtrl,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      16,
                                      24,
                                    ),
                                    children: [
                                      /// Ayah Text Box
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppColors.darkBackground
                                              : const Color(0xFFFBF6E8),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: goldAccent.withValues(
                                              alpha: 0.45,
                                            ),
                                            width: 0.9,
                                          ),
                                        ),
                                        child: Text(
                                          '$shareCleanText ${getVerseEndSymbol(ayahNumber)}',
                                          textAlign: TextAlign.center,
                                          textDirection: TextDirection.rtl,
                                          style:
                                              QuranTextStyles.tajweedHafsStyle(
                                            fontSize: 22,
                                            height: 1.9,
                                            color: isDark
                                                ? AppColors.darkTextPrimary
                                                : const Color(0xFF1E170F),
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 12),

                                      /// Quick Action Buttons Strip
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (onPlayAyah != null)
                                            _ActionPillButton(
                                              icon: CupertinoIcons.speaker_2_fill,
                                              label: 'استماع للآية',
                                              active: true,
                                              activeColor: primary,
                                              onTap: () {
                                                Navigator.pop(ctx);
                                                onPlayAyah();
                                              },
                                            ),
                                          _ActionPillButton(
                                            icon: bookmarked
                                                ? CupertinoIcons.bookmark_fill
                                                : CupertinoIcons.bookmark,
                                            label: bookmarked
                                                ? 'محفوظة في العلامات'
                                                : 'حفظ علامة',
                                            active: bookmarked,
                                            activeColor: goldAccent,
                                            onTap: () async {
                                              await onToggleBookmark(
                                                QuranBookmark(
                                                  surahNumber: surahNumber,
                                                  ayahNumber: ayahNumber,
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
                                          _ActionPillButton(
                                            icon: CupertinoIcons.doc_on_doc,
                                            label: 'نسخ الآية',
                                            activeColor: primary,
                                            onTap: () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                  text:
                                                      '﴿$shareCleanText﴾\n[سورة $surahNameAr: $ayahNumber]',
                                                ),
                                              );
                                              ScaffoldMessenger.of(ctx)
                                                  .clearSnackBars();
                                              ScaffoldMessenger.of(ctx)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'تم نسخ الآية الكريمة',
                                                  ),
                                                  duration:
                                                      Duration(seconds: 2),
                                                ),
                                              );
                                            },
                                          ),
                                          _ActionPillButton(
                                            icon: CupertinoIcons.share,
                                            label: 'مشاركة كبطاقة',
                                            activeColor: primary,
                                            onTap: () {
                                              Navigator.pop(ctx);
                                              showShareCardPreviewSheet(
                                                context: context,
                                                title: 'مشاركة آية كريمة',
                                                fileName:
                                                    'ayah_${surahNumber}_$ayahNumber',
                                                shareMessage:
                                                    '﴿$shareCleanText﴾ [سورة $surahNameAr: $ayahNumber]',
                                                cardContent: SanaaShareCardFrame(
                                                  badge:
                                                      'القرآن الكريم • سورة $surahNameAr',
                                                  headline: 'الآية $ayahNumber',
                                                  body: '﴿ $shareCleanText ﴾',
                                                  footer:
                                                      'سورة $surahNameAr • الجزء $juzNum • صفحة $pageNum',
                                                ),
                                              );
                                            },
                                          ),
                                          if (onSyncKhatma != null)
                                            _ActionPillButton(
                                              icon:
                                                  CupertinoIcons.checkmark_seal,
                                              label:
                                                  'تحديث الختمة (ص $pageNum)',
                                              activeColor: AppColors.success,
                                              onTap: () async {
                                                await onSyncKhatma(pageNum);
                                                if (ctx.mounted) {
                                                  Navigator.pop(ctx);
                                                }
                                              },
                                            ),
                                        ],
                                      ),

                                      const SizedBox(height: 14),

                                      if (isLoadingBundle)
                                        const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: 28,
                                          ),
                                          child: Center(
                                            child:
                                                CupertinoActivityIndicator(),
                                          ),
                                        )
                                      else if (activeTab == 0)
                                        ..._buildTafsirTab(
                                          ctx: ctx,
                                          bundle: bundle ??
                                              const AyahScholarlyBundle(),
                                          isDark: isDark,
                                          primary: primary,
                                          goldAccent: goldAccent,
                                          showTrans: showTrans,
                                          onToggleTrans: (val) {
                                            setSheetState(
                                              () => showTrans = val,
                                            );
                                            onShowTranslationChanged(val);
                                          },
                                        )
                                      else if (activeTab == 1)
                                        ..._buildTadabburTab(
                                          ctx: ctx,
                                          bundle: bundle ??
                                              const AyahScholarlyBundle(),
                                          isDark: isDark,
                                          primary: primary,
                                          goldAccent: goldAccent,
                                        )
                                      else if (activeTab == 2)
                                        ..._buildAsbabAndHadithTab(
                                          ctx: ctx,
                                          bundle: bundle ??
                                              const AyahScholarlyBundle(),
                                          isDark: isDark,
                                          primary: primary,
                                          goldAccent: goldAccent,
                                        )
                                      else
                                        ..._buildTajweedTab(
                                          ctx: ctx,
                                          ayahRules: ayahRules,
                                          expandedRule: expandedRule,
                                          isDark: isDark,
                                          primary: primary,
                                          onSelectRule: (r) => setSheetState(
                                            () => expandedRule =
                                                expandedRule == r ? null : r,
                                          ),
                                        ),
                                    ],
                                  ),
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

List<Widget> _buildTafsirTab({
  required BuildContext ctx,
  required AyahScholarlyBundle bundle,
  required bool isDark,
  required Color primary,
  required Color goldAccent,
  required bool showTrans,
  required ValueChanged<bool> onToggleTrans,
}) {
  return [
    if (bundle.tafsirSaadi != null) ...[
      _ScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.book_solid,
        title: 'تفسير السعدي',
        sourceLabel: 'تيسير الكريم الرحمن في تفسير كلام المنان — الشيخ السعدي',
        accentColor: primary,
        isDark: isDark,
        note: bundle.saadiGroupedNote,
        body: bundle.tafsirSaadi!,
      ),
      const SizedBox(height: 12),
    ],
    if (bundle.tafsirMuyassar != null) ...[
      _ScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.book,
        title: 'التفسير الميسّر',
        sourceLabel: 'مجمع الملك فهد لطباعة المصحف الشريف',
        accentColor: goldAccent,
        isDark: isDark,
        body: bundle.tafsirMuyassar!,
      ),
      const SizedBox(height: 12),
    ],
    if (bundle.englishTranslation != null)
      Container(
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 0.7,
          ),
        ),
        child: Column(
          children: [
            SwitchListTile.adaptive(
              dense: true,
              title: const Text(
                'الترجمة الإنجليزية (Saheeh International)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              value: showTrans,
              activeTrackColor: AppColors.primary,
              onChanged: onToggleTrans,
            ),
            if (showTrans)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    bundle.englishTranslation!,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
  ];
}

List<Widget> _buildTadabburTab({
  required BuildContext ctx,
  required AyahScholarlyBundle bundle,
  required bool isDark,
  required Color primary,
  required Color goldAccent,
}) {
  final tadabbur = bundle.tadabbur;
  if (tadabbur == null || tadabbur.isEmpty) {
    return [
      _EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text: 'لا تتوفر بيانات تدبر إضافية لهذه الآية حالياً.',
      ),
    ];
  }

  return [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: isDark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.checkmark_shield_fill, size: 16, color: primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'المصدر: كتاب «القرآن تدبر وعمل» — مركز المنهاج للإشراف والتدريب التربوي',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
          ),
        ],
      ),
    ),
    if (tadabbur.stops.isNotEmpty) ...[
      const SizedBox(height: 12),
      _BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.sparkles,
        title: 'الوقفات التدبرية',
        accentColor: primary,
        isDark: isDark,
        items: tadabbur.stops,
      ),
    ],
    if (tadabbur.directives.isNotEmpty) ...[
      const SizedBox(height: 12),
      _BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.compass_fill,
        title: 'ما نتعلمه والتوجيهات',
        accentColor: goldAccent,
        isDark: isDark,
        items: tadabbur.directives,
      ),
    ],
    if (tadabbur.actions.isNotEmpty) ...[
      const SizedBox(height: 12),
      _BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.checkmark_alt_circle_fill,
        title: 'العمل بالآيات',
        accentColor: AppColors.success,
        isDark: isDark,
        items: tadabbur.actions,
      ),
    ],
    if (tadabbur.wordMeanings.isNotEmpty) ...[
      const SizedBox(height: 12),
      _BulletScholarCard(
        ctx: ctx,
        icon: CupertinoIcons.textformat_abc,
        title: 'معاني الكلمات',
        accentColor: AppColors.heritageBrown,
        isDark: isDark,
        items: tadabbur.wordMeanings,
      ),
    ],
  ];
}

List<Widget> _buildAsbabAndHadithTab({
  required BuildContext ctx,
  required AyahScholarlyBundle bundle,
  required bool isDark,
  required Color primary,
  required Color goldAccent,
}) {
  return [
    _SectionBannerHeader(
      icon: CupertinoIcons.time_solid,
      title: 'سبب النزول',
      subtitle: 'صحيح أسباب النزول (دراسة حديثية) — إبراهيم محمد العلي',
      color: goldAccent,
      isDark: isDark,
    ),
    const SizedBox(height: 8),
    if (bundle.asbabAlNuzul.isEmpty)
      _EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text:
            'لم يثبت لهذه الآية سبب نزول خاص مسند في كتب الصحيح، والآية نازلة ابتداءً لبيان الهداية والأحكام العامة.',
      )
    else
      ...bundle.asbabAlNuzul.map(
        (reason) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _ScholarCard(
            ctx: ctx,
            icon: CupertinoIcons.doc_text_fill,
            title: 'رواية سبب النزول',
            sourceLabel: 'صحيح أسباب النزول — إبراهيم محمد العلي',
            accentColor: goldAccent,
            isDark: isDark,
            body: reason,
          ),
        ),
      ),
    const SizedBox(height: 14),
    _SectionBannerHeader(
      icon: CupertinoIcons.quote_bubble_fill,
      title: 'أحاديث نبوية مرتبطة بالآية',
      subtitle: 'تفسير الحافظ ابن كثير ومجموعة القرآن والسنة (الصحيحان والسنن)',
      color: primary,
      isDark: isDark,
    ),
    const SizedBox(height: 8),
    if (bundle.hadiths.isEmpty)
      _EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text:
            'لم يُذكر حديث مرفوع خاص بهذه الآية بعينها في المصادر المدمجة؛ يمكنك مراجعة «تفسير السعدي» و«تدبر وعمل» لاستخلاص الهدايات والأعمال المرتبطة بها.',
      )
    else
      ...bundle.hadiths.map(
        (h) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _ScholarCard(
            ctx: ctx,
            icon: CupertinoIcons.chat_bubble_text_fill,
            title: 'حديث شريف',
            sourceLabel: h.source,
            accentColor: primary,
            isDark: isDark,
            body: h.text,
          ),
        ),
      ),
  ];
}

List<Widget> _buildTajweedTab({
  required BuildContext ctx,
  required List<TajweedLetterRule> ayahRules,
  required TajweedRule? expandedRule,
  required bool isDark,
  required Color primary,
  required ValueChanged<TajweedRule> onSelectRule,
}) {
  if (ayahRules.isEmpty) {
    return [
      _EmptyScholarNotice(
        ctx: ctx,
        isDark: isDark,
        text: 'لا توجد أحكام تجويد فرعية مسجلة لهذه الآية.',
      ),
    ];
  }

  return [
    Text(
      'أحكام التجويد في الآية (${toArabicIndicDigits(ayahRules.length)} مواضع)',
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: primary,
      ),
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 6,
      runSpacing: 6,
      children: ayahRules.map((lr) {
        final c =
            isDark ? MushafColors.dark.tajweedColor(lr.rule) : lr.rule.color;
        final isSel = expandedRule == lr.rule;
        return GestureDetector(
          onTap: () => onSelectRule(lr.rule),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: c.withValues(alpha: isSel ? 0.24 : 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: c.withValues(alpha: isSel ? 0.9 : 0.45),
                width: isSel ? 1.2 : 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
                Text(
                  '${lr.letter} • ${lr.rule.label}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    ),
    if (expandedRule != null) ...[
      const SizedBox(height: 10),
      _TajweedRuleCard(rule: expandedRule, isDark: isDark),
    ],
  ];
}

class _SheetTabPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color primary;
  final VoidCallback onTap;

  const _SheetTabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? primary
          : (isDark
              ? AppColors.darkBackground
              : AppColors.accent.withValues(alpha: 0.12)),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? primary
                  : AppColors.accent.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected
                    ? (isDark ? AppColors.darkBackground : Colors.white)
                    : primary,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected
                      ? (isDark ? AppColors.darkBackground : Colors.white)
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScholarCard extends StatelessWidget {
  final BuildContext ctx;
  final IconData icon;
  final String title;
  final String sourceLabel;
  final Color accentColor;
  final bool isDark;
  final String? note;
  final String body;

  const _ScholarCard({
    required this.ctx,
    required this.icon,
    required this.title,
    required this.sourceLabel,
    required this.accentColor,
    required this.isDark,
    this.note,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(ctx).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.85,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            sourceLabel,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                note!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ),
          ],
          const SizedBox(height: 9),
          SelectableText(
            body,
            style: const TextStyle(fontSize: 16.5, height: 1.9),
          ),
        ],
      ),
    );
  }
}

class _BulletScholarCard extends StatelessWidget {
  final BuildContext ctx;
  final IconData icon;
  final String title;
  final Color accentColor;
  final bool isDark;
  final List<String> items;

  const _BulletScholarCard({
    required this.ctx,
    required this.icon,
    required this.title,
    required this.accentColor,
    required this.isDark,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(ctx).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.85,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accentColor),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...items.map(
            (item) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkBackground
                    : accentColor.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.18),
                ),
              ),
              child: SelectableText(
                item,
                style: const TextStyle(fontSize: 16, height: 1.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionBannerHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool isDark;

  const _SectionBannerHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyScholarNotice extends StatelessWidget {
  final BuildContext ctx;
  final bool isDark;
  final String text;

  const _EmptyScholarNotice({
    required this.ctx,
    required this.isDark,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (isDark ? AppColors.darkBorder : AppColors.border)
              .withValues(alpha: 0.7),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          height: 1.8,
          color:
              isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
        ),
      ),
    );
  }
}

/// Interactive Word Card shown when tapping any word in the Mushaf:
/// - Spoken word pronunciation (`QuranAudioService.playWord`)
/// - Full ayah recitation trigger
/// - Vocabulary meanings on this ayah (from *Al-Quran Tadabbur wa 'Amal*)
/// - Letter-by-letter Tajweed rules
Future<void> showWordTajweedSheet({
  required BuildContext context,
  required int surahNumber,
  required int ayahNumber,
  required int wordIndex,
  required String wordText,
  required VoidCallback onOpenFullAyahSheet,
  bool isTajweed = true,
  VoidCallback? onPlayAyah,
}) async {
  final displayWord = QuranWordTokenHelper.readableWordAt(
    surahNumber,
    ayahNumber,
    wordIndex,
    isTajweed: isTajweed,
    fallbackText: wordText,
  );

  // Align Tajweed rule index even when tapped from QCF glyph mode on a `۞` verse.
  int tajweedIdx = wordIndex;
  if (!isTajweed) {
    final uthmaniChunks =
        QuranWordTokenHelper.getReadableUthmaniWords(surahNumber, ayahNumber);
    final matchIdx = uthmaniChunks.indexOf(displayWord);
    if (matchIdx >= 0) tajweedIdx = matchIdx;
  }

  List<TajweedLetterRule> wordRules = const [];
  try {
    wordRules = getWordTajweedRules(
      surahNumber,
      ayahNumber,
      tajweedIdx,
      includeNaturalMadd: true,
      includeTafkhim: true,
    );
  } catch (_) {}

  final wordMeanings =
      QuranTafsirService.getTadabbur(surahNumber, ayahNumber)?.wordMeanings ??
          const <String>[];
  final audio = QuranAudioService.instance;

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
      final primary = isDark ? AppColors.darkGold : AppColors.primary;

      return Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.76,
          ),
          decoration: BoxDecoration(
            color: Theme.of(ctx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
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
                            Text(
                              'سورة ${QuranSurahMetadata.nameAr(surahNumber)} • الآية ${toArabicIndicDigits(ayahNumber)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: goldAccent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ListenableBuilder(
                        listenable: audio,
                        builder: (ctx, _) {
                          final isThisWordSpeaking =
                              audio.speakingWord?.surah == surahNumber &&
                                  audio.speakingWord?.ayah == ayahNumber &&
                                  audio.speakingWord?.wordIndex == wordIndex;
                          return FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              audio.playWord(
                                surah: surahNumber,
                                ayah: ayahNumber,
                                wordIndex: wordIndex,
                                isTajweed: isTajweed,
                              );
                            },
                            icon: isThisWordSpeaking && audio.isWordLoading
                                ? const CupertinoActivityIndicator(
                                    color: Colors.white,
                                    radius: 7,
                                  )
                                : Icon(
                                    isThisWordSpeaking
                                        ? CupertinoIcons.speaker_3_fill
                                        : CupertinoIcons.speaker_2_fill,
                                    size: 16,
                                  ),
                            label: const Text(
                              'نطق الكلمة',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (onPlayAyah != null)
                        _ActionPillButton(
                          icon: CupertinoIcons.play_fill,
                          label: 'تلاوة الآية كاملة',
                          activeColor: primary,
                          onTap: () {
                            Navigator.pop(ctx);
                            onPlayAyah();
                          },
                        ),
                      _ActionPillButton(
                        icon: CupertinoIcons.book_fill,
                        label: 'تفسير الآية وعلومها',
                        activeColor: goldAccent,
                        onTap: () {
                          Navigator.pop(ctx);
                          onOpenFullAyahSheet();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        if (wordMeanings.isNotEmpty) ...[
                          Text(
                            'من معاني الكلمات في المقطع',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkBackground
                                  : const Color(0xFFFBF6E8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: goldAccent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: wordMeanings
                                  .take(4)
                                  .map(
                                    (m) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        '• $m',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.55,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          'أحكام التجويد في الكلمة',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (wordRules.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              'تُقرأ هذه الكلمة بالإظهار والأصل دون أحكام تجويد إضافية.',
                              style: TextStyle(fontSize: 13),
                            ),
                          )
                        else
                          ...wordRules.map(
                            (lr) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _TajweedRuleCard(
                                rule: lr.rule,
                                letterPrefix: lr.letter,
                                isDark: isDark,
                              ),
                            ),
                          ),
                      ],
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

/// Displays the full reference key of Tajweed colors & rules.
Future<void> showTajweedGuideSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollCtrl) {
          return Container(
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
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'دليل ألوان وأحكام التجويد',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.bold,
                            ),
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
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: TajweedRule.values.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) => _TajweedRuleCard(
                        rule: TajweedRule.values[i],
                        isDark: isDark,
                      ),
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
}

class _TajweedRuleCard extends StatelessWidget {
  final TajweedRule rule;
  final String? letterPrefix;
  final bool isDark;

  const _TajweedRuleCard({
    required this.rule,
    this.letterPrefix,
    required this.isDark,
  });

  String _ruleLabel() {
    if (rule == TajweedRule.lamShamsiyya) {
      return 'اللام الشمسية والقمرية';
    }
    return rule.label;
  }

  String _ruleAmount() {
    if (rule == TajweedRule.lamShamsiyya) {
      return 'تُدغَم وتُظهَر';
    }
    return rule.amount;
  }

  String _ruleDefinition() {
    if (rule == TajweedRule.lamShamsiyya) {
      return '• اللام الشمسية: لام «أل» لا تُنطق، وتُدغم في الحرف الذي بعدها فينطق مشدداً، وحروفها ١٤ حرفاً في أوائل كلمات بيت الناظم: (ط، ث، ص، ر، ت، ض، ذ، ن، د، س، ظ، ز، ش، ل).\n'
          '• اللام القمرية: لام «أل» تُظهر وتُنطق بوضوح، وحروفها ١٤ حرفاً مجموعة في عبارة «ابغِ حجَّك وخفْ عقيمَه»: (أ، ب، غ، ح، ج، ك، و، خ، ف، ع، ق، ي، م، هـ).';
    }
    return rule.definition;
  }

  @override
  Widget build(BuildContext context) {
    final c = isDark ? MushafColors.dark.tajweedColor(rule) : rule.color;
    final label = _ruleLabel();
    final amount = _ruleAmount();
    final definition = _ruleDefinition();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  letterPrefix != null ? '$letterPrefix  —  $label' : label,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: c,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  amount,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: c,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            definition,
            style: const TextStyle(fontSize: 12.5, height: 1.55),
          ),
          const SizedBox(height: 5),
          Text(
            '${rule.source}\n${rule.evidence}',
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  const _ActionPillButton({
    required this.icon,
    required this.label,
    this.active = false,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: active
          ? activeColor.withValues(alpha: 0.18)
          : (isDark ? AppColors.darkSurfaceVariant : AppColors.background),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? activeColor
                  : (isDark ? AppColors.darkBorder : AppColors.border),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: activeColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: active
                      ? activeColor
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
