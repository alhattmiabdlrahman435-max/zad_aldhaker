import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../main.dart';
import '../models/prayer_tracker_models.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/services/ramadan_notification_service.dart';
import '../services/adhan_service.dart';
import '../services/prayer_tracker_service.dart';
import '../services/storage_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/arabic_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/yemeni_ornaments.dart';

part 'reminders_adhan_part.dart';
part 'reminders_sections_part.dart';

class RemindersScreen extends StatefulWidget {
  final bool showBackButton;

  const RemindersScreen({super.key, this.showBackButton = true});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  late StorageService _storageService;
  bool _isLoading = true;

  bool _morningEnabled = false;
  String _morningTime = '05:00';

  bool _eveningEnabled = false;
  String _eveningTime = '17:00';

  bool _customEnabled = false;
  String _customTime = '22:00';

  bool _earlyPrayerEnabled = false;
  List<RamadanReminderConfig> _seasonalReminders = [];
  AdhanConfig _adhanConfig = const AdhanConfig();
  bool _canExactAlarms = true;
  PrayerTimesDay? _todayPrayers;
  String _cityName = 'صنعاء';

  void _refresh(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  void initState() {
    super.initState();
    AdhanService.ensureInitialized();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    _storageService = await StorageService.getInstance();
    bool earlyEnabled = false;
    List<RamadanReminderConfig> seasonal = [];
    AdhanConfig adhanConfig = const AdhanConfig();
    bool canExact = true;
    PrayerTimesDay? todayPrayers;
    String cityName = 'صنعاء';

    try {
      earlyEnabled = await PrayerTrackerService.isEarlyRemindersEnabled();
    } catch (_) {}
    try {
      final db = await RamadanDatabase.getInstance();
      seasonal = await db.getReminders();
      final settings = await db.getSettings();
      cityName = settings.cityName;
      final ctx = PrayerCalculator.getRamadanContext(settings);
      todayPrayers = PrayerCalculator.calculateForDate(
        DateTime.now(),
        settings,
        ramadanDay: ctx.ramadanDay,
      );
    } catch (_) {}
    try {
      adhanConfig = await AdhanService.loadConfig();
      canExact = await AdhanService.canScheduleExactAlarms();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _morningEnabled = _storageService.getMorningEnabled();
      _morningTime = _storageService.getMorningTime();
      _eveningEnabled = _storageService.getEveningEnabled();
      _eveningTime = _storageService.getEveningTime();
      _customEnabled = _storageService.getCustomEnabled();
      _customTime = _storageService.getCustomTime();
      _earlyPrayerEnabled = earlyEnabled;
      _seasonalReminders = seasonal;
      _adhanConfig = adhanConfig;
      _canExactAlarms = canExact;
      _todayPrayers = todayPrayers;
      _cityName = cityName;
      _isLoading = false;
    });
  }

  Future<void> _updateAdhanConfig(AdhanConfig next) async {
    setState(() => _adhanConfig = next);
    await AdhanService.saveConfig(next, requestPermissionIfNeeded: next.enabled);
    final exact = await AdhanService.canScheduleExactAlarms();
    if (mounted) {
      setState(() => _canExactAlarms = exact);
    }
    appDataRefreshNotifier.value++;
  }

  String _formatPrayerClock(DateTime? dt) {
    if (dt == null) return '--:--';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return formatArabicTime('$h:$m');
  }

  DateTime? _timeForPrayer(PrayerId p) {
    final t = _todayPrayers;
    if (t == null) return null;
    switch (p) {
      case PrayerId.fajr:
        return t.fajr;
      case PrayerId.dhuhr:
        return t.dhuhr;
      case PrayerId.asr:
        return t.asr;
      case PrayerId.maghrib:
        return t.maghrib;
      case PrayerId.isha:
        return t.isha;
    }
  }

  Future<void> _selectTime(String type) async {
    String currentTimeStr = '';
    if (type == 'morning') currentTimeStr = _morningTime;
    if (type == 'evening') currentTimeStr = _eveningTime;
    if (type == 'custom') currentTimeStr = _customTime;

    final parts = currentTimeStr.split(':');
    final initialHour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 12) : 12;
    final initialMinute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;

    final TimeOfDay? picked = await showPlatformTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );

    if (picked != null) {
      final hourStr = picked.hour.toString().padLeft(2, '0');
      final minuteStr = picked.minute.toString().padLeft(2, '0');
      final formattedTime = '$hourStr:$minuteStr';

      setState(() {
        if (type == 'morning') {
          _morningTime = formattedTime;
          _storageService.setMorningTime(formattedTime);
        } else if (type == 'evening') {
          _eveningTime = formattedTime;
          _storageService.setEveningTime(formattedTime);
        } else if (type == 'custom') {
          _customTime = formattedTime;
          _storageService.setCustomTime(formattedTime);
        }
      });

      _updateNotification(type);
    }
  }

  Future<void> _toggleEnabled(String type, bool value) async {
    setState(() {
      if (type == 'morning') {
        _morningEnabled = value;
        _storageService.setMorningEnabled(value);
      } else if (type == 'evening') {
        _eveningEnabled = value;
        _storageService.setEveningEnabled(value);
      } else if (type == 'custom') {
        _customEnabled = value;
        _storageService.setCustomEnabled(value);
      }
    });

    await _updateNotification(type);
  }

  Future<void> _updateNotification(String type) async {
    final notificationService = await NotificationService.getInstance();

    bool enabled = false;
    String timeStr = '';
    int id = 0;
    String title = '';
    String body = '';

    if (type == 'morning') {
      enabled = _morningEnabled;
      timeStr = _morningTime;
      id = 1;
      title = 'أذكار الصباح ☀️';
      body = 'حان الآن وقت قراءة أذكار الصباح والتسبيح.';
    } else if (type == 'evening') {
      enabled = _eveningEnabled;
      timeStr = _eveningTime;
      id = 2;
      title = 'أذكار المساء 🌙';
      body = 'حان الآن وقت قراءة أذكار المساء والتسبيح.';
    } else if (type == 'custom') {
      enabled = _customEnabled;
      timeStr = _customTime;
      id = 3;
      title = 'تذكير بالورد اليومي 📿';
      body = 'تذكير بقراءة أورادك وأذكارك اليومية.';
    }

    if (enabled) {
      final granted = await notificationService.requestPermissions();
      if (!granted) {
        debugPrint('Notification permission not granted.');
      }

      final parts = timeStr.split(':');
      if (parts.length == 2) {
        final hour = int.tryParse(parts[0]) ?? 0;
        final minute = int.tryParse(parts[1]) ?? 0;
        await notificationService.scheduleDailyNotification(
          id: id,
          title: title,
          body: body,
          hour: hour,
          minute: minute,
          payload: type,
        );
      }
    } else {
      await notificationService.cancelNotification(id);
    }
    appDataRefreshNotifier.value++;
  }

  Future<void> _toggleEarlyPrayerReminder(bool value) async {
    setState(() => _earlyPrayerEnabled = value);
    await PrayerTrackerService.setEarlyRemindersEnabled(value);
    appDataRefreshNotifier.value++;
  }

  Future<void> _toggleSeasonalReminder(
    RamadanReminderConfig item,
    bool val,
  ) async {
    final updated = RamadanReminderConfig(
      key: item.key,
      title: item.title,
      description: item.description,
      enabled: val,
      offsetMinutes: item.offsetMinutes,
      isRelativeToPrayer: item.isRelativeToPrayer,
      soundName: item.soundName,
    );
    final db = await RamadanDatabase.getInstance();
    await db.saveReminder(updated);
    await RamadanNotificationService.rescheduleAll();
    appDataRefreshNotifier.value++;
    await _loadSettings();
  }

  String _formatSeasonalTimingLabel(RamadanReminderConfig item) {
    if (item.isRelativeToPrayer) {
      return item.offsetMinutes == 0
          ? 'عند الأذان'
          : 'قبل الموعد بـ ${item.offsetMinutes} د';
    }
    final h = (item.offsetMinutes ~/ 60).toString().padLeft(2, '0');
    final m = (item.offsetMinutes % 60).toString().padLeft(2, '0');
    return formatArabicTime('$h:$m');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'التنبيهات والتذكير اليومي',
            automaticallyImplyLeading: widget.showBackButton,
          ),
          if (_isLoading)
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
                12,
                18,
                widget.showBackButton ? 36 : iosTabBarBottomInset(context),
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeroBanner(isDark, goldAccent),
                    const SizedBox(height: 22),
                    Padding(
                      padding: const EdgeInsets.only(right: 4, bottom: 10),
                      child: Text(
                        'أذان الصلوات الخمس',
                        style: AppTextStyles.titleSmall.copyWith(
                          fontSize: 16,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    _buildAdhanSection(isDark, goldAccent),
                    const SizedBox(height: 22),
                    Padding(
                      padding: const EdgeInsets.only(right: 4, bottom: 10),
                      child: Text(
                        'إعدادات التنبيهات',
                        style: AppTextStyles.titleSmall.copyWith(
                          fontSize: 16,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IosInsetGroup(
                      children: [
                        _buildReminderRow(
                          icon: CupertinoIcons.sun_max_fill,
                          iconColor: AppColors.accent,
                          title: 'أذكار الصباح',
                          subtitle: 'تذكير بورد الصباح والتحصين',
                          time: _morningTime,
                          enabled: _morningEnabled,
                          onToggle: (val) => _toggleEnabled('morning', val),
                          onTimeTap: () => _selectTime('morning'),
                          onTestTap: () => _testNotification('morning'),
                        ),
                        _buildReminderRow(
                          icon: CupertinoIcons.moon_stars_fill,
                          iconColor: AppColors.evening,
                          title: 'أذكار المساء',
                          subtitle: 'تذكير بورد المساء والسكينة',
                          time: _eveningTime,
                          enabled: _eveningEnabled,
                          onToggle: (val) => _toggleEnabled('evening', val),
                          onTimeTap: () => _selectTime('evening'),
                          onTestTap: () => _testNotification('evening'),
                        ),
                        _buildReminderRow(
                          icon: CupertinoIcons.sparkles,
                          iconColor: AppColors.primary,
                          title: 'تذكير مخصص',
                          subtitle: 'ورد التسابيح في أي وقت تختاره',
                          time: _customTime,
                          enabled: _customEnabled,
                          onToggle: (val) => _toggleEnabled('custom', val),
                          onTimeTap: () => _selectTime('custom'),
                          onTestTap: () => _testNotification('custom'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _buildEarlyPrayerSection(isDark, goldAccent),
                    if (_seasonalReminders.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      _buildSeasonalRemindersSection(isDark, goldAccent),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
