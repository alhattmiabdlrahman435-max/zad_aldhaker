import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../../services/quran_riwayah_tasmee_controller.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Compact bottom bar for Riwayah-aware Tasmee, Memorization Masking, Word
/// Peek, Prev/Next Ayah navigation, and color-coded live Word Tracking Ribbon.
class MushafRiwayahTasmeeBar extends StatelessWidget {
  final RiwayahMushafMeta meta;
  final MushafPaperTheme paper;
  final QuranRiwayahTasmeeController tasmee;
  final VoidCallback onToggleMic;
  final VoidCallback onFinishAndSave;

  const MushafRiwayahTasmeeBar({
    super.key,
    required this.meta,
    required this.paper,
    required this.tasmee,
    required this.onToggleMic,
    required this.onFinishAndSave,
  });

  @override
  Widget build(BuildContext context) {
    final bg = paper.isDark ? const Color(0xFF1F2B26) : Colors.white;
    final feedback = tasmee.lastFeedback;
    Color feedbackColor = paper.accentColor;
    if (feedback?.status == RiwayahEvalStatus.genuineMistake) {
      feedbackColor = Colors.redAccent;
    } else if (feedback?.status == RiwayahEvalStatus.skipped ||
        feedback?.status == RiwayahEvalStatus.uncertain ||
        tasmee.longPauseDetected) {
      feedbackColor = Colors.amber.shade700;
    } else if (feedback?.status == RiwayahEvalStatus.matched) {
      feedbackColor = AppColors.primary;
    }

    return Material(
      elevation: 8,
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tasmee.hideAyahs
                            ? 'تسميع ومراجعة (${meta.rawiNameAr})'
                            : 'تتبع صوتي للكلمات (${meta.rawiNameAr})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: paper.inkColor,
                        ),
                      ),
                      Text(
                        'مكشوفة ${toArabicIndicDigits(tasmee.revealedCount)}/${toArabicIndicDigits(tasmee.totalPageAyahs)} • أخطاء ${toArabicIndicDigits(tasmee.mistakesCount)} • تجاوز ${toArabicIndicDigits(tasmee.skippedWordsCount)} • تكرار ${toArabicIndicDigits(tasmee.repeatedWordsCount)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: paper.inkColor.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onFinishAndSave,
                  child: const Text(
                    'حفظ وإنهاء',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            if (feedback != null || tasmee.statusMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 3, bottom: 4),
                child: Text(
                  tasmee.longPauseDetected
                      ? (tasmee.statusMessage ?? '')
                      : (feedback?.messageAr ?? tasmee.statusMessage!),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: feedbackColor,
                  ),
                ),
              ),
            if (!tasmee.hideAyahs && tasmee.activeAyahWords.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < tasmee.activeAyahWords.length; i++)
                        _WordTokenChip(
                          word: tasmee.activeAyahWords[i],
                          fontFamily: meta.fontFamily,
                          paper: paper,
                          isCurrent: i == tasmee.cursorWordIndex,
                          isMatched: i < tasmee.cursorWordIndex &&
                              !tasmee.skippedIndicesInAyah.contains(i),
                          isSkipped: tasmee.skippedIndicesInAyah.contains(i),
                          isMistaken: tasmee.mistakenIndicesInAyah.contains(i),
                        ),
                    ],
                  ),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: tasmee.isListening
                          ? Colors.redAccent
                          : AppColors.primary,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onToggleMic,
                    icon: Icon(
                      tasmee.isListening
                          ? CupertinoIcons.stop_fill
                          : CupertinoIcons.mic_fill,
                      size: 14,
                    ),
                    label: Text(
                      tasmee.isListening ? 'إيقاف' : 'بدء التسميع',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 5),
                  ChoiceChip(
                    label: Text(
                      tasmee.hideAyahs ? 'إخفاء: مفعل' : 'تتبع كلمات',
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: tasmee.hideAyahs,
                    onSelected: (v) => tasmee.setHideAyahs(v),
                  ),
                  if (tasmee.hideAyahs) ...[
                    const SizedBox(width: 5),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: tasmee.peekNextWord,
                      child: const Text('كشف كلمة', style: TextStyle(fontSize: 11)),
                    ),
                    const SizedBox(width: 4),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: tasmee.peekNextAyah,
                      child: const Text('كشف آية', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'الآية السابقة',
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        tasmee.cursorAyahIndex > 0 ? tasmee.previousAyah : null,
                    icon: const Icon(CupertinoIcons.chevron_right_circle, size: 19),
                  ),
                  IconButton(
                    tooltip: 'الآية التالية',
                    visualDensity: VisualDensity.compact,
                    onPressed: tasmee.cursorAyahIndex + 1 < tasmee.totalPageAyahs
                        ? tasmee.nextAyah
                        : null,
                    icon: const Icon(CupertinoIcons.chevron_left_circle, size: 19),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WordTokenChip extends StatelessWidget {
  final String word;
  final String fontFamily;
  final MushafPaperTheme paper;
  final bool isCurrent;
  final bool isMatched;
  final bool isSkipped;
  final bool isMistaken;

  const _WordTokenChip({
    required this.word,
    required this.fontFamily,
    required this.paper,
    required this.isCurrent,
    required this.isMatched,
    required this.isSkipped,
    required this.isMistaken,
  });

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.transparent;
    Color? border;
    if (isMistaken) {
      bg = Colors.redAccent.withValues(alpha: 0.18);
      border = Colors.redAccent;
    } else if (isSkipped) {
      bg = Colors.amber.withValues(alpha: 0.22);
      border = Colors.amber.shade700;
    } else if (isCurrent) {
      bg = AppColors.accent.withValues(alpha: 0.24);
      border = AppColors.accent;
    } else if (isMatched) {
      bg = AppColors.primary.withValues(alpha: 0.16);
    }

    return Container(
      margin: const EdgeInsets.only(left: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: border != null ? Border.all(color: border) : null,
      ),
      child: Text(
        word,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          color: paper.inkColor,
          fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
    );
  }
}
