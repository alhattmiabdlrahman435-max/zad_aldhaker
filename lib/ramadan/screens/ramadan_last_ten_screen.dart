import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ios_components.dart';
import '../../widgets/yemeni_ornaments.dart';
import '../data/ramadan_content_data.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../services/ramadan_notification_service.dart';

class RamadanLastTenScreen extends StatefulWidget {
  const RamadanLastTenScreen({super.key});

  @override
  State<RamadanLastTenScreen> createState() => _RamadanLastTenScreenState();
}

class _RamadanLastTenScreenState extends State<RamadanLastTenScreen> {
  RamadanContextInfo? _ctx;
  NightWorshipRecord _night = const NightWorshipRecord(ramadanYear: 1447, dayNumber: 21);
  bool _lastTenReminder = false;
  bool _charityReminder = false;
  List<String> _checkedTasks = [];
  bool _loading = true;

  static const List<String> _defaultTasks = [
    'قيام الليل مع الإمام أو في البيت',
    'تحري الدعاء بجوامع الكلم: اللهم إنك عفو تحب العفو فاعف عني',
    'قراءة ورد مضاعف من القرآن الكريم',
    'إخراج صدقة يومية في العشر الأواخر',
    'الذكر والاستغفار في وقت السحر',
  ];

  static String _todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final ctx = PrayerCalculator.getRamadanContext(settings);
    final activeNightDay = ctx.ramadanDay >= 21 ? ctx.ramadanDay : 21;
    final night = await db.getNightWorship(ctx.ramadanYear, activeNightDay);
    final reminders = await db.getReminders();
    final ltRem = reminders.where((r) => r.key == 'last_ten').firstOrNull;
    final chRem = reminders.where((r) => r.key == 'charity').firstOrNull;
    final rawTasks = await db.getSettingValue('last_ten_tasks_${ctx.ramadanYear}_$activeNightDay');

    if (!mounted) return;
    setState(() {
      _ctx = ctx;
      _night = night;
      _lastTenReminder = ltRem?.enabled ?? false;
      _charityReminder = chRem?.enabled ?? false;
      _checkedTasks = (rawTasks == null || rawTasks.isEmpty) ? [] : rawTasks.split('||');
      _loading = false;
    });
  }

  Future<void> _toggleTask(String task) async {
    final ctx = _ctx;
    if (ctx == null) return;
    final activeNightDay = ctx.ramadanDay >= 21 ? ctx.ramadanDay : 21;
    setState(() {
      if (_checkedTasks.contains(task)) {
        _checkedTasks.remove(task);
      } else {
        _checkedTasks.add(task);
      }
    });
    final db = await RamadanDatabase.getInstance();
    await db.setSettingValue(
      'last_ten_tasks_${ctx.ramadanYear}_$activeNightDay',
      _checkedTasks.join('||'),
    );
  }

  Future<void> _saveNight(NightWorshipRecord next) async {
    setState(() => _night = next);
    final db = await RamadanDatabase.getInstance();
    await db.saveNightWorship(_todayIso(), next);
  }

  Future<void> _toggleReminder(String key, bool val) async {
    final db = await RamadanDatabase.getInstance();
    final reminders = await db.getReminders();
    final existing = reminders.firstWhere((r) => r.key == key);
    await db.saveReminder(RamadanReminderConfig(
      key: existing.key,
      title: existing.title,
      description: existing.description,
      enabled: val,
      offsetMinutes: existing.offsetMinutes,
      isRelativeToPrayer: existing.isRelativeToPrayer,
      soundName: existing.soundName,
    ));
    await RamadanNotificationService.rescheduleAll();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;
    final duas = RamadanContentData.ramadanDuas
        .where((d) => d.category == 'laylat_qadr' || d.category == 'last_ten')
        .toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'العشر الأواخر وليلة القدر',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 22,
              ),
            ),
          ),
          if (_loading || ctx == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.paddingOf(context).bottom + 92,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                      /// Hero Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isDark
                                ? [const Color(0xFF133329), const Color(0xFF0D201A)]
                                : [AppColors.primary, AppColors.primaryDark],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: goldAccent.withValues(alpha: 0.55)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                YemeniStarBadge(
                                  size: 46,
                                  fillColor: AppColors.accent.withValues(alpha: 0.24),
                                  borderColor: AppColors.goldLight,
                                  child: const Icon(CupertinoIcons.moon_stars_fill,
                                      color: Colors.white, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ctx.isLastTenNights
                                            ? 'أنت الآن في العشر الأواخر (الليلة ${ctx.ramadanDay})'
                                            : 'تحرّي ليلة القدر في العشر الأواخر',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15.5,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      const Text(
                                        '«تَحَرَّوْا لَيْلَةَ الْقَدْرِ فِي الْوِتْرِ مِنَ الْعَشْرِ الْأَوَاخِرِ مِنْ رَمَضَانَ» [متفق عليه]',
                                        style: TextStyle(color: AppColors.goldLight, fontSize: 11.5),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'ملاحظة شرعية: لم تُحدد ليلة القدر بليلة واحدة ثابتة على وجه القطع، وإنما يُشرع تحرّيها والاجتهاد في العشر الأواخر كلها ولا سيما الليالي الوترية.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11.5,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      /// Odd Nights Strip (21, 23, 25, 27, 29)
                      const Text('الليالي الوترية في العشر الأواخر',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Row(
                        children: [21, 23, 25, 27, 29].map((nightNum) {
                          final isCurrent = ctx.isRamadanByDate && ctx.ramadanDay == nightNum;
                          return Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? AppColors.primary
                                    : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isCurrent
                                      ? goldAccent
                                      : (isDark ? AppColors.darkBorder : AppColors.border),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'ليلة $nightNum',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isCurrent
                                          ? Colors.white
                                          : (isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.textPrimary),
                                    ),
                                  ),
                                  Text(
                                    'وترية',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isCurrent ? AppColors.goldLight : goldAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      /// Night Worship & I'tikaf Tracking
                      const Text('متابعة العشر الأواخر والاعتكاف',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      IosInsetGroup(
                        children: [
                          SwitchListTile.adaptive(
                            title: const Text('قيام الليل'),
                            value: _night.qiyamDone,
                            activeTrackColor: AppColors.primary,
                            onChanged: (v) => _saveNight(NightWorshipRecord(
                              ramadanYear: _night.ramadanYear,
                              dayNumber: _night.dayNumber,
                              tarawihDone: _night.tarawihDone,
                              tarawihRakaat: _night.tarawihRakaat,
                              qiyamDone: v,
                              witrDone: _night.witrDone,
                              itikafDone: _night.itikafDone,
                            )),
                          ),
                          SwitchListTile.adaptive(
                            title: const Text('صلاة الوتر'),
                            value: _night.witrDone,
                            activeTrackColor: AppColors.primary,
                            onChanged: (v) => _saveNight(NightWorshipRecord(
                              ramadanYear: _night.ramadanYear,
                              dayNumber: _night.dayNumber,
                              tarawihDone: _night.tarawihDone,
                              tarawihRakaat: _night.tarawihRakaat,
                              qiyamDone: _night.qiyamDone,
                              witrDone: v,
                              itikafDone: _night.itikafDone,
                            )),
                          ),
                          SwitchListTile.adaptive(
                            title: const Text('تسجيل الاعتكاف (اختياري)'),
                            value: _night.itikafDone,
                            activeTrackColor: AppColors.primary,
                            onChanged: (v) => _saveNight(NightWorshipRecord(
                              ramadanYear: _night.ramadanYear,
                              dayNumber: _night.dayNumber,
                              tarawihDone: _night.tarawihDone,
                              tarawihRakaat: _night.tarawihRakaat,
                              qiyamDone: _night.qiyamDone,
                              witrDone: _night.witrDone,
                              itikafDone: v,
                            )),
                          ),
                          SwitchListTile.adaptive(
                            title: const Text('تذكير الاجتهاد في العشر الأواخر'),
                            value: _lastTenReminder,
                            activeTrackColor: AppColors.primary,
                            onChanged: (v) => _toggleReminder('last_ten', v),
                          ),
                          SwitchListTile.adaptive(
                            title: const Text('تذكير صدقة العشر الأواخر'),
                            value: _charityReminder,
                            activeTrackColor: AppColors.primary,
                            onChanged: (v) => _toggleReminder('charity', v),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      /// Checklist
                      const Text('مهام الليلة المباركة',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      IosInsetGroup(
                        children: _defaultTasks.map((t) {
                          final done = _checkedTasks.contains(t);
                          return CheckboxListTile(
                            value: done,
                            activeColor: AppColors.primary,
                            title: Text(t, style: const TextStyle(fontSize: 13.5)),
                            onChanged: (_) => _toggleTask(t),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      /// Documented Duas
                      const Text('أدعية العشر الأواخر وليلة القدر',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...duas.map((d) => Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: goldAccent.withValues(alpha: 0.45),
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(d.title,
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: isDark ? AppColors.darkGold : AppColors.primary)),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () {
                                        Clipboard.setData(ClipboardData(text: d.text));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('تم نسخ الدعاء'),
                                            backgroundColor: AppColors.primary,
                                          ),
                                        );
                                      },
                                      icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  d.text,
                                  style: const TextStyle(
                                      fontSize: 16.5, fontWeight: FontWeight.bold, height: 1.75),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '${d.source} • الدرجة: ${d.grade}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: goldAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (d.note != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    d.note!,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
