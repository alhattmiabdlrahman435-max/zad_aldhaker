import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show totalPagesCount;
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../services/quran_review_controller.dart';
import '../../services/quran_tajweed_error_explainer.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Compact floating capsule shown when Auto-Scroll / Auto-Page-Turn is active.
class MushafAutoScrollPill extends StatelessWidget {
  final MushafPaperTheme paper;
  final int currentPage;
  final int speedLevel; // 1 = slow, 2 = medium, 3 = fast
  final ValueListenable<int>? remainingSeconds;
  final VoidCallback onCycleSpeed;
  final VoidCallback onStop;

  const MushafAutoScrollPill({
    super.key,
    required this.paper,
    required this.currentPage,
    required this.speedLevel,
    this.remainingSeconds,
    required this.onCycleSpeed,
    required this.onStop,
  });

  int get _secondsPerPage => switch (speedLevel) {
    1 => 45,
    3 => 12,
    _ => 25,
  };

  String get _speedLabel => switch (speedLevel) {
    1 => 'بطيء',
    3 => 'سريع',
    _ => 'متوسط',
  };

  @override
  Widget build(BuildContext context) {
    final remainingPages = (totalPagesCount - currentPage).clamp(0, 604);
    final remainingMinutes = ((remainingPages * _secondsPerPage) / 60)
        .ceil()
        .clamp(1, 999);

    return Material(
      color: paper.bannerBgColor.withValues(alpha: 0.94),
      elevation: 4,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.play_arrow_solid,
              size: 13,
              color: AppColors.primary,
            ),
            const SizedBox(width: 5),
            if (remainingSeconds != null)
              ValueListenableBuilder<int>(
                valueListenable: remainingSeconds!,
                builder: (_, sec, _) => Text(
                  'تقليب تلقائي • ${toArabicIndicDigits(sec)} ث',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: paper.inkColor,
                  ),
                ),
              )
            else
              Text(
                'التحرك التلقائي • ~${toArabicIndicDigits(remainingMinutes)} د متبقية',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: paper.inkColor,
                ),
              ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onCycleSpeed,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _speedLabel,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onStop,
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Icons.close_rounded, size: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unified bottom Review & Voice Tasmee Bar displayed inside the `Column` layout.

/// Modal explanation sheet for a recitation/Tajweed mistake.
void showMushafMistakeExplanationSheet({
  required BuildContext context,
  required QuranRecitationMistake mistake,
  required VoidCallback onListenCorrectWord,
}) {
  final diagnosis = QuranTajweedErrorExplainer.explain(mistake);
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.exclamationmark_triangle_fill,
                      color: Colors.redAccent,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        diagnosis.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  diagnosis.explanation,
                  style: const TextStyle(fontSize: 13.5, height: 1.55),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'طريقة التصحيح: ${diagnosis.correctionTip}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    onListenCorrectWord();
                  },
                  icon: const Icon(CupertinoIcons.speaker_2_fill, size: 17),
                  label: const Text('سماع النطق الصحيح للكلمة'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
