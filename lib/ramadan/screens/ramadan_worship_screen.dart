import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../models/prayer_tracker_models.dart';
import '../../services/prayer_tracker_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ios_components.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';

class RamadanWorshipScreen extends StatefulWidget {
  final int initialTab;
  const RamadanWorshipScreen({super.key, this.initialTab = 0});

  @override
  State<RamadanWorshipScreen> createState() => _RamadanWorshipScreenState();
}

class _RamadanWorshipScreenState extends State<RamadanWorshipScreen> {
  int _tab = 0;
  List<WorshipGoalItem> _goals = [];
  Map<String, WorshipDayLog> _todayLogs = {};
  double _dailyPct = 0.0;
  List<Map<String, dynamic>> _history = [];

  NightWorshipRecord _nightToday = const NightWorshipRecord(ramadanYear: 1447, dayNumber: 1);
  List<NightWorshipRecord> _nightHistory = [];
  bool _hideNightTracking = false;

  List<RamadanChallengeItem> _challenges = [];
  bool _challengesEnabled = true;

  RamadanContextInfo? _ctx;
  DailyPrayerRecord _prayerRecord = DailyPrayerRecord.empty(_todayIso());
  bool _loading = true;

  static String _todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _load();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final ctx = PrayerCalculator.getRamadanContext(settings);
    final goals = await db.getWorshipGoals();
    final logs = await db.getWorshipLogsForDate(_todayIso());
    final pct = await db.getDailyCompletionPercent(_todayIso());
    final hist = await db.getRecentDailyProgress(limit: 30);
    final night = await db.getNightWorship(ctx.ramadanYear, ctx.ramadanDay);
    final nightHist = await db.getAllNightWorshipForYear(ctx.ramadanYear);
    final challenges = await db.getChallenges();
    final hideNight = await db.getSettingValue('hide_night_worship') == '1';
    final chEnabled = await db.getSettingValue('challenges_enabled') != '0';
    final prayerRec = await PrayerTrackerService.getRecordForIso(_todayIso());

    if (!mounted) return;
    setState(() {
      _ctx = ctx;
      _prayerRecord = prayerRec;
      _goals = goals;
      _todayLogs = logs;
      _dailyPct = pct;
      _history = hist;
      _nightToday = night;
      _nightHistory = nightHist;
      _challenges = challenges;
      _hideNightTracking = hideNight;
      _challengesEnabled = chEnabled;
      _loading = false;
    });
  }

  Future<void> _toggleGoalDone(WorshipGoalItem goal) async {
    final ctx = _ctx;
    if (ctx == null) return;
    final current = _todayLogs[goal.key];
    final nextCount = (current?.completedCount ?? 0) >= goal.targetCount ? 0 : goal.targetCount;
    final db = await RamadanDatabase.getInstance();
    await db.saveWorshipLog(
      log: WorshipDayLog(
        dateIso: _todayIso(),
        goalKey: goal.key,
        completedCount: nextCount,
        skipped: false,
      ),
      ramadanYear: ctx.ramadanYear,
      dayNumber: ctx.ramadanDay,
    );
    await _load();
  }

  Future<void> _toggleGoalSkip(WorshipGoalItem goal) async {
    final ctx = _ctx;
    if (ctx == null) return;
    final current = _todayLogs[goal.key];
    final nextSkip = !(current?.skipped ?? false);
    final db = await RamadanDatabase.getInstance();
    await db.saveWorshipLog(
      log: WorshipDayLog(
        dateIso: _todayIso(),
        goalKey: goal.key,
        completedCount: current?.completedCount ?? 0,
        skipped: nextSkip,
      ),
      ramadanYear: ctx.ramadanYear,
      dayNumber: ctx.ramadanDay,
    );
    await _load();
  }

  Future<void> _toggleGoalEnabled(WorshipGoalItem goal, bool enabled) async {
    final db = await RamadanDatabase.getInstance();
    await db.upsertWorshipGoal(WorshipGoalItem(
      key: goal.key,
      title: goal.title,
      category: goal.category,
      targetCount: goal.targetCount,
      enabled: enabled,
      sortOrder: goal.sortOrder,
    ));
    await _load();
  }

  Future<void> _saveNight(NightWorshipRecord record) async {
    final db = await RamadanDatabase.getInstance();
    await db.saveNightWorship(_todayIso(), record);
    await _load();
  }

  Future<void> _toggleChallengeDay(RamadanChallengeItem item) async {
    final ctx = _ctx;
    if (ctx == null) return;
    final days = List<int>.from(item.completedDays);
    if (days.contains(ctx.ramadanDay)) {
      days.remove(ctx.ramadanDay);
    } else {
      days.add(ctx.ramadanDay);
    }
    final db = await RamadanDatabase.getInstance();
    await db.saveChallenge(RamadanChallengeItem(
      id: item.id,
      title: item.title,
      targetDays: item.targetDays,
      completedDays: days,
      isCustom: item.isCustom,
      enabled: item.enabled,
    ));
    await _load();
  }

  Future<void> _addCustomChallenge() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة تحدٍ شخصي'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'مثال: صلة رحم كل يومين'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      final db = await RamadanDatabase.getInstance();
      await db.saveChallenge(RamadanChallengeItem(
        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
        title: ctrl.text.trim(),
        targetDays: _ctx?.ramadanLength ?? 30,
        isCustom: true,
      ));
      await _load();
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'العبادات والقيام والتحديات',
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: SanaaSegmentedControl<int>(
                groupValue: _tab,
                onChanged: (v) => setState(() => _tab = v),
                options: const [
                  SanaaSegmentOption(value: 0, label: 'الجدول اليومي'),
                  SanaaSegmentOption(value: 1, label: 'القيام والتراويح'),
                  SanaaSegmentOption(value: 2, label: 'التحديات'),
                ],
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
          else if (_tab == 0)
            _buildDailyWorshipTab(isDark, goldAccent)
          else if (_tab == 1)
            _buildNightWorshipTab(isDark, goldAccent, ctx)
          else
            _buildChallengesTab(isDark, goldAccent, ctx),
        ],
      ),
    );
  }

  static const Set<String> _handledElsewhereKeys = {
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
    'tarawih',
    'qiyam',
    'witr',
  };

  Widget _buildDailyWorshipTab(bool isDark, Color goldAccent) {
    final dailyOnlyGoals =
        _goals.where((g) => !_handledElsewhereKeys.contains(g.key)).toList();
    final enabledGoals = dailyOnlyGoals.where((g) => g.enabled).toList();
    final weeklySlice = _history.take(7).toList();
    final weeklyAvg = weeklySlice.isEmpty
        ? 0.0
        : weeklySlice
                .map((e) => (e['completion_percent'] as num).toDouble())
                .reduce((a, b) => a + b) /
            weeklySlice.length;
    final monthlyAvg = _history.isEmpty
        ? 0.0
        : _history
                .map((e) => (e['completion_percent'] as num).toDouble())
                .reduce((a, b) => a + b) /
            _history.length;

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.paddingOf(context).bottom + 92),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.border,
              width: 0.7,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('إنجاز أهداف اليوم الشخصية',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    '${(_dailyPct * 100).round()}%',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: isDark ? AppColors.darkGold : AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _dailyPct,
                  minHeight: 7,
                  color: AppColors.primary,
                  backgroundColor: isDark ? AppColors.darkBorder : AppColors.surfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'متوسطك الأسبوعي: ${(weeklyAvg * 100).round()}%  •  الشهري: ${(monthlyAvg * 100).round()}% (مقارنة بأهدافك فقط)',
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: goldAccent.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(CupertinoIcons.clock_fill, color: AppColors.primary, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'الصلوات الخمس اليوم: ${_prayerRecord.onTimeCount}/٥ في وقتها (متزامنة مع تبويب «الصلاة»)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IosInsetGroup(
          children: enabledGoals.map((goal) {
            final log = _todayLogs[goal.key];
            final done = (log?.completedCount ?? 0) >= goal.targetCount;
            final skipped = log?.skipped ?? false;
            return ListTile(
              leading: IconButton(
                onPressed: () => _toggleGoalDone(goal),
                icon: Icon(
                  done
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.circle,
                  color: done
                      ? AppColors.success
                      : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                ),
              ),
              title: Text(
                goal.title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  decoration: skipped ? TextDecoration.lineThrough : null,
                  color: skipped
                      ? Colors.grey
                      : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                ),
              ),
              subtitle: Text(goal.category, style: const TextStyle(fontSize: 11)),
              trailing: TextButton(
                onPressed: () => _toggleGoalSkip(goal),
                child: Text(
                  skipped ? 'استرجاع' : 'تخطي',
                  style: TextStyle(
                    fontSize: 12,
                    color: skipped ? goldAccent : Colors.grey,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        ExpansionTile(
          title: const Text('تخصيص العبادات المتابعة',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
          children: dailyOnlyGoals.map((g) {
            return SwitchListTile.adaptive(
              title: Text(g.title, style: const TextStyle(fontSize: 13.5)),
              value: g.enabled,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => _toggleGoalEnabled(g, v),
            );
          }).toList(),
        ),
        ],
      ),
      ),
    );
  }

  Widget _buildNightWorshipTab(bool isDark, Color goldAccent, RamadanContextInfo ctx) {
    if (_hideNightTracking) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('تم إخفاء متابعة العبادات الليلية'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  final db = await RamadanDatabase.getInstance();
                  await db.setSettingValue('hide_night_worship', '0');
                  await _load();
                },
                style: ElevatedButton.styleFrom(minimumSize: const Size(180, 46)),
                child: const Text('إظهار المتابعة'),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.paddingOf(context).bottom + 92),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
        if (ctx.isLastTenNights)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: goldAccent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: goldAccent),
            ),
            child: const Text(
              'وضع العشر الأواخر مفعل: اجتهد في قيام الليل والوتر والدعاء.',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        IosInsetGroup(
          children: [
            SwitchListTile.adaptive(
              title: const Text('صلاة التراويح'),
              subtitle: Text('عدد الركعات: ${_nightToday.tarawihRakaat}'),
              value: _nightToday.tarawihDone,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => _saveNight(NightWorshipRecord(
                ramadanYear: ctx.ramadanYear,
                dayNumber: ctx.ramadanDay,
                tarawihDone: v,
                tarawihRakaat: _nightToday.tarawihRakaat,
                qiyamDone: _nightToday.qiyamDone,
                witrDone: _nightToday.witrDone,
                itikafDone: _nightToday.itikafDone,
              )),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('تحديد عدد الركعات (اختياري):'),
                  Row(
                    children: [8, 11, 20].map((r) {
                      final sel = _nightToday.tarawihRakaat == r;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('$r'),
                          selected: sel,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(color: sel ? Colors.white : null),
                          onSelected: (_) => _saveNight(NightWorshipRecord(
                            ramadanYear: ctx.ramadanYear,
                            dayNumber: ctx.ramadanDay,
                            tarawihDone: _nightToday.tarawihDone,
                            tarawihRakaat: r,
                            qiyamDone: _nightToday.qiyamDone,
                            witrDone: _nightToday.witrDone,
                            itikafDone: _nightToday.itikafDone,
                          )),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            SwitchListTile.adaptive(
              title: const Text('قيام الليل (التهجد)'),
              value: _nightToday.qiyamDone,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => _saveNight(NightWorshipRecord(
                ramadanYear: ctx.ramadanYear,
                dayNumber: ctx.ramadanDay,
                tarawihDone: _nightToday.tarawihDone,
                tarawihRakaat: _nightToday.tarawihRakaat,
                qiyamDone: v,
                witrDone: _nightToday.witrDone,
                itikafDone: _nightToday.itikafDone,
              )),
            ),
            SwitchListTile.adaptive(
              title: const Text('صلاة الوتر'),
              value: _nightToday.witrDone,
              activeTrackColor: AppColors.primary,
              onChanged: (v) => _saveNight(NightWorshipRecord(
                ramadanYear: ctx.ramadanYear,
                dayNumber: ctx.ramadanDay,
                tarawihDone: _nightToday.tarawihDone,
                tarawihRakaat: _nightToday.tarawihRakaat,
                qiyamDone: _nightToday.qiyamDone,
                witrDone: v,
                itikafDone: _nightToday.itikafDone,
              )),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('سجل الليالي في رمضان',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_nightHistory.isEmpty)
          const Text('لم تُسجّل ليالٍ بعد.')
        else
          ..._nightHistory.reversed.take(10).map((n) {
            return ListTile(
              title: Text('ليلة ${n.dayNumber} رمضان'),
              subtitle: Text(
                'تراويح: ${n.tarawihDone ? "✓ (${n.tarawihRakaat})" : "—"}  •  قيام: ${n.qiyamDone ? "✓" : "—"}  •  وتر: ${n.witrDone ? "✓" : "—"}',
              ),
            );
          }),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () async {
            final db = await RamadanDatabase.getInstance();
            await db.setSettingValue('hide_night_worship', '1');
            await _load();
          },
          child: const Text('إخفاء متابعة التراويح والقيام'),
        ),
        ],
      ),
      ),
    );
  }

  Widget _buildChallengesTab(bool isDark, Color goldAccent, RamadanContextInfo ctx) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.paddingOf(context).bottom + 92),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          IosInsetGroup(
          children: [
            SwitchListTile.adaptive(
              title: const Text('تفعيل تحديات رمضان الشخصية'),
              subtitle: const Text('وسيلة للتحفيز الذاتي دون مقارنة أو تنافس'),
              value: _challengesEnabled,
              activeTrackColor: AppColors.primary,
              onChanged: (v) async {
                final db = await RamadanDatabase.getInstance();
                await db.setSettingValue('challenges_enabled', v ? '1' : '0');
                await _load();
              },
            ),
          ],
        ),
        if (_challengesEnabled) ...[
          const SizedBox(height: 14),
          ..._challenges.map((ch) {
            final doneToday = ch.completedDays.contains(ctx.ramadanDay);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  width: 0.7,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ch.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(
                          'الإنجاز: ${ch.completedDays.length} / ${ch.targetDays} يوماً',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => _toggleChallengeDay(ch),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(96, 38),
                      backgroundColor: doneToday ? AppColors.success : AppColors.primary,
                    ),
                    child: Text(doneToday ? 'تم اليوم ✓' : 'توثيق اليوم',
                        style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _addCustomChallenge,
            icon: const Icon(CupertinoIcons.plus),
            label: const Text('إضافة تحدٍ شخصي جديد'),
          ),
        ],
        ],
      ),
      ),
    );
  }
}
