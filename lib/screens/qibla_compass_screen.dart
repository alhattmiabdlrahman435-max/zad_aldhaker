import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../main.dart';
import '../ramadan/data/ramadan_content_data.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/screens/ramadan_imsakiyah_screen.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/services/ramadan_notification_service.dart';
import '../services/qibla_compass_service.dart';
import '../theme/app_colors.dart';
import '../utils/hijri_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/qibla_compass_widget.dart';
import 'settings_screen.dart';

/// Dedicated Prayer Times & Live Qibla Compass screen.
class QiblaCompassScreen extends StatefulWidget {
  const QiblaCompassScreen({super.key});

  @override
  State<QiblaCompassScreen> createState() => _QiblaCompassScreenState();
}

class _QiblaCompassScreenState extends State<QiblaCompassScreen> {
  RamadanSettings _settings = const RamadanSettings();
  PrayerTimesDay _todayPrayers =
      PrayerCalculator.calculateForDate(DateTime.now(), const RamadanSettings());
  bool _detectingGps = false;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    ramadanDataChangedNotifier.addListener(_load);
    _load();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    ramadanDataChangedNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = await RamadanDatabase.getInstance();
      final s = await db.getSettings();
      if (!mounted) return;
      setState(() {
        _settings = s;
        _todayPrayers = PrayerCalculator.calculateForDate(DateTime.now(), s);
      });
    } catch (_) {
      // Safe fallback when SQLite is unavailable
    }
  }

  Future<void> _pickCity() async {
    final selected = await SettingsScreen.showSearchableCityPicker(
      context,
      currentCityId: _settings.cityId,
    );
    if (selected == null) return;
    final updated = _settings.copyWith(
      cityId: selected.id,
      cityName: selected.nameAr,
      latitude: selected.latitude,
      longitude: selected.longitude,
      timezoneOffset: selected.timezoneOffset,
      calculationMethod: selected.defaultMethod,
    );
    try {
      final db = await RamadanDatabase.getInstance();
      await db.saveSettings(updated);
      await RamadanNotificationService.rescheduleAll(
        requestPermissionIfNeeded: false,
      );
    } catch (_) {}
    await _load();
  }

  Future<void> _detectGps() async {
    if (_detectingGps) return;
    setState(() => _detectingGps = true);
    final res = await QiblaCompassService.detectCurrentLocation();
    if (!mounted) return;
    setState(() => _detectingGps = false);

    if (res.success && res.latitude != null && res.longitude != null) {
      final updated = _settings.copyWith(
        cityId: 'gps',
        cityName: 'موقعي الحالي (GPS)',
        latitude: res.latitude!,
        longitude: res.longitude!,
        timezoneOffset: res.timezoneOffset ?? _settings.timezoneOffset,
      );
      try {
        final db = await RamadanDatabase.getInstance();
        await db.saveSettings(updated);
        await RamadanNotificationService.rescheduleAll(
          requestPermissionIfNeeded: false,
        );
      } catch (_) {}
      await _load();
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.primary : AppColors.heritageBrown,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  ({String label, Duration remaining, int activeIndex}) _nextPrayer() {
    final list = [
      ('الفجر', _todayPrayers.fajr),
      ('الشروق', _todayPrayers.sunrise),
      ('الظهر', _todayPrayers.dhuhr),
      ('العصر', _todayPrayers.asr),
      ('المغرب', _todayPrayers.maghrib),
      ('العشاء', _todayPrayers.isha),
    ];
    for (int i = 0; i < list.length; i++) {
      if (_now.isBefore(list[i].$2)) {
        return (
          label: 'متبقي على ${list[i].$1}',
          remaining: list[i].$2.difference(_now),
          activeIndex: i,
        );
      }
    }
    return (
      label: 'متبقي على الفجر',
      remaining: _todayPrayers.fajr.add(const Duration(days: 1)).difference(_now),
      activeIndex: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final hijri = HijriDate.fromGregorian(
      _now.add(Duration(days: _settings.hijriOffsetDays)),
    );
    final next = _nextPrayer();
    final prayersList = [
      ('الفجر', _todayPrayers.fajr, CupertinoIcons.sunrise),
      ('الشروق', _todayPrayers.sunrise, CupertinoIcons.sun_haze),
      ('الظهر', _todayPrayers.dhuhr, CupertinoIcons.sun_max),
      ('العصر', _todayPrayers.asr, CupertinoIcons.sun_dust),
      ('المغرب', _todayPrayers.maghrib, CupertinoIcons.sunset),
      ('العشاء', _todayPrayers.isha, CupertinoIcons.moon_stars),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'المواقيت والقبلة',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 22,
              ),
            ),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () {
                Navigator.of(context, rootNavigator: true).push(
                  CupertinoPageRoute(
                    builder: (_) => const SettingsScreen(isPushed: true),
                  ),
                );
              },
              child: Icon(
                CupertinoIcons.slider_horizontal_3,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 20,
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.paddingOf(context).bottom + 36,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                /// 1. Location Selector & Optional GPS Bar
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickCity,
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                isDark ? AppColors.darkGold : AppColors.primary,
                            side: BorderSide(
                              color: goldAccent.withValues(alpha: 0.5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 10,
                            ),
                          ),
                          icon: const Icon(CupertinoIcons.building_2_fill, size: 16),
                          label: Text(
                            _settings.cityName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _detectingGps ? null : _detectGps,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 10,
                            ),
                          ),
                          icon: _detectingGps
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(CupertinoIcons.location_fill, size: 16),
                          label: const Text(
                            'موقعي (GPS)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                /// 2. Live Interactive Qibla Compass
                LiveQiblaCompassWidget(
                  latitude: _settings.latitude,
                  longitude: _settings.longitude,
                  locationLabel: _settings.cityName,
                  hapticsEnabled: appHapticsNotifier.value,
                ),

                const SizedBox(height: 16),

                /// 3. Today's Prayer Times Summary Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'مواقيت الصلاة اليوم',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${hijri.formatted} • ${RamadanContentData.calculationMethodNames[_settings.calculationMethod] ?? ""}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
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
                          const SizedBox(width: 8),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${next.label}: ${PrayerCalculator.formatCountdown(next.remaining)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? AppColors.darkGold
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: prayersList.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.55,
                        ),
                        itemBuilder: (context, i) {
                          final item = prayersList[i];
                          final active = i == next.activeIndex;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primary.withValues(
                                      alpha: isDark ? 0.28 : 0.10,
                                    )
                                  : (isDark
                                      ? AppColors.darkBackground
                                      : AppColors.background),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: active
                                    ? goldAccent
                                    : (isDark
                                        ? AppColors.darkBorder
                                        : AppColors.border),
                                width: active ? 1.2 : 0.7,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      item.$3,
                                      size: 13,
                                      color: active
                                          ? goldAccent
                                          : (isDark
                                              ? AppColors.darkTextSecondary
                                              : AppColors.primary),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      item.$1,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: active
                                            ? (isDark
                                                ? AppColors.darkGold
                                                : AppColors.primary)
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  PrayerCalculator.formatTime12Ar(item.$2),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context, rootNavigator: true).push(
                            CupertinoPageRoute(
                              builder: (_) => const RamadanImsakiyahScreen(
                                initialCurrentMonth: true,
                              ),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(CupertinoIcons.calendar, size: 17),
                        label: const Text('جدول مواقيت الشهر كاملاً'),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
