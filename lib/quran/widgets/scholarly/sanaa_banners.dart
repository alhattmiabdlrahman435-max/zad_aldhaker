import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';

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
