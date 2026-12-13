import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/home_screen.dart';
import 'screens/prayer_monitor_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/zekr_details_screen.dart';
import 'screens/onboarding_screen.dart';
import 'ramadan/models/ramadan_models.dart';
import 'ramadan/screens/ramadan_dashboard_screen.dart';
import 'ramadan/services/prayer_calculator.dart';
import 'ramadan/services/ramadan_database.dart';
import 'ramadan/services/ramadan_notification_service.dart';
import 'seasons/dhul_hijjah_dashboard_screen.dart';
import 'seasons/year_round_dashboard_screen.dart';
import 'theme/app_theme.dart';
import 'services/adhan_service.dart';
import 'services/storage_service.dart';
import 'services/notification_service.dart';
import 'widgets/ios_glass_tab_bar.dart';
import 'data/morning_adhkar.dart';
import 'data/evening_adhkar.dart';
import 'data/tasbeeh_adhkar.dart';
import 'models/zekr_model.dart';

final ValueNotifier<ThemeMode> appThemeNotifier = ValueNotifier<ThemeMode>(ThemeMode.light);
final ValueNotifier<double> appFontSizeScaleNotifier = ValueNotifier<double>(1.0);
final ValueNotifier<bool> appHapticsNotifier = ValueNotifier<bool>(true);
final ValueNotifier<bool> appOnboardingSeenNotifier = ValueNotifier<bool>(true);
final ValueNotifier<ActiveSeason> appActiveSeasonNotifier =
    ValueNotifier<ActiveSeason>(
  PrayerCalculator.getRamadanContext(const RamadanSettings()).activeSeason,
);

/// Notifier incremented whenever favorites/progress data changes or tab switches,
/// allowing kept-alive screens in IndexedStack to refresh seamlessly without flicker.
final ValueNotifier<int> appDataRefreshNotifier = ValueNotifier<int>(0);

/// Global navigator key for deep linking from notifications
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  StorageService? storage;
  try {
    storage = await StorageService.getInstance();
  } catch (e) {
    debugPrint('Failed to initialize StorageService: $e');
  }

  if (storage != null) {
    appThemeNotifier.value = storage.isDarkMode() ? ThemeMode.dark : ThemeMode.light;
    appFontSizeScaleNotifier.value = storage.getFontSizeScale();
    appHapticsNotifier.value = storage.isHapticsEnabled();
    appOnboardingSeenNotifier.value = storage.hasSeenOnboarding();
  }

  try {
    final db = await RamadanDatabase.getInstance();
    final rSettings = await db.getSettings();
    appActiveSeasonNotifier.value =
        PrayerCalculator.getRamadanContext(rSettings).activeSeason;
  } catch (e) {
    debugPrint('Failed to load initial season mode: $e');
  }

  runApp(const MuslimAdhkarApp());

  // Initialize notifications asynchronously in background and refresh today's prayer reminders
  unawaited(Future(() async {
    try {
      final notificationService = await NotificationService.getInstance();
      await notificationService.init();
      await RamadanNotificationService.rescheduleAll(
        requestPermissionIfNeeded: false,
      );
    } catch (e) {
      debugPrint('Failed to initialize NotificationService: $e');
    }
  }));
}

class MuslimAdhkarApp extends StatelessWidget {
  const MuslimAdhkarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeNotifier,
      builder: (context, themeMode, _) {
        final isDark = themeMode == ThemeMode.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: isDark ? AppTheme.darkOverlay : AppTheme.lightOverlay,
          child: MaterialApp(
            title: 'زاد الذاكر — أذكار المسلم',
            debugShowCheckedModeBanner: false,
            navigatorKey: navigatorKey,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            home: ValueListenableBuilder<bool>(
              valueListenable: appOnboardingSeenNotifier,
              builder: (context, seen, _) {
                return seen ? const MainWrapper() : const OnboardingScreen();
              },
            ),
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              return Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              );
            },
          ),
        );
      },
    );
  }
}

class MainWrapper extends StatefulWidget {
  const MainWrapper({super.key});

  @override
  State<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends State<MainWrapper> {
  int _selectedIndex = 0;
  StreamSubscription<String>? _notificationSubscription;
  StreamSubscription<String>? _adhanTapSubscription;
  final ValueNotifier<int> _progressSegmentNotifier = ValueNotifier<int>(1);

  late final List<GlobalKey<NavigatorState>> _tabNavigatorKeys;
  late final Map<ActiveSeason, GlobalKey<NavigatorState>> _seasonNavigatorKeys;

  static IosTabItem _seasonTabItem(ActiveSeason season) {
    switch (season) {
      case ActiveSeason.ramadan:
        return const IosTabItem(
          icon: CupertinoIcons.moon_stars,
          activeIcon: CupertinoIcons.moon_stars_fill,
          label: 'رمضان',
        );
      case ActiveSeason.dhulHijjah:
        return const IosTabItem(
          icon: CupertinoIcons.sparkles,
          activeIcon: CupertinoIcons.sparkles,
          label: 'ذي الحجة',
        );
      case ActiveSeason.yearRound:
        return const IosTabItem(
          icon: CupertinoIcons.sun_max,
          activeIcon: CupertinoIcons.sun_max_fill,
          label: 'العبادات',
        );
    }
  }

  List<IosTabItem> _buildTabItems(ActiveSeason season) => [
        const IosTabItem(
          icon: CupertinoIcons.house,
          activeIcon: CupertinoIcons.house_fill,
          label: 'الرئيسية',
        ),
        _seasonTabItem(season),
        const IosTabItem(
          icon: CupertinoIcons.clock,
          activeIcon: CupertinoIcons.clock_fill,
          label: 'الصلاة',
        ),
        const IosTabItem(
          icon: CupertinoIcons.chart_bar,
          activeIcon: CupertinoIcons.chart_bar_fill,
          label: 'تقدمي',
        ),
        const IosTabItem(
          icon: CupertinoIcons.ellipsis_circle,
          activeIcon: CupertinoIcons.ellipsis_circle_fill,
          label: 'المزيد',
        ),
      ];

  @override
  void initState() {
    super.initState();
    _tabNavigatorKeys = List.generate(5, (_) => GlobalKey<NavigatorState>());
    _seasonNavigatorKeys = {
      for (final season in ActiveSeason.values) season: GlobalKey<NavigatorState>(),
    };
    ramadanDataChangedNotifier.addListener(_syncSeasonFromDb);
    _syncSeasonFromDb();

    _notificationSubscription =
        NotificationService.onNotificationTap.listen(_handleNotificationPayload);
    _adhanTapSubscription =
        AdhanService.onAdhanNotificationTap.listen(_handleNotificationPayload);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final launchPayload = NotificationService.launchPayload;
      if (launchPayload != null) {
        NotificationService.launchPayload = null;
        _handleNotificationPayload(launchPayload);
      }
      unawaited(
        AdhanService.consumeLaunchPayload().then((p) {
          if (p != null && p.isNotEmpty) {
            _handleNotificationPayload(p);
          }
        }),
      );
    });
  }

  Future<void> _syncSeasonFromDb() async {
    try {
      final db = await RamadanDatabase.getInstance();
      final s = await db.getSettings();
      final active = PrayerCalculator.getRamadanContext(s).activeSeason;
      if (appActiveSeasonNotifier.value != active) {
        appActiveSeasonNotifier.value = active;
      }
    } catch (_) {
      // Safe fallback when SQLite is unavailable
    }
  }

  GlobalKey<NavigatorState> _navKeyForTab(int index, ActiveSeason season) {
    if (index == 1) return _seasonNavigatorKeys[season]!;
    return _tabNavigatorKeys[index];
  }

  void _switchToTab(int index) {
    if (_selectedIndex == index) {
      // Apple HIG: tapping active tab pops its stack back to root
      _navKeyForTab(index, appActiveSeasonNotifier.value)
          .currentState
          ?.popUntil((route) => route.isFirst);
    } else {
      setState(() {
        _selectedIndex = index;
      });
    }
    if (index == 0 || index == 1 || index == 2 || index == 3) {
      appDataRefreshNotifier.value++;
    }
  }

  @override
  void dispose() {
    _progressSegmentNotifier.dispose();
    ramadanDataChangedNotifier.removeListener(_syncSeasonFromDb);
    _notificationSubscription?.cancel();
    _adhanTapSubscription?.cancel();
    super.dispose();
  }

  void _handleNotificationPayload(String payload) {
    debugPrint('Handling notification payload: $payload');

    if (payload.startsWith('adhan_')) {
      _switchToTab(2);
      final key = payload.substring('adhan_'.length);
      final nameMap = {
        'fajr': 'الفجر',
        'dhuhr': 'الظهر',
        'asr': 'العصر',
        'maghrib': 'المغرب',
        'isha': 'العشاء',
        'test': 'الظهر',
      };
      if (!AdhanService.playbackNotifier.value.isPlaying) {
        unawaited(
          AdhanService.playAdhanNow(
            prayerName: nameMap[key] ?? 'الصلاة',
            prayerKey: key,
          ),
        );
      }
      return;
    }
    if (payload.startsWith('prayer_monitor_')) {
      _switchToTab(2);
      return;
    }
    if (payload.startsWith('ramadan_')) {
      _switchToTab(1);
      return;
    }

    List<ZekrModel>? targetList;

    switch (payload) {
      case 'morning':
        targetList = morningAdhkar;
        break;
      case 'evening':
        targetList = eveningAdhkar;
        break;
      case 'custom':
        targetList = tasbeehAdhkar;
        break;
      default:
        debugPrint('Unknown notification payload: $payload');
        return;
    }

    navigatorKey.currentState?.push(
      CupertinoPageRoute(
        builder: (_) => ZekrDetailsScreen(
          fullAdhkarList: targetList!,
          initialIndex: 0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final currentNav = _navKeyForTab(
          _selectedIndex,
          appActiveSeasonNotifier.value,
        ).currentState;
        if (currentNav != null && currentNav.canPop()) {
          currentNav.pop();
        } else if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        } else {
          await SystemNavigator.pop();
        }
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: appHapticsNotifier,
        builder: (context, hapticsEnabled, _) {
          return ValueListenableBuilder<ActiveSeason>(
            valueListenable: appActiveSeasonNotifier,
            builder: (context, activeSeason, _) {
              final tabItems = _buildTabItems(activeSeason);
              final Widget seasonalTabRoot = switch (activeSeason) {
                ActiveSeason.ramadan => RamadanDashboardScreen(
                    isTabRoot: true,
                    onOpenSettings: () => _switchToTab(4),
                  ),
                ActiveSeason.dhulHijjah => DhulHijjahDashboardScreen(
                    isTabRoot: true,
                    onOpenSettings: () => _switchToTab(4),
                  ),
                ActiveSeason.yearRound => YearRoundDashboardScreen(
                    isTabRoot: true,
                    onOpenSettings: () => _switchToTab(4),
                    onOpenPrayerTab: () => _switchToTab(2),
                  ),
              };
              final tabRoots = [
                HomeScreen(onNavigateToTab: _switchToTab),
                seasonalTabRoot,
                PrayerMonitorScreen(
                  onOpenReports: () {
                    _progressSegmentNotifier.value = 0;
                    _switchToTab(3);
                  },
                ),
                ProgressScreen(activeSegmentNotifier: _progressSegmentNotifier),
                SettingsScreen(onBrowseHome: () => _switchToTab(0)),
              ];

              return Scaffold(
                extendBody: true,
                body: Stack(
                  children: [
                    IndexedStack(
                      index: _selectedIndex,
                      children: List.generate(tabRoots.length, (i) {
                        return TickerMode(
                          enabled: i == _selectedIndex,
                          child: Navigator(
                            key: _navKeyForTab(i, activeSeason),
                            onGenerateRoute: (_) => CupertinoPageRoute(
                              builder: (_) => tabRoots[i],
                            ),
                          ),
                        );
                      }),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IosLiquidGlassTabBar(
                        items: tabItems,
                        currentIndex: _selectedIndex,
                        onTap: _switchToTab,
                        hapticsEnabled: hapticsEnabled,
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      left: 16,
                      right: 16,
                      child: ValueListenableBuilder<AdhanPlaybackState>(
                        valueListenable: AdhanService.playbackNotifier,
                        builder: (context, playback, _) {
                          if (!playback.isPlaying) return const SizedBox.shrink();
                          final label = playback.prayerName?.isNotEmpty == true
                              ? 'أذان ${playback.prayerName} يصدح الآن'
                              : 'الأذان يصدح الآن';
                          return Material(
                            color: Colors.transparent,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A2E1C),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFD4AF37),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.25),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    CupertinoIcons.speaker_3_fill,
                                    color: Color(0xFFD4AF37),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      backgroundColor: const Color(0xFF7B3F00),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 6),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: AdhanService.stopAdhanNow,
                                    icon: const Icon(
                                      CupertinoIcons.stop_fill,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'إيقاف',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
