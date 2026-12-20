import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

/// Color legend guide («تمييز الألوان») strictly for Section 3 (Sheikh Ali
/// Al-Nahhas Mushafs), matching `com.khair.zad`'s color coding reference.
Future<void> showNahhasColorGuideSheet(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1);
  final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
  final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

  const items = [
    (
      color: Color(0xFFDC0000),
      title: 'الأحمر — فرش الحروف ومواضع الخلاف',
      desc: 'الكلمات التي تختلف فيها القراءة أو الرواية عن حفص (تُشرح في الهامش).',
    ),
    (
      color: Color(0xFF0284C7),
      title: 'الأزرق — الإمالة والتقليل',
      desc: 'مواضع الإمالة الكبرى أو التقليل (بين اللفظين) وتفخيم/ترقيق الراء واللام.',
    ),
    (
      color: Color(0xFF16A34A),
      title: 'الأخضر — الإدغام والغنة والإخفاء',
      desc: 'مواضع الإدغام الكبير أو الصغير وأحكام النون الساكنة والتنوين والمدود.',
    ),
    (
      color: Color(0xFF9333EA),
      title: 'البنفسجي — صلة ميم الجمع وهاء الكناية',
      desc: 'مواضع صلة ميم الجمع بواو لفظية عند أصحاب الصلة (قالون، ابن كثير، أبو جعفر).',
    ),
    (
      color: Color(0xFFD97706),
      title: 'البرتقالي — النقل والتسهيل والإبدال',
      desc: 'مواضع نقل حركة الهمز للساكن قبله أو تسهيل الهمزتين أو إبدالهما.',
    ),
    (
      color: Color(0xFF64748B),
      title: 'الرمادي — السكت وما لا يُنطق',
      desc: 'مواضع السكت اللطيف على الساكن قبل الهمز (خلف وحمزة وإدريس) أو الحروف المهملة.',
    ),
  ];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(CupertinoIcons.paintbrush_fill,
                      color: AppColors.primary, size: 19),
                  const SizedBox(width: 8),
                  Text(
                    'دليل ألوان مصاحف الشيخ علي النحاس',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final item in items)
                Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: item.color.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: BoxDecoration(
                          color: item.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.desc,
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.4,
                                color: muted,
                              ),
                            ),
                          ],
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
}
