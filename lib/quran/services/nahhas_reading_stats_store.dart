import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Simple achievement badge for Section 3 reading stats (`[3.5]`).
class NahhasReadingBadge {
  const NahhasReadingBadge({
    required this.titleAr,
    required this.subtitleAr,
    required this.unlocked,
  });

  final String titleAr;
  final String subtitleAr;
  final bool unlocked;
}

/// Persistent Section 3 Reading Stats, Streak & Daily Wird Reminder store.
class NahhasReadingStatsStore extends ChangeNotifier {
  NahhasReadingStatsStore._();
  static final NahhasReadingStatsStore instance = NahhasReadingStatsStore._();

  static const _kTotalSecKey = 'nahhas_stats_total_sec_v1';
  static const _kTodaySecKey = 'nahhas_stats_today_sec_v1';
  static const _kLastDayKey = 'nahhas_stats_last_day_v1';
  static const _kStreakKey = 'nahhas_stats_streak_v1';
  static const _kPagesKey = 'nahhas_stats_unique_pages_v1';
  static const _kRemEnabledKey = 'nahhas_wird_reminder_enabled_v1';
  static const _kRemHourKey = 'nahhas_wird_reminder_hour_v1';
  static const _kRemMinKey = 'nahhas_wird_reminder_min_v1';
  static const _kNotificationId = 3960;

  bool _loaded = false;
  int _totalSeconds = 0;
  int _todaySeconds = 0;
  int _streakDays = 0;
  String _lastDay = '';
  Set<int> _uniquePages = {};
  bool _reminderEnabled = false;
  int _reminderHour = 20;
  int _reminderMinute = 0;

  int get totalSeconds => _totalSeconds;
  int get todaySeconds => _todaySeconds;
  int get streakDays => _streakDays;
  int get uniquePagesCount => _uniquePages.length;
  bool get reminderEnabled => _reminderEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;

  List<NahhasReadingBadge> get badges => [
        NahhasReadingBadge(
          titleAr: 'الخطوات الأولى',
          subtitleAr: 'قراءة لمدة يوم واحد',
          unlocked: _streakDays >= 1 || _uniquePages.isNotEmpty,
        ),
        NahhasReadingBadge(
          titleAr: 'البداية',
          subtitleAr: 'سلسلة ٧ أيام متتالية',
          unlocked: _streakDays >= 7,
        ),
        NahhasReadingBadge(
          titleAr: 'قارئ مخلص',
          subtitleAr: 'سلسلة ٣٠ يوماً',
          unlocked: _streakDays >= 30,
        ),
        NahhasReadingBadge(
          titleAr: 'مستكشف القرآن',
          subtitleAr: 'قراءة ١٠٠ صفحة فريدة',
          unlocked: _uniquePages.length >= 100,
        ),
        NahhasReadingBadge(
          titleAr: 'سيد الصفحات',
          subtitleAr: 'قراءة ٣٠٠ صفحة فريدة',
          unlocked: _uniquePages.length >= 300,
        ),
        NahhasReadingBadge(
          titleAr: 'ختم المصحف',
          subtitleAr: 'قراءة جميع ٦٠٤ صفحات',
          unlocked: _uniquePages.length >= 604,
        ),
      ];

  String _dayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      _totalSeconds = p.getInt(_kTotalSecKey) ?? 0;
      _todaySeconds = p.getInt(_kTodaySecKey) ?? 0;
      _streakDays = p.getInt(_kStreakKey) ?? 0;
      _lastDay = p.getString(_kLastDayKey) ?? '';
      _uniquePages = (p.getStringList(_kPagesKey) ?? const [])
          .map(int.tryParse)
          .whereType<int>()
          .toSet();
      _reminderEnabled = p.getBool(_kRemEnabledKey) ?? false;
      _reminderHour = p.getInt(_kRemHourKey) ?? 20;
      _reminderMinute = p.getInt(_kRemMinKey) ?? 0;
      _rolloverDayIfNeeded(DateTime.now());
      notifyListeners();
    } catch (_) {}
  }

  void _rolloverDayIfNeeded(DateTime now) {
    final today = _dayKey(now);
    if (_lastDay == today) return;
    final yesterday = _dayKey(now.subtract(const Duration(days: 1)));
    if (_lastDay == yesterday) {
      _streakDays = (_streakDays <= 0 ? 1 : _streakDays) + 1;
    } else if (_lastDay.isEmpty) {
      _streakDays = 1;
    } else {
      _streakDays = 1;
    }
    _todaySeconds = 0;
    _lastDay = today;
  }

  Future<void> recordPageVisit(int pageNumber, {int addSeconds = 15}) async {
    await ensureLoaded();
    _rolloverDayIfNeeded(DateTime.now());
    _uniquePages.add(pageNumber.clamp(1, 604));
    _todaySeconds += addSeconds;
    _totalSeconds += addSeconds;
    notifyListeners();
    await _persist();
  }

  Future<void> resetStats() async {
    await ensureLoaded();
    _totalSeconds = 0;
    _todaySeconds = 0;
    _streakDays = 0;
    _lastDay = '';
    _uniquePages = {};
    notifyListeners();
    await _persist();
  }

  Future<void> configureDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    await ensureLoaded();
    _reminderEnabled = enabled;
    _reminderHour = hour.clamp(0, 23);
    _reminderMinute = minute.clamp(0, 59);
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kRemEnabledKey, _reminderEnabled);
      await p.setInt(_kRemHourKey, _reminderHour);
      await p.setInt(_kRemMinKey, _reminderMinute);
    } catch (_) {}

    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.cancel(id: _kNotificationId);
      if (!enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, _reminderHour, _reminderMinute);
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      await plugin.zonedSchedule(
        id: _kNotificationId,
        title: 'الورد اليومي — مصاحف القراءات',
        body: 'حان وقت قراءة وردك اليومي من القرآن الكريم',
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'nahhas_daily_wird_v1',
            'الورد اليومي لمصاحف القراءات',
            channelDescription: 'تذكير يومي بقراءة الورد القرآني',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kTotalSecKey, _totalSeconds);
      await p.setInt(_kTodaySecKey, _todaySeconds);
      await p.setInt(_kStreakKey, _streakDays);
      await p.setString(_kLastDayKey, _lastDay);
      await p.setStringList(_kPagesKey, _uniquePages.map((e) => '$e').toList());
    } catch (_) {}
  }
}
