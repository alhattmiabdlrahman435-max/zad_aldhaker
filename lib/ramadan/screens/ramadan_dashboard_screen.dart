import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../utils/hijri_utils.dart';
import '../../widgets/ios_components.dart';
import '../../widgets/ios_glass_tab_bar.dart';
import '../../widgets/yemeni_ornaments.dart';
import '../data/ramadan_content_data.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../widgets/ramadan_share_cards.dart';
import 'ramadan_adhkar_qibla_screen.dart';
import 'ramadan_calendar_eid_screen.dart';
import 'ramadan_charity_screen.dart';
import 'ramadan_fasting_screen.dart';
import 'ramadan_imsakiyah_screen.dart';
import 'ramadan_khatma_screen.dart';
import 'ramadan_last_ten_screen.dart';
import 'ramadan_meals_screen.dart';
import 'ramadan_worship_screen.dart';

class RamadanDashboardScreen extends StatefulWidget {
  final bool isTabRoot;
  final VoidCallback? onOpenSettings;

  const RamadanDashboardScreen({
    super.key,
    this.isTabRoot = false,
    this.onOpenSettings,
  });

  @override
  State<RamadanDashboardScreen> createState() => _RamadanDashboardScreenState();
}

class _RamadanDashboardScreenState extends State<RamadanDashboardScreen> {
  RamadanSettings _settings = const RamadanSettings();
  RamadanContextInfo? _ctx;
  PrayerTimesDay? _todayPrayers;
  double _dailyPct = 0.0;
  KhatmaPlan? _activeKhatma;
  FastingRecord? _todayFasting;
  NightWorshipRecord _todayNight =
      const NightWorshipRecord(ramadanYear: 1447, dayNumber: 1);
  double _totalCharity = 0.0;
  int _waterCups = 0;
  bool _loading = true;
  String? _loadError;
  Timer? _timer;

  static String _todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    ramadanDataChangedNotifier.addListener(_load);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    ramadanDataChangedNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = await RamadanDatabase.getInstance();
      final settings = await db.getSettings();
      final ctx = PrayerCalculator.getRamadanContext(settings);
      final prayers = PrayerCalculator.calculateForDate(
        DateTime.now(),
        settings,
        ramadanDay: ctx.ramadanDay,
      );
      final pct = await db.getDailyCompletionPercent(_todayIso());
      final khatmas = await db.getKhatmaPlans();
      final activeKhatma =
          khatmas.where((k) => k.status == KhatmaStatus.active).firstOrNull;
      final fastingMap = await db.getFastingRecordsForYear(ctx.ramadanYear);
      final night = await db.getNightWorship(ctx.ramadanYear, ctx.ramadanDay);
      final charity = await db.getCharityRecords(ctx.ramadanYear);
      final meals = await db.getMealLog(_todayIso());

      if (!mounted) return;
      setState(() {
        _settings = settings;
        _ctx = ctx;
        _todayPrayers = prayers;
        _dailyPct = pct;
        _activeKhatma = activeKhatma;
        _todayFasting = fastingMap[ctx.ramadanDay];
        _todayNight = night;
        _totalCharity = charity.fold(0.0, (s, c) => s + c.amount);
        _waterCups = meals.waterCups;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError =
            'تعذر فتح قاعدة البيانات المحلية. إذا قمت بعمل Hot Restart بعد التحديث، يرجى إيقاف التطبيق وإعادة تشغيله بالكامل.\n($e)';
      });
    }
  }

  void _push(Widget screen) {
    Navigator.of(context, rootNavigator: true)
        .push(CupertinoPageRoute(builder: (_) => screen))
        .then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;
    final prayers = _todayPrayers;

    String countdownLabel = 'المتبقي للإفطار';
    Duration countdown = Duration.zero;
    if (prayers != null) {
      final now = DateTime.now();
      if (now.isBefore(prayers.fajr)) {
        countdownLabel = 'المتبقي للفجر (نهاية السحور)';
        countdown = prayers.fajr.difference(now);
      } else if (now.isBefore(prayers.maghrib)) {
        countdownLabel = 'المتبقي للإفطار (المغرب)';
        countdown = prayers.maghrib.difference(now);
      } else {
        countdownLabel = 'المتبقي لفجر الغد';
        countdown = prayers.fajr.add(const Duration(days: 1)).difference(now);
      }
    }

    final duaToday = RamadanContentData.ramadanDuas[
        ((ctx?.ramadanDay ?? 1) - 1) % RamadanContentData.ramadanDuas.length];

    final bottomPad = widget.isTabRoot ? iosTabBarBottomInset(context) : 28.0;

    final worshipGroup = <Widget>[
      if (_settings.showFastingCard)
        _GroupedHubRow(
          icon: CupertinoIcons.checkmark_shield_fill,
          color: AppColors.success,
          title: 'متابعة الصيام والقضاء',
          subtitle: 'حالة اليوم: ${_fastingLabel(_todayFasting?.status)}',
          onTap: () => _push(const RamadanFastingScreen()),
        ),
      if (_settings.showKhatmaCard)
        _GroupedHubRow(
          icon: CupertinoIcons.book_fill,
          color: AppColors.primary,
          title: 'ختمة القرآن الكريم',
          subtitle: _activeKhatma != null
              ? '${_activeKhatma!.title}: ${(_activeKhatma!.completionPercent * 100).round()}% (${_activeKhatma!.completedPages}/${_activeKhatma!.totalPages})'
              : 'أنشئ خطة 30 أو 15 أو 10 أيام',
          onTap: () => _push(const RamadanKhatmaScreen()),
        ),
      if (_settings.showWorshipCard)
        _GroupedHubRow(
          icon: CupertinoIcons.check_mark_circled_solid,
          color: AppColors.secondary,
          title: 'برنامج العبادات اليومي',
          subtitle:
              'متابعة الصلوات والأذكار والسنن (${(_dailyPct * 100).round()}%)',
          onTap: () => _push(const RamadanWorshipScreen(initialTab: 0)),
        ),
      if (_settings.showNightPrayerCard)
        _GroupedHubRow(
          icon: CupertinoIcons.moon_stars_fill,
          color: AppColors.evening,
          title: 'التراويح والقيام والوتر',
          subtitle:
              'تراويح: ${_todayNight.tarawihDone ? "✓" : "—"}  •  قيام: ${_todayNight.qiyamDone ? "✓" : "—"}  •  وتر: ${_todayNight.witrDone ? "✓" : "—"}',
          onTap: () => _push(const RamadanWorshipScreen(initialTab: 1)),
        ),
    ];

    final spiritualGroup = <Widget>[
      _GroupedHubRow(
        icon: CupertinoIcons.sparkles,
        color: goldAccent,
        title: 'العشر الأواخر وليلة القدر',
        subtitle: 'الليالي الوترية، الاعتكاف، والأدعية الثابتة',
        onTap: () => _push(const RamadanLastTenScreen()),
      ),
      _GroupedHubRow(
        icon: CupertinoIcons.book_fill,
        color: AppColors.secondary,
        title: 'أدعية رمضان المأثورة',
        subtitle: 'أدعية الإفطار والسحور والقيام وليلة القدر',
        onTap: () => _push(const RamadanAdhkarQiblaScreen()),
      ),
      if (_settings.showChallengesCard)
        _GroupedHubRow(
          icon: CupertinoIcons.flame_fill,
          color: goldAccent,
          title: 'تحديات رمضان الشخصية',
          subtitle: 'متابعة الالتزام والتحفيز الذاتي',
          onTap: () => _push(const RamadanWorshipScreen(initialTab: 2)),
        ),
    ];

    final lifestyleGroup = <Widget>[
      if (_settings.showMealsCard)
        _GroupedHubRow(
          icon: CupertinoIcons.drop_fill,
          color: const Color(0xFF286B8C),
          title: 'السحور والإفطار والماء',
          subtitle: 'شرب الماء اليوم: $_waterCups كوب • أفكار وجبات وتجهيزات',
          onTap: () => _push(const RamadanMealsScreen()),
        ),
      if (_settings.showCharityCard)
        _GroupedHubRow(
          icon: CupertinoIcons.heart_fill,
          color: AppColors.heritageBrown,
          title: 'الصدقة والزكاة',
          subtitle:
              'المسجل هذا الشهر: ${_totalCharity.toStringAsFixed(0)} • حاسبة الزكاة',
          onTap: () => _push(const RamadanCharityScreen()),
        ),
      _GroupedHubRow(
        icon: CupertinoIcons.calendar,
        color: AppColors.primary,
        title: 'التقويم الرمضاني وعيد الفطر',
        subtitle: 'جدول 30 يوماً، التكبيرات، وتجهيزات عيد الفطر',
        onTap: () => _push(const RamadanCalendarEidScreen()),
      ),
      _GroupedHubRow(
        icon: CupertinoIcons.clock_fill,
        color: AppColors.primary,
        title: 'إمساكية رمضان ومواقيت الصلاة',
        subtitle: 'جدول الشهر كاملاً لمدينة ${_settings.cityName}',
        onTap: () => _push(const RamadanImsakiyahScreen()),
      ),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'بوابة رمضان',
            automaticallyImplyLeading: !widget.isTabRoot,
            leading: widget.isTabRoot
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.pop(context),
                    child: Icon(
                      CupertinoIcons.chevron_forward,
                      color: isDark ? AppColors.darkGold : AppColors.primary,
                      size: 22,
                    ),
                  ),
            trailing: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              onPressed: () {
                showShareCardPreviewSheet(
                  context: context,
                  title: 'بطاقة إنجاز اليوم',
                  fileName: 'ramadan_day_${ctx?.ramadanDay ?? 1}',
                  shareMessage: 'ملخص إنجاز يومي في رمضان',
                  cardContent: SanaaShareCardFrame(
                    badge:
                        'اليوم ${ctx?.ramadanDay ?? 1} من رمضان • ${_settings.cityName}',
                    headline: 'إنجاز اليوم: ${(_dailyPct * 100).round()}%',
                    body: 'الصيام: ${_fastingLabel(_todayFasting?.status)}\n'
                        'التراويح: ${_todayNight.tarawihDone ? "تمت ✓" : "—"}  •  القيام: ${_todayNight.qiyamDone ? "تم ✓" : "—"}\n'
                        'الختمة: ${_activeKhatma != null ? "${(_activeKhatma!.completionPercent * 100).round()}%" : "ابدأ ختمتك"}',
                    footer: 'زاد الذاكر — أذكار المسلم',
                  ),
                );
              },
              child: Icon(
                CupertinoIcons.share,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 20,
              ),
            ),
          ),
          if (_loadError != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.exclamationmark_triangle_fill,
                        size: 42,
                        color: AppColors.accent,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13.5, height: 1.6),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _loading = true;
                            _loadError = null;
                          });
                          _load();
                        },
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (_loading || ctx == null || prayers == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(18, 14, 18, bottomPad),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                          /// Eid Greeting Banner
                          if (ctx.isEidWindow)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: goldAccent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: goldAccent),
                              ),
                              child: Row(
                                children: [
                                  Icon(CupertinoIcons.sparkles,
                                      color: goldAccent, size: 28),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'عيد فطر مبارك — تقبل الله منا ومنكم!',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                        Text(
                                          'اضغط لعرض تكبيرات العيد وآدابه وتهنئة العيد.',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => _push(
                                      const RamadanCalendarEidScreen(initialTab: 1),
                                    ),
                                    child: const Text('العيد'),
                                  ),
                                ],
                              ),
                            ),

                          /// Last 10 Nights Special Banner
                          if (ctx.isLastTenNights)
                            GestureDetector(
                              onTap: () => _push(const RamadanLastTenScreen()),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.heritageBrown.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: goldAccent),
                                ),
                                child: Row(
                                  children: [
                                    Icon(CupertinoIcons.moon_stars_fill,
                                        color: goldAccent),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'العشر الأواخر — الليلة ${ctx.ramadanDay} ${ctx.isOddNight ? "(ليلة وترية)" : ""} • اضغط لمتابعة القيام والدعاء',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                    const Icon(CupertinoIcons.chevron_back, size: 15),
                                  ],
                                ),
                              ),
                            ),

                          /// 1. Main Ramadan Countdown & Prayer Times Hero Card
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isDark
                                      ? [const Color(0xFF133329), const Color(0xFF0D201A)]
                                      : [AppColors.primary, AppColors.secondary],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                ),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: goldAccent.withValues(alpha: 0.5),
                                ),
                              ),
                              child: Stack(
                                children: [
                                  const YemeniQamariyaBackdrop(
                                    color: AppColors.goldLight,
                                    opacity: 0.11,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.accent
                                                    .withValues(alpha: 0.24),
                                                borderRadius: BorderRadius.circular(16),
                                                border: Border.all(
                                                  color: AppColors.accent
                                                      .withValues(alpha: 0.5),
                                                ),
                                              ),
                                              child: Text(
                                                ctx.isRamadanByDate
                                                    ? 'اليوم ${ctx.ramadanDay} من ${ctx.ramadanLength}'
                                                    : 'استعداداً لرمضان (${ctx.daysUntilRamadan} يوماً)',
                                                style: const TextStyle(
                                                  color: AppColors.goldLight,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              HijriDate.formatGregorian(ctx.gregorian),
                                              style: TextStyle(
                                                color:
                                                    Colors.white.withValues(alpha: 0.85),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        Center(
                                          child: Column(
                                            children: [
                                              Text(
                                                countdownLabel,
                                                style: const TextStyle(
                                                  color: AppColors.goldLight,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                PrayerCalculator.formatCountdown(
                                                    countdown),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 34,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 1.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceAround,
                                          children: [
                                            _HeroTimeCell(
                                              'الإمساك',
                                              PrayerCalculator.formatTime12Ar(
                                                  prayers.imsak),
                                            ),
                                            _HeroTimeCell(
                                              'الفجر',
                                              PrayerCalculator.formatTime12Ar(
                                                  prayers.fajr),
                                            ),
                                            _HeroTimeCell(
                                              'المغرب (الإفطار)',
                                              PrayerCalculator.formatTime12Ar(
                                                  prayers.maghrib),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          /// 2. Daily Progress Bar
                          Container(
                            padding: const EdgeInsets.all(15),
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
                                    const Text(
                                      'نسبة إنجاز أهداف اليوم',
                                      style: TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      '${(_dailyPct * 100).round()}%',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: isDark
                                            ? AppColors.darkGold
                                            : AppColors.primary,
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
                                    backgroundColor: isDark
                                        ? AppColors.darkBorder
                                        : AppColors.surfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          /// 3. Organized Categorized Groups
                          if (worshipGroup.isNotEmpty) ...[
                            const _GroupHeader('الصيام والعبادات والقرآن'),
                            IosInsetGroup(children: worshipGroup),
                            const SizedBox(height: 18),
                          ],

                          const _GroupHeader('الليالي المباركة والأذكار'),
                          IosInsetGroup(children: spiritualGroup),
                          const SizedBox(height: 18),

                          if (lifestyleGroup.isNotEmpty) ...[
                            const _GroupHeader('المائدة والصدقة والإمساكية'),
                            IosInsetGroup(children: lifestyleGroup),
                            const SizedBox(height: 18),
                          ],

                          /// 4. Dua of the Day
                          Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: goldAccent.withValues(alpha: 0.45),
                                width: 0.7,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'دعاء اليوم • ${duaToday.title}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: goldAccent,
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () =>
                                          _push(const RamadanAdhkarQiblaScreen()),
                                      child: Text(
                                        'كل الأدعية',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isDark
                                              ? AppColors.darkGold
                                              : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  duaToday.text,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    height: 1.7,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${duaToday.source} (${duaToday.grade})',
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
                        ],
                      ),
                    ),
                  ),
        ],
      ),
    );
  }

  String _fastingLabel(FastingStatus? s) {
    switch (s) {
      case FastingStatus.fasting:
        return 'صائم';
      case FastingStatus.notFasting:
        return 'غير صائم';
      case FastingStatus.qada:
        return 'قضاء';
      case FastingStatus.unselected:
      case null:
        return 'لم يُحدد بعد';
    }
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  const _GroupHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _HeroTimeCell extends StatelessWidget {
  final String label;
  final String time;

  const _HeroTimeCell(this.label, this.time);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.goldLight.withValues(alpha: 0.9),
            fontSize: 10.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          time,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _GroupedHubRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _GroupedHubRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              YemeniStarBadge(
                size: 40,
                fillColor: color.withValues(alpha: isDark ? 0.18 : 0.11),
                borderColor: goldAccent.withValues(alpha: 0.45),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      subtitle,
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
              Icon(
                CupertinoIcons.chevron_back,
                size: 15,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
