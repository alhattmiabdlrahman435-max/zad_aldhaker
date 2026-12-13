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

  Future<void> _editSeasonalTiming(RamadanReminderConfig item) async {
    final db = await RamadanDatabase.getInstance();
    if (!mounted) return;
    if (item.isRelativeToPrayer) {
      final options = item.key == 'pre_iftar'
          ? [10, 15, 30]
          : (item.key == 'suhoor' ? [30, 45, 60, 90] : [0, 5, 10, 15]);
      final chosen = await showModalBottomSheet<int>(
        context: context,
        useRootNavigator: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(ctx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'تخصيص وقت ${item.title}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...options.map((mins) => ListTile(
                      title: Text(
                        mins == 0
                            ? 'عند دخول الوقت تماماً'
                            : 'قبل الوقت بـ $mins دقيقة',
                      ),
                      trailing: item.offsetMinutes == mins
                          ? const Icon(CupertinoIcons.checkmark_alt,
                              color: AppColors.primary)
                          : null,
                      onTap: () => Navigator.pop(ctx, mins),
                    )),
              ],
            ),
          ),
        ),
      );
      if (chosen != null) {
        await db.saveReminder(RamadanReminderConfig(
          key: item.key,
          title: item.title,
          description: item.description,
          enabled: item.enabled,
          offsetMinutes: chosen,
          isRelativeToPrayer: item.isRelativeToPrayer,
          soundName: item.soundName,
        ));
        await RamadanNotificationService.rescheduleAll();
        await _loadSettings();
      }
      return;
    }

    final initialHour = (item.offsetMinutes ~/ 60).clamp(0, 23);
    final initialMinute = (item.offsetMinutes % 60).clamp(0, 59);
    if (!mounted) return;
    final picked = await showPlatformTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );
    if (picked != null) {
      await db.saveReminder(RamadanReminderConfig(
        key: item.key,
        title: item.title,
        description: item.description,
        enabled: item.enabled,
        offsetMinutes: picked.hour * 60 + picked.minute,
        isRelativeToPrayer: false,
        soundName: item.soundName,
      ));
      await RamadanNotificationService.rescheduleAll();
      await _loadSettings();
    }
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

  Future<void> _testNotification(String type) async {
    final notificationService = await NotificationService.getInstance();

    int id = 0;
    String title = '';
    String body = '';

    if (type == 'morning') {
      id = 1;
      title = 'أذكار الصباح ☀️';
      body = 'حان الآن وقت قراءة أذكار الصباح والتسبيح.';
    } else if (type == 'evening') {
      id = 2;
      title = 'أذكار المساء 🌙';
      body = 'حان الآن وقت قراءة أذكار المساء والتسبيح.';
    } else if (type == 'custom') {
      id = 3;
      title = 'تذكير بالورد اليومي 📿';
      body = 'تذكير بقراءة أورادك وأذكارك اليومية.';
    }

    final granted = await notificationService.requestPermissions();
    if (!granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('الرجاء تفعيل إشعارات التطبيق من إعدادات النظام لتتمكن من التجربة.'),
          ),
        );
      }
      return;
    }

    await notificationService.scheduleTestNotification(
      id: id,
      title: title,
      body: body,
      seconds: 3,
      payload: type,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('سيصلك تنبيه تجريبي بعد 3 ثوانٍ...'),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 3),
        ),
      );
    }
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
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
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
                        /// ── Sana'a Qamariya Hero Banner ──
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isDark
                                    ? [const Color(0xFF133329), const Color(0xFF0D201A)]
                                    : [AppColors.primary, AppColors.secondary],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: goldAccent.withValues(alpha: 0.45),
                                width: 0.8,
                              ),
                            ),
                            child: Stack(
                              children: [
                                const YemeniQamariyaBackdrop(
                                  color: AppColors.goldLight,
                                  opacity: 0.10,
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Row(
                                    children: [
                                      YemeniStarBadge(
                                        size: 54,
                                        fillColor: AppColors.accent.withValues(alpha: 0.22),
                                        borderColor: AppColors.goldLight.withValues(alpha: 0.7),
                                        child: const Icon(
                                          CupertinoIcons.bell_fill,
                                          color: Colors.white,
                                          size: 23,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'حافظ على وردك اليومي',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 16.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'عيّن منبهاً هادئاً يذكّرك بأذكار الصباح والمساء في أوقاتك المفضلة.',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.85),
                                                fontSize: 12,
                                                height: 1.5,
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

                        const SizedBox(height: 22),

                        Padding(
                          padding: const EdgeInsets.only(right: 4, bottom: 10),
                          child: Text(
                            'أذان الصلوات الخمس',
                            style: AppTextStyles.titleSmall.copyWith(
                              fontSize: 16,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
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
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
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

                        Padding(
                          padding: const EdgeInsets.only(right: 4, bottom: 10),
                          child: Text(
                            'منبّه التبكير للصلاة',
                            style: AppTextStyles.titleSmall.copyWith(
                              fontSize: 16,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        IosInsetGroup(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  YemeniStarBadge(
                                    size: 44,
                                    fillColor: AppColors.primary.withValues(
                                      alpha: isDark ? 0.18 : 0.11,
                                    ),
                                    borderColor: goldAccent.withValues(alpha: 0.42),
                                    child: const Icon(
                                      CupertinoIcons.clock_fill,
                                      color: AppColors.primary,
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'التنبيه قبل الأذان بـ ١٠ دقائق',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5,
                                            color: isDark
                                                ? AppColors.darkTextPrimary
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          'يُذكّرك بالوضوء والتهيؤ للصلوات الخمس',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: isDark
                                                ? AppColors.darkTextSecondary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  CupertinoSwitch(
                                    value: _earlyPrayerEnabled,
                                    onChanged: _toggleEarlyPrayerReminder,
                                    activeTrackColor: AppColors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        if (_seasonalReminders.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Padding(
                            padding: const EdgeInsets.only(right: 4, bottom: 10),
                            child: Text(
                              'تنبيهات المواقيت والمواسم',
                              style: AppTextStyles.titleSmall.copyWith(
                                fontSize: 16,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                          IosInsetGroup(
                            children: _seasonalReminders.map((r) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r.title,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.bold,
                                              color: isDark
                                                  ? AppColors.darkTextPrimary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            r.description,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: isDark
                                                  ? AppColors.darkTextSecondary
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          GestureDetector(
                                            onTap: () => _editSeasonalTiming(r),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: goldAccent.withValues(
                                                    alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                _formatSeasonalTimingLabel(r),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: isDark
                                                      ? AppColors.darkGold
                                                      : AppColors.heritageBrown,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    CupertinoSwitch(
                                      value: r.enabled,
                                      onChanged: (v) =>
                                          _toggleSeasonalReminder(r, v),
                                      activeTrackColor: AppColors.primary,
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildAdhanSection(bool isDark, Color goldAccent) {
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return IosInsetGroup(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              YemeniStarBadge(
                size: 44,
                fillColor: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12),
                borderColor: goldAccent.withValues(alpha: 0.55),
                child: Icon(
                  CupertinoIcons.speaker_3_fill,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تشغيل الأذان عند دخول الوقت',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      'يصدح الأذان تلقائياً في أوقات الصلوات الخمس ($_cityName)',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: _adhanConfig.enabled,
                onChanged: (val) => _updateAdhanConfig(
                  _adhanConfig.copyWith(enabled: val),
                ),
                activeTrackColor: AppColors.primary,
              ),
            ],
          ),
        ),
        if (_adhanConfig.enabled) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(
                  CupertinoIcons.volume_up,
                  size: 19,
                  color: goldAccent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'صوت أذان عالٍ (قناة المنبّه)',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        'يرفع الصوت عبر قناة التنبيه ليُسمع بوضوح تام',
                        style: TextStyle(fontSize: 11, color: textSecondary),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _adhanConfig.loudMode,
                  onChanged: (val) => _updateAdhanConfig(
                    _adhanConfig.copyWith(loudMode: val),
                  ),
                  activeTrackColor: AppColors.primary,
                ),
              ],
            ),
          ),
          if (!kIsWeb &&
              defaultTargetPlatform == TargetPlatform.android &&
              !_canExactAlarms)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: goldAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: goldAccent.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Icon(CupertinoIcons.exclamationmark_triangle_fill,
                      size: 18, color: goldAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'فعّل إذن المنبّه الدقيق ليشتغل الأذان في الثانية المحددة حتى والشاشة مغلقة.',
                      style: TextStyle(fontSize: 11.5, color: textPrimary),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await AdhanService.requestExactAlarmsPermission();
                      final ok = await AdhanService.canScheduleExactAlarms();
                      if (mounted) setState(() => _canExactAlarms = ok);
                    },
                    child: const Text('تفعيل'),
                  ),
                ],
              ),
            ),
          for (final prayer in PrayerId.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'أذان ${prayer.nameAr}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    _formatPrayerClock(_timeForPrayer(prayer)),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: goldAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  CupertinoSwitch(
                    value: _adhanConfig.prayers[prayer] ?? true,
                    onChanged: (val) {
                      final nextPrayers = Map<PrayerId, bool>.from(_adhanConfig.prayers)
                        ..[prayer] = val;
                      _updateAdhanConfig(
                        _adhanConfig.copyWith(prayers: nextPrayers),
                      );
                    },
                    activeTrackColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: ValueListenableBuilder<AdhanPlaybackState>(
              valueListenable: AdhanService.playbackNotifier,
              builder: (context, playback, _) {
                return Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: playback.isPlaying
                              ? AppColors.heritageBrown
                              : AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          if (playback.isPlaying) {
                            await AdhanService.stopAdhanNow();
                          } else {
                            await AdhanService.playAdhanNow(
                              prayerName: 'تجريبي',
                              cityName: _cityName,
                            );
                          }
                        },
                        icon: Icon(
                          playback.isPlaying
                              ? CupertinoIcons.stop_circle_fill
                              : CupertinoIcons.play_circle_fill,
                          size: 18,
                        ),
                        label: Text(
                          playback.isPlaying ? 'إيقاف الأذان' : 'تجربة الأذان الآن',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            isDark ? AppColors.darkGold : AppColors.primary,
                        side: BorderSide(
                          color: goldAccent.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        await AdhanService.scheduleTestAdhan(seconds: 5);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'سيصدح الأذان تلقائياً بعد 5 ثوانٍ (يمكنك إغلاق الشاشة للتجربة).',
                            ),
                            backgroundColor: AppColors.primary,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(CupertinoIcons.timer, size: 17),
                      label: const Text(
                        'بعد ٥ ث',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReminderRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String time,
    required bool enabled,
    required ValueChanged<bool> onToggle,
    required VoidCallback onTimeTap,
    required VoidCallback onTestTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        children: [
          Row(
            children: [
              YemeniStarBadge(
                size: 44,
                fillColor: iconColor.withValues(alpha: isDark ? 0.18 : 0.11),
                borderColor: goldAccent.withValues(alpha: 0.42),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: enabled,
                onChanged: onToggle,
                activeTrackColor: AppColors.primary,
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
            child: enabled
                ? Padding(
                    padding: const EdgeInsets.only(top: 12, right: 56),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              onTap: onTimeTap,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: goldAccent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: goldAccent.withValues(alpha: 0.4),
                                    width: 0.7,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      CupertinoIcons.clock,
                                      size: 15,
                                      color: isDark ? AppColors.darkGold : AppColors.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      formatArabicTime(time),
                                      style: TextStyle(
                                        color: isDark
                                            ? AppColors.darkGold
                                            : AppColors.primaryDark,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              onPressed: onTestTap,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.bell_circle,
                                    size: 16,
                                    color: isDark ? AppColors.darkGold : AppColors.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'تجربة',
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? AppColors.darkGold : AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
