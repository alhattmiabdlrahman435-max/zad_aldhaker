import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_audio_helpers.dart';
import 'sanaa_banners.dart' show toArabicIndicDigits;
import 'unified_word_card_sheet.dart';

/// Wahy-inspired interactive word-by-word Ayah box at the top of
/// `AyahDetailsSheet`: every Uthmani word is individually tappable to open
/// [showUnifiedWordCardSheet] (Morphology, I'rab, Syntax, Tajweed, Audio).
class AyahInteractiveWordBox extends StatelessWidget {
  final int surahNumber;
  final int ayahNumber;
  final String fallbackText;
  final bool isDark;
  final Color goldAccent;
  final VoidCallback onOpenFullAyahSheet;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;

  const AyahInteractiveWordBox({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.fallbackText,
    required this.isDark,
    required this.goldAccent,
    required this.onOpenFullAyahSheet,
    this.onJumpToAyah,
  });

  @override
  Widget build(BuildContext context) {
    final words =
        QuranWordTokenHelper.getReadableUthmaniWords(surahNumber, ayahNumber);
    final textColor =
        isDark ? AppColors.darkTextPrimary : const Color(0xFF1E170F);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        gradient: isDark
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFDF9EE), Color(0xFFF7EED8)],
              ),
        color: isDark ? AppColors.darkBackground : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: goldAccent.withValues(alpha: isDark ? 0.42 : 0.55),
          width: 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: goldAccent.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        children: [
          if (words.isEmpty)
            Text(
              '$fallbackText ${getVerseEndSymbol(ayahNumber)}',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: QuranTextStyles.tajweedHafsStyle(
                fontSize: 22,
                height: 1.75,
                color: textColor,
              ),
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              textDirection: TextDirection.rtl,
              spacing: 4,
              runSpacing: 2,
              children: [
                for (int i = 0; i < words.length; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showUnifiedWordCardSheet(
                      context: context,
                      surahNumber: surahNumber,
                      ayahNumber: ayahNumber,
                      wordIndex: i,
                      wordText: words[i],
                      isTajweed: true,
                      onOpenFullAyahSheet: onOpenFullAyahSheet,
                      onJumpToAyah: onJumpToAyah == null
                          ? null
                          : (p, s, a) {
                              Navigator.of(context).pop();
                              onJumpToAyah!(p, s, a);
                            },
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Text(
                        words[i],
                        style: QuranTextStyles.tajweedHafsStyle(
                          fontSize: 22,
                          height: 1.72,
                          color: textColor,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '﴿${toArabicIndicDigits(ayahNumber)}﴾',
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.72,
                      fontWeight: FontWeight.w800,
                      color: goldAccent,
                    ),
                  ),
                ),
              ],
            ),
          if (words.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'اضغط على أي كلمة لعرض الصرف والإعراب',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary)
                    .withValues(alpha: 0.8),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Wahy-inspired bottom navigation bar inside `AyahDetailsSheet` enabling
/// smooth Previous/Next Ayah stepping without closing the sheet.
class AyahBottomStepperBar extends StatelessWidget {
  final int surahNumber;
  final int ayahNumber;
  final int totalAyahs;
  final bool isDark;
  final Color primary;
  final ValueChanged<int> onStepAyah;

  const AyahBottomStepperBar({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
    required this.totalAyahs,
    required this.isDark,
    required this.primary,
    required this.onStepAyah,
  });

  @override
  Widget build(BuildContext context) {
    final canPrev = ayahNumber > 1;
    final canNext = ayahNumber < totalAyahs;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(
            color: (isDark ? AppColors.darkBorder : AppColors.border)
                .withValues(alpha: 0.5),
            width: 0.7,
          ),
        ),
      ),
      child: Row(
        children: [
          TextButton.icon(
            onPressed: canPrev ? () => onStepAyah(ayahNumber - 1) : null,
            icon: const Icon(CupertinoIcons.chevron_right, size: 15),
            label: const Text('السابقة', style: TextStyle(fontSize: 12.5)),
          ),
          Expanded(
            child: Text(
              'سورة ${QuranSurahMetadata.nameAr(surahNumber)} : ${toArabicIndicDigits(ayahNumber)}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: primary,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: canNext ? () => onStepAyah(ayahNumber + 1) : null,
            iconAlignment: IconAlignment.end,
            icon: const Icon(CupertinoIcons.chevron_left, size: 15),
            label: const Text('التالية', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
