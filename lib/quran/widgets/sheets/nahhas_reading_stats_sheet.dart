import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../services/nahhas_reading_stats_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// `[3.5]` Section 3 Reading Stats, Achievements & Daily Wird Reminder sheet.
Future<void> showNahhasReadingStatsSheet(BuildContext context) async {
  await NahhasReadingStatsStore.instance.ensureLoaded();
  if (!context.mounted) return;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _NahhasReadingStatsBody(),
  );
}

class _NahhasReadingStatsBody extends StatelessWidget {
  const _NahhasReadingStatsBody();

  String _fmtDuration(int seconds) {
    final mins = seconds ~/ 60;
    if (mins < 60) return '${toArabicIndicDigits(mins)} د';
    final hrs = mins ~/ 60;
    final rem = mins % 60;
    return '${toArabicIndicDigits(hrs)} س ${toArabicIndicDigits(rem)} د';
  }

  String _fmtTime(int h, int m) {
    final period = h >= 12 ? 'م' : 'ص';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '${toArabicIndicDigits(h12)}:${toArabicIndicDigits(m).padLeft(2, '٠')} $period';
  }

  @override
  Widget build(BuildContext context) {
    final store = NahhasReadingStatsStore.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (_, _) {
            final pct = (store.uniquePagesCount / 604).clamp(0.0, 1.0);
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.86),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(CupertinoIcons.chart_bar_alt_fill, color: AppColors.primary, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'إحصائيات القراءة والورد اليومي',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: textColor),
                          ),
                        ),
                        IconButton(
                          icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _statBox(cardBg, textColor, muted, 'وقت اليوم', _fmtDuration(store.todaySeconds)),
                        const SizedBox(width: 8),
                        _statBox(cardBg, textColor, muted, 'الأيام المتتالية', '${toArabicIndicDigits(store.streakDays)} يوم'),
                        const SizedBox(width: 8),
                        _statBox(cardBg, textColor, muted, 'إجمالي الوقت', _fmtDuration(store.totalSeconds)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('الصفحات الفريدة المقروءة', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor)),
                              Text(
                                '${toArabicIndicDigits(store.uniquePagesCount)} / ٦٠٤',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.primary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(value: pct, minHeight: 8),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            key: const Key('nahhas_wird_reminder_switch'),
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text('تذكير الورد اليومي', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                            subtitle: Text('الموعد: ${_fmtTime(store.reminderHour, store.reminderMinute)}', style: TextStyle(fontSize: 11.5, color: muted)),
                            value: store.reminderEnabled,
                            onChanged: (v) => unawaited(store.configureDailyReminder(
                              enabled: v,
                              hour: store.reminderHour,
                              minute: store.reminderMinute,
                            )),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay(hour: store.reminderHour, minute: store.reminderMinute),
                                );
                                if (picked != null) {
                                  await store.configureDailyReminder(
                                    enabled: true,
                                    hour: picked.hour,
                                    minute: picked.minute,
                                  );
                                }
                              },
                              icon: const Icon(CupertinoIcons.clock, size: 16),
                              label: const Text('تغيير وقت التذكير'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('شارات الإنجاز', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: muted)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final b in store.badges)
                          Container(
                            width: 150,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: b.unlocked ? AppColors.primary.withValues(alpha: 0.1) : cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: b.unlocked ? AppColors.primary : muted.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  b.unlocked ? CupertinoIcons.rosette : CupertinoIcons.lock,
                                  size: 18,
                                  color: b.unlocked ? AppColors.primary : muted,
                                ),
                                const SizedBox(height: 4),
                                Text(b.titleAr, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor)),
                                Text(b.subtitleAr, style: TextStyle(fontSize: 10.5, color: muted)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _statBox(Color cardBg, Color textColor, Color muted, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: muted.withValues(alpha: 0.18)),
        ),
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.primary)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10.5, color: muted), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
