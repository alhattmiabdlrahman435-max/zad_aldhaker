import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';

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
                      itemBuilder: (ctx, i) => TajweedRuleCard(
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

class TajweedRuleCard extends StatelessWidget {
  final TajweedRule rule;
  final String? letterPrefix;
  final bool isDark;

  const TajweedRuleCard({
    super.key,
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

