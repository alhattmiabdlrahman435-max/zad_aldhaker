import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/zekr_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/ios_components.dart';
import '../widgets/yemeni_ornaments.dart';
import 'zekr_details_screen.dart';
import 'tasbeeh_screen.dart';

class CompletedScreen extends StatelessWidget {
  final String title;
  final String? sectionTitle;
  final int? totalCount;
  final int? completedCount;
  final List<ZekrModel>? adhkarList;

  const CompletedScreen({
    super.key,
    required this.title,
    this.sectionTitle,
    this.totalCount,
    this.completedCount,
    this.adhkarList,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final total = totalCount ?? adhkarList?.length ?? 0;
    final completed = completedCount ?? total;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          YemeniQamariyaBackdrop(
            color: goldAccent,
            opacity: isDark ? 0.06 : 0.07,
          ),
          CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SanaaCupertinoSliverNavBar(
                title: 'تقبّل الله طاعتكم',
                leading: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.pop(context),
                  child: Icon(
                    CupertinoIcons.xmark,
                    size: 20,
                    color: isDark ? AppColors.darkGold : AppColors.primary,
                  ),
                ),
                trailing: sectionTitle != null
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: goldAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: goldAccent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          sectionTitle!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkGold
                                : AppColors.primaryDark,
                          ),
                        ),
                      )
                    : null,
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: 1.0,
                            minHeight: 5,
                            color: goldAccent,
                            backgroundColor: isDark
                                ? AppColors.darkBorder
                                : AppColors.surfaceVariant,
                          ),
                        ),
                      ),

                      const Spacer(),
                      const SizedBox(height: 20),

                      YemeniStarBadge(
                        size: 118,
                        fillColor: AppColors.primary,
                        borderColor: goldAccent,
                        child: const Icon(
                          CupertinoIcons.checkmark_alt,
                          color: Colors.white,
                          size: 56,
                        ),
                      ),

                      const SizedBox(height: 22),

                      Text(
                        'بارك الله في ذكركم',
                        style: AppTextStyles.titleLarge.copyWith(
                          color: isDark ? AppColors.darkGold : AppColors.primary,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                        ),
                      ),

                      const SizedBox(height: 8),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),

                          if (total > 0) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                '$completed من $total ذكر مكتمل',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.success,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 18),
                          const SanaaniFriezeDivider(horizontalPadding: 56),
                          const SizedBox(height: 24),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Column(
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.popUntil(
                                        context, (route) => route.isFirst);
                                  },
                                  icon: const Icon(CupertinoIcons.house_fill, size: 19),
                                  label: const Text('العودة إلى الرئيسية'),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    if (adhkarList != null && adhkarList!.isNotEmpty)
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () {
                                            Navigator.pushReplacement(
                                              context,
                                              CupertinoPageRoute(
                                                builder: (_) => ZekrDetailsScreen(
                                                  fullAdhkarList: adhkarList!,
                                                  initialIndex: 0,
                                                ),
                                              ),
                                            );
                                          },
                                          icon: const Icon(CupertinoIcons.arrow_counterclockwise,
                                              size: 17),
                                          label: const Text('إعادة القراءة'),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: isDark
                                                ? AppColors.darkGold
                                                : AppColors.primary,
                                            minimumSize: const Size(0, 48),
                                            side: BorderSide(
                                                color: goldAccent.withValues(alpha: 0.6)),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (adhkarList != null && adhkarList!.isNotEmpty)
                                      const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () {
                                          Navigator.pushReplacement(
                                            context,
                                            CupertinoPageRoute(
                                                builder: (_) => const TasbeehScreen()),
                                          );
                                        },
                                        icon: const Icon(CupertinoIcons.circle_grid_hex_fill,
                                            size: 17),
                                        label: const Text('المسبحة'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: isDark
                                              ? AppColors.darkGold
                                              : AppColors.primary,
                                          minimumSize: const Size(0, 48),
                                          side: BorderSide(
                                              color: goldAccent.withValues(alpha: 0.6)),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const Spacer(),
                          Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 20),
                            child: Text(
                              '« أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ »',
                              style: TextStyle(
                                fontSize: 13,
                                color: goldAccent.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
        ],
      ),
    );
  }
}
