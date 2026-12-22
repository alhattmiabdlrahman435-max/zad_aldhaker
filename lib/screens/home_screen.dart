import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../models/prayer_tracker_models.dart';
import '../models/zekr_model.dart';
import '../ramadan/models/ramadan_models.dart';
import '../quran/screens/quran_hub_screen.dart';
import '../ramadan/screens/ramadan_adhkar_qibla_screen.dart';
import 'favorites_screen.dart';
import 'qibla_compass_screen.dart';
import '../ramadan/screens/ramadan_charity_screen.dart';
import '../ramadan/screens/ramadan_fasting_screen.dart';
import '../ramadan/screens/ramadan_imsakiyah_screen.dart';
import '../ramadan/screens/ramadan_khatma_screen.dart';
import '../ramadan/screens/ramadan_worship_screen.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/services/ramadan_notification_service.dart';
import '../ramadan/widgets/ramadan_share_cards.dart';
import '../services/prayer_tracker_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../utils/arabic_utils.dart';
import '../utils/hijri_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/sanaa_home_hero.dart';
import '../widgets/section_card.dart';
import '../widgets/yemeni_ornaments.dart';
import 'asma_husna_screen.dart';
import 'hisn_almuslim_screen.dart';
import 'islamic_calendar_screen.dart';
import 'verified_duas_screen.dart';
import 'virtues_hadiths_screen.dart';
import 'reminders_screen.dart';
import 'settings_screen.dart';
import 'tasbeeh_screen.dart';
import 'zekr_details_screen.dart';
import '../data/morning_adhkar.dart';
import '../data/evening_adhkar.dart';
import '../data/sleep_adhkar.dart';
import '../data/wakeup_adhkar.dart';
import '../data/prayer_adhkar.dart';
import '../data/post_prayer_adhkar.dart';
import '../data/tasbeeh_adhkar.dart';
import '../data/prophet_adhkar.dart';
import '../data/jawame_adhkar.dart';
import '../data/quran_adhkar.dart';
import '../data/prophets_quran_adhkar.dart';
import '../data/misc_adhkar.dart';
import '../data/athan_adhkar.dart';
import '../data/mosque_adhkar.dart';
import '../data/wudu_adhkar.dart';
import '../data/house_adhkar.dart';
import '../data/toilet_adhkar.dart';
import '../data/food_drink_adhkar.dart';
import '../data/hajj_umrah_adhkar.dart';
import '../data/quran_completion_adhkar.dart';
import '../data/prayer_virtues_adhkar.dart';
import '../data/dhikr_virtues_adhkar.dart';
import '../data/surah_virtues_adhkar.dart';
import '../data/quran_virtues_adhkar.dart';
import '../data/deceased_adhkar.dart';
import '../data/ruqyah_adhkar.dart';

part 'home_screen_data.dart';
part 'home_screen_hero_part.dart';
part 'home_screen_sections_part.dart';
part 'home_screen_adhkar_part.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateToTab;

  const HomeScreen({super.key, this.onNavigateToTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _adhkarSectionKey = GlobalKey();
  final ValueNotifier<DateTime> _clockNotifier = ValueNotifier(DateTime.now());

  String _searchQuery = '';
  int _quoteOffset = 0;
  int _selectedCategoryIndex = 0;

  int _totalCompletions = 0;
  bool _completedToday = false;
  int _todayOnTimePrayers = 0;

  RamadanSettings _ramadanSettings = const RamadanSettings();
  RamadanContextInfo? _ramadanCtx;
  PrayerTimesDay? _todayPrayers;
  double _ramadanDailyPct = 0.0;
  double _khatmaPct = 0.0;
  int _enabledRemindersCount = 0;

  Timer? _clockTimer;
  late Map<String, String> _dailyQuote;
  Timer? _quoteTimer;

  void _refresh(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    appDataRefreshNotifier.addListener(_loadProgressSummary);
    ramadanDataChangedNotifier.addListener(_loadProgressSummary);
    _updateQuote();
    _initDefaultPrayers();
    _loadProgressSummary();

    _quoteTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      _updateQuote();
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _clockNotifier.value = DateTime.now();
    });
  }

  void _initDefaultPrayers() {
    _ramadanCtx = PrayerCalculator.getRamadanContext(_ramadanSettings);
    _todayPrayers = PrayerCalculator.calculateForDate(
      DateTime.now(),
      _ramadanSettings,
      ramadanDay: _ramadanCtx?.ramadanDay,
    );
  }

  @override
  void dispose() {
    _quoteTimer?.cancel();
    _clockTimer?.cancel();
    _clockNotifier.dispose();
    _scrollController.dispose();
    appDataRefreshNotifier.removeListener(_loadProgressSummary);
    ramadanDataChangedNotifier.removeListener(_loadProgressSummary);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProgressSummary() async {
    final storage = await StorageService.getInstance();
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    RamadanSettings rSettings = _ramadanSettings;
    RamadanContextInfo rCtx = PrayerCalculator.getRamadanContext(rSettings);
    PrayerTimesDay rPrayers = PrayerCalculator.calculateForDate(
      now,
      rSettings,
      ramadanDay: rCtx.ramadanDay,
    );
    double rPct = _ramadanDailyPct;
    double kPct = _khatmaPct;
    int remindersCount = 0;
    int todayOnTime = 0;

    if (storage.getMorningEnabled()) remindersCount++;
    if (storage.getEveningEnabled()) remindersCount++;
    if (storage.getCustomEnabled()) remindersCount++;

    try {
      final db = await RamadanDatabase.getInstance();
      final results = await Future.wait<dynamic>([
        db.getSettings(),
        db.getDailyCompletionPercent(todayStr),
        db.getKhatmaPlans(),
        db.getReminders(),
        PrayerTrackerService.isEarlyRemindersEnabled(),
        PrayerTrackerService.getRecordForIso(todayStr),
      ]);
      rSettings = results[0] as RamadanSettings;
      rCtx = PrayerCalculator.getRamadanContext(rSettings);
      rPrayers = PrayerCalculator.calculateForDate(
        now,
        rSettings,
        ramadanDay: rCtx.ramadanDay,
      );
      rPct = results[1] as double;
      final khatmas = results[2] as List<KhatmaPlan>;
      final activeK = khatmas
          .where((k) => k.status == KhatmaStatus.active)
          .firstOrNull;
      kPct = activeK?.completionPercent ?? 0.0;
      final reminders = results[3] as List<RamadanReminderConfig>;
      remindersCount += reminders.where((r) => r.enabled).length;
      if (results[4] as bool) remindersCount++;
      todayOnTime = (results[5] as DailyPrayerRecord).onTimeCount;
    } catch (_) {
      // Safe fallback when SQLite is unavailable
    }

    if (!mounted) return;
    setState(() {
      _totalCompletions = storage.getTotalCompletions();
      _completedToday = storage.getCompletionDates().contains(todayStr);
      _todayOnTimePrayers = todayOnTime;
      _ramadanSettings = rSettings;
      _ramadanCtx = rCtx;
      _todayPrayers = rPrayers;
      _ramadanDailyPct = rPct;
      _khatmaPct = kPct;
      _enabledRemindersCount = remindersCount;
    });
  }

  void _updateQuote() {
    final now = DateTime.now();
    final baseIndex = now.millisecondsSinceEpoch ~/ (1000 * 60 * 30);
    final index = (baseIndex + _quoteOffset) % _homeQuotes.length;
    setState(() {
      _dailyQuote = _homeQuotes[index];
    });
  }

  void _nextQuote() {
    _quoteOffset++;
    _updateQuote();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    final wasEmpty = _searchQuery.isEmpty;
    setState(() {
      _searchQuery = next;
    });
    if (wasEmpty && next.isNotEmpty && _scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.offset.clamp(0.0, 240.0));
        }
      });
    }
  }

  String get _timeGreeting {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 12) return 'أصبحنا وأصبح الملك لله';
    if (hour >= 12 && hour < 17) return 'طاب يومك بذكر الله';
    return 'أمسينا وأمسى الملك لله';
  }

  void _copyQuote() {
    Clipboard.setData(
      ClipboardData(text: '${_dailyQuote['text']} (${_dailyQuote['source']})'),
    );
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(
              CupertinoIcons.checkmark_circle_fill,
              color: Colors.white,
              size: 18,
            ),
            SizedBox(width: 8),
            Text('تم نسخ النفحة الإيمانية'),
          ],
        ),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openZekrList(List<ZekrModel> list, {int initialIndex = 0}) {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) =>
            ZekrDetailsScreen(fullAdhkarList: list, initialIndex: initialIndex),
      ),
    );
  }

  void _openTasbeeh() {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(builder: (_) => const TasbeehScreen()),
    );
  }

  void _openCustomScreen(String? key) {
    final Widget screen;
    switch (key) {
      case 'asma':
        screen = const AsmaHusnaScreen();
        break;
      case 'hisn':
        screen = const HisnAlmuslimScreen();
        break;
      case 'verified_duas':
        screen = const VerifiedDuasScreen();
        break;
      case 'virtues':
        screen = const VirtuesHadithsScreen();
        break;
      default:
        return;
    }
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(builder: (_) => screen),
    );
  }

  void _openCalendar() {
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(builder: (_) => const IslamicCalendarScreen()),
    );
  }

  Future<void> _quickPickCity() async {
    final selected = await SettingsScreen.showSearchableCityPicker(
      context,
      currentCityId: _ramadanSettings.cityId,
    );
    if (selected != null) {
      final updated = _ramadanSettings.copyWith(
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
        await RamadanNotificationService.rescheduleAll();
      } catch (_) {}
      await _loadProgressSummary();
    }
  }

  void _pushRoot(Widget screen) {
    Navigator.of(context, rootNavigator: true)
        .push(CupertinoPageRoute(builder: (_) => screen))
        .then((_) => _loadProgressSummary());
  }

  void _scrollToAdhkar() {
    final targetCtx = _adhkarSectionKey.currentContext;
    if (targetCtx != null) {
      Scrollable.ensureVisible(
        targetCtx,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else if (_scrollController.hasClients) {
      _scrollController.animateTo(
        520,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  static String _shortPrayerTime(DateTime dt) {
    final h = dt.hour;
    final m = dt.minute.toString().padLeft(2, '0');
    final displayH = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$displayH:$m';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final searchResults = _getSearchResults();
    final now = DateTime.now();
    final hijri = _ramadanCtx?.adjustedHijri ?? HijriDate.fromGregorian(now);
    final prayers = _todayPrayers ??
        PrayerCalculator.calculateForDate(now, _ramadanSettings);
    final topPad = MediaQuery.paddingOf(context).top;
    final activeSeason = _ramadanCtx?.activeSeason ?? ActiveSeason.yearRound;
    final inRamadan = activeSeason == ActiveSeason.ramadan;
    final inDhulHijjah = activeSeason == ActiveSeason.dhulHijjah;

    final String heroTitle;
    final String heroSubtitle;
    if (inRamadan) {
      heroTitle = 'رمضان كريم';
      heroSubtitle = 'تقبل الله منا ومنكم';
    } else if (inDhulHijjah) {
      if (_ramadanCtx?.isAdhaEidWindow == true) {
        heroTitle = 'عيد أضحى مبارك';
        heroSubtitle = 'تقبل الله منا ومنكم';
      } else if (_ramadanCtx?.isArafahDay == true) {
        heroTitle = 'يوم عرفة';
        heroSubtitle = 'خير الدعاء دعاء يوم عرفة';
      } else {
        heroTitle = 'عشر ذي الحجة';
        heroSubtitle = 'خير أيام الدنيا عند الله';
      }
    } else {
      heroTitle = 'زاد الذاكر';
      heroSubtitle = _timeGreeting;
    }

    final String progressCardTitle = inRamadan
        ? 'إنجازك في رمضان'
        : (inDhulHijjah ? 'إنجازك في العشر' : 'إنجازك اليومي');

    final double prayerShare = (_todayOnTimePrayers / 5.0).clamp(0.0, 1.0);
    final double basePct =
        (((_khatmaPct > 0 ? 1.0 : 0.0) +
                (_completedToday ? 1.0 : 0.0) +
                prayerShare) /
            3.0)
            .clamp(0.0, 1.0);
    final achievementPct = inRamadan && _ramadanDailyPct > 0
        ? _ramadanDailyPct
        : basePct;

    final formattedGregorian = HijriDate.formatGregorian(now);
    final gregParts = formattedGregorian.split('،');
    final weekdayName = gregParts.isNotEmpty ? gregParts.first.trim() : '';
    final dateOnlyGreg = gregParts.length > 1
        ? gregParts.sublist(1).join('،').trim()
        : formattedGregorian;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildHeroSliver(
              isDark: isDark,
              goldAccent: goldAccent,
              topPad: topPad,
              heroTitle: heroTitle,
              heroSubtitle: heroSubtitle,
              prayers: prayers,
            ),
            _buildDateBarSliver(
              isDark: isDark,
              weekdayName: weekdayName,
              hijri: hijri,
              dateOnlyGreg: dateOnlyGreg,
            ),
            if (_searchQuery.isEmpty) ...[
              _buildPrayerStripSliver(
                context: context,
                isDark: isDark,
                prayers: prayers,
              ),
              _buildAchievementSliver(
                isDark: isDark,
                goldAccent: goldAccent,
                progressCardTitle: progressCardTitle,
                achievementPct: achievementPct,
              ),
              _buildHeritageGridSliver(
                context: context,
                inRamadan: inRamadan,
                inDhulHijjah: inDhulHijjah,
              ),
              _buildDailyQuoteSliver(
                context: context,
                isDark: isDark,
                goldAccent: goldAccent,
                inRamadan: inRamadan,
              ),
            ],
            _buildSearchFieldSliver(
              context: context,
              isDark: isDark,
              goldAccent: goldAccent,
            ),
            if (_searchQuery.isEmpty) _buildCategoryTabsSliver(),
            if (_searchQuery.isNotEmpty)
              _buildSearchSliver(searchResults, isDark)
            else
              _buildCategorySliver(),
            SliverToBoxAdapter(
              child: SizedBox(height: iosTabBarBottomInset(context)),
            ),
          ],
        ),
      ),
    );
  }
}
