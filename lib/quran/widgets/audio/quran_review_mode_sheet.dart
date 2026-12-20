import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';

Future<void> showQuranReviewModeSheet({
  required BuildContext context,
  required QuranReaderSettings settings,
  required ValueChanged<QuranReviewMode> onSelectMode,
  required ValueChanged<bool> onSelectHighAccuracyModel,
  required ValueChanged<bool> onSelectStrictHold,
  required VoidCallback onResetAndStartVoice,
  required VoidCallback onResetAndStartAudio,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      var useFull = settings.useHighAccuracyVoiceModel;
      var strict = settings.strictCorrectionHold;
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.90,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SafeArea(
            top: false,
            child: StatefulBuilder(
              builder: (ctx2, setSheetState) {
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        children: [
                          Icon(
                            CupertinoIcons.mic_circle_fill,
                            color: AppColors.accent,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'وضع المراجعة وتثبيت الحفظ',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'تُخفى كلمات الآيات مع بقاء مواضعها وأرقامها؛ وعندما تقرأ بصوتك أو تستمع تظهر تلقائياً.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...QuranReviewMode.values.map((mode) {
                        final selected = settings.reviewMode == mode;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4.5),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              onSelectMode(mode);
                              Navigator.pop(ctx);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6.5,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : (isDark
                                          ? const Color(0xFF212E29)
                                          : Colors.white),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.accent.withValues(alpha: 0.25),
                                  width: selected ? 1.8 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    selected
                                        ? CupertinoIcons.checkmark_circle_fill
                                        : CupertinoIcons.circle,
                                    color: selected
                                        ? AppColors.primary
                                        : AppColors.accent,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          mode.labelAr,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          mode.descriptionAr,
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
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 4),
                      _TwoWaySelectorCard(
                        title: 'أسلوب التعامل مع الأخطاء',
                        subtitle: strict
                            ? 'يتوقف عند الكلمة الحمراء، ويدقق الحركات والمدود والتجويد'
                            : 'يركّز على الأساسيات فقط (الكلمات والحركات الأساسية دون المدود والتجويد) ويكمل',
                        leftLabel: 'مراجعة سريعة',
                        rightLabel: 'توقف صارم',
                        isRightSelected: strict,
                        isDark: isDark,
                        onSelectRight: (val) {
                          setSheetState(() => strict = val);
                          onSelectStrictHold(val);
                        },
                      ),
                      const SizedBox(height: 6),
                      _TwoWaySelectorCard(
                        title: 'محرك التسميع الصوتي',
                        subtitle: useFull
                            ? 'نموذج الدقة العالية (68 MB) — أدق للحركات'
                            : 'النموذج السريع (25 MB) — أنسب للقراءة السريعة',
                        leftLabel: 'سريع (25 MB)',
                        rightLabel: 'دقة عالية (68 MB)',
                        isRightSelected: useFull,
                        isDark: isDark,
                        onSelectRight: (val) {
                          setSheetState(() => useFull = val);
                          onSelectHighAccuracyModel(val);
                        },
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onResetAndStartVoice();
                        },
                        icon: const Icon(CupertinoIcons.mic_fill, size: 18),
                        label: const Text(
                          'إخفاء الصفحة والبدء بالتسميع بصوتك (المايكروفون)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          onResetAndStartAudio();
                        },
                        icon: const Icon(Icons.play_circle_outline_rounded),
                        label: const Text(
                          'أو المراجعة بالاستماع مع القارئ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _TwoWaySelectorCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String leftLabel;
  final String rightLabel;
  final bool isRightSelected;
  final bool isDark;
  final ValueChanged<bool> onSelectRight;

  const _TwoWaySelectorCard({
    required this.title,
    required this.subtitle,
    required this.leftLabel,
    required this.rightLabel,
    required this.isRightSelected,
    required this.isDark,
    required this.onSelectRight,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1D2924) : Colors.white;
    final trackBg = isDark
        ? const Color(0xFF131C18)
        : AppColors.primary.withValues(alpha: 0.08);

    Widget buildOption(String label, bool selected, VoidCallback onTap) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 7.5, horizontal: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected
                    ? Colors.white
                    : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: trackBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                buildOption(
                  leftLabel,
                  !isRightSelected,
                  () => onSelectRight(false),
                ),
                const SizedBox(width: 4),
                buildOption(
                  rightLabel,
                  isRightSelected,
                  () => onSelectRight(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Comprehensive modal sheet for choosing Reciter (with Riwayat), offline Surah/Page
/// download, playback speed, per-ayah repeat, range loop, and custom Hifz range.
