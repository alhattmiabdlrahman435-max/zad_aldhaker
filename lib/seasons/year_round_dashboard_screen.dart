import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../models/prayer_tracker_models.dart';
import '../ramadan/data/ramadan_content_data.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/screens/ramadan_charity_screen.dart';
import '../ramadan/screens/ramadan_khatma_screen.dart';
import '../ramadan/screens/ramadan_worship_screen.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/widgets/ramadan_share_cards.dart';
import '../screens/prayer_monitor_screen.dart';
import '../services/prayer_tracker_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/yemeni_ornaments.dart';

class YearRoundDashboardScreen extends StatefulWidget {
  final bool isTabRoot;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenPrayerTab;

  const YearRoundDashboardScreen({
    super.key,
    this.isTabRoot = false,
    this.onOpenSettings,
    this.onOpenPrayerTab,
  });

  @override
  State<YearRoundDashboardScreen> createState() =>
      _YearRoundDashboardScreenState();
}

class _YearRoundDashboardScreenState extends State<YearRoundDashboardScreen> {
  RamadanSettings _settings = const RamadanSettings();
  RamadanContextInfo? _ctx;
  DailyPrayerRecord _prayerRecord = DailyPrayerRecord.empty(_todayIso());
  Set<String> _sunanDone = <String>{};
  Set<String> _voluntaryFastingDates = <String>{};
  KhatmaPlan? _activeKhatma;
  double _totalCharity = 0.0;
  bool _loading = true;

  static String _todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    ramadanDataChangedNotifier.addListener(_load);
    appDataRefreshNotifier.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ramadanDataChangedNotifier.removeListener(_load);
    appDataRefreshNotifier.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final today = _todayIso();
      final db = await RamadanDatabase.getInstance();
      final settings = await db.getSettings();
      final ctx = PrayerCalculator.getRamadanContext(settings);
      final monthKey = '${ctx.adjustedHijri.year}_${ctx.adjustedHijri.month}';

      final results = await Future.wait<dynamic>([
        db.getDailyChecklistDone('yr_sunan', today),
        db.getVoluntaryFastingDates(monthKey),
        db.getKhatmaPlans(),
        db.getCharityRecords(ctx.adjustedHijri.year),
        PrayerTrackerService.getRecordForIso(today),
      ]);

      final sunan = results[0] as Set<String>;
      final volFast = results[1] as Set<String>;
      final khatmas = results[2] as List<KhatmaPlan>;
      final activeKhatma =
          khatmas.where((k) => k.status == KhatmaStatus.active).firstOrNull;
      final charity = results[3] as List<CharityRecord>;
      final prayerRec = results[4] as DailyPrayerRecord;

      if (!mounted) return;
      setState(() {
        _settings = settings;
        _ctx = ctx;
        _prayerRecord = prayerRec;
        _sunanDone = sunan;
        _voluntaryFastingDates = volFast;
        _activeKhatma = activeKhatma;
        _totalCharity = charity.fold(0.0, (s, c) => s + c.amount);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _push(Widget screen) {
    Navigator.of(context, rootNavigator: true)
        .push(CupertinoPageRoute(builder: (_) => screen))
        .then((_) => _load());
  }

  void _openPrayerTracker() {
    if (widget.onOpenPrayerTab != null) {
      widget.onOpenPrayerTab!();
    } else {
      _push(const PrayerMonitorScreen());
    }
  }

  bool _isSunnahItemDone(String key) {
    switch (key) {
      case 'yr_fajr_sunnah':
        return _prayerRecord.sunnahBeforeDone[PrayerId.fajr] ?? false;
      case 'yr_duha':
        return _prayerRecord.duhaDone;
      case 'yr_rawatib':
        return _prayerRecord.isBaitFilJannahComplete;
      case 'yr_witr':
        return _prayerRecord.witrDone;
      default:
        return _sunanDone.contains(key);
    }
  }

  Future<void> _toggleSunnah(String key) async {
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
    final today = _todayIso();
    switch (key) {
      case 'yr_fajr_sunnah':
        final fb = await PrayerTrackerService.togglePrayerSunnah(
          dateIso: today,
          prayer: PrayerId.fajr,
          isBefore: true,
        );
        if (mounted) setState(() => _prayerRecord = fb.record);
        return;
      case 'yr_duha':
        final fb = await PrayerTrackerService.toggleExtraNafila(
          dateIso: today,
          duha: !_prayerRecord.duhaDone,
        );
        if (mounted) setState(() => _prayerRecord = fb.record);
        return;
      case 'yr_witr':
        final fb = await PrayerTrackerService.toggleExtraNafila(
          dateIso: today,
          witr: !_prayerRecord.witrDone,
        );
        if (mounted) setState(() => _prayerRecord = fb.record);
        return;
      case 'yr_rawatib':
        _openPrayerTracker();
        return;
      default:
        final db = await RamadanDatabase.getInstance();
        final updated =
            await db.toggleDailyChecklistItem('yr_sunan', today, key);
        if (mounted) setState(() => _sunanDone = updated);
    }
  }

  Future<void> _toggleTodayFasting() async {
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
    final ctx = _ctx;
    if (ctx == null) return;
    final monthKey = '${ctx.adjustedHijri.year}_${ctx.adjustedHijri.month}';
    final db = await RamadanDatabase.getInstance();
    final updated = await db.toggleVoluntaryFastingDate(monthKey, _todayIso());
    if (mounted) setState(() => _voluntaryFastingDates = updated);
  }

  ({String title, String body, IconData icon}) _todaySpotlight(
      RamadanContextInfo ctx) {
    if (ctx.isFriday) {
      return (
        title: 'سنن يوم الجمعة المباركة',
        body: 'قراءة سورة الكهف، الإكثار من الصلاة على النبي ﷺ، وتحرّي ساعة الاستجابة قبل المغرب.',
        icon: CupertinoIcons.sparkles,
      );
    }
    if (ctx.isAshuraWindow) {
      return (
        title: 'فضل صيام تاسوعاء وعاشوراء',
        body: 'صيام يوم عاشوراء يكفر السنة الماضية، ويُستحب صيام التاسع معه.',
        icon: CupertinoIcons.moon_stars_fill,
      );
    }
    if (ctx.isShawwalSixWindow) {
      return (
        title: 'صيام الست من شوال',
        body: 'من صام رمضان ثم أتبعه ستاً من شوال كان كصيام الدهر.',
        icon: CupertinoIcons.checkmark_shield_fill,
      );
    }
    if (ctx.isWhiteDays) {
      return (
        title: 'الأيام البيض (${ctx.adjustedHijri.day} ${ctx.adjustedHijri.monthName})',
        body: 'صيام ثلاثة أيام من كل شهر يعدل صيام الدهر كله.',
        icon: CupertinoIcons.moon_circle_fill,
      );
    }
    if (ctx.isMondayOrThursday) {
      return (
        title: 'سنة صيام الإثنين والخميس',
        body: 'تُعرض الأعمال على الله يومي الإثنين والخميس ويُستحب صيامهما.',
        icon: CupertinoIcons.sun_max_fill,
      );
    }
    return (
      title: 'استثمر يومك في الطاعة',
      body: 'حافظ على السنن الرواتب، وركعتي الضحى، والورد القرآني، والوتر قبل النوم.',
      icon: CupertinoIcons.heart_fill,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;
    final bottomPad = widget.isTabRoot ? iosTabBarBottomInset(context) : 28.0;
    final sunanItems = RamadanContentData.yearRoundSunanChecklist;
    final sunanDoneCount =
        sunanItems.where((item) => _isSunnahItemDone(item['key']!)).length;
    final sunanTotal = sunanItems.length;
    final sunanPct =
        sunanTotal > 0 ? (sunanDoneCount / sunanTotal).clamp(0.0, 1.0) : 0.0;
    final fastedToday = _voluntaryFastingDates.contains(_todayIso());

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'العبادات والسنن',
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
                  fileName: 'daily_worship_${_todayIso()}',
                  shareMessage: 'ملخص عباداتي اليوم في زاد الذاكر',
                  cardContent: SanaaShareCardFrame(
                    badge:
                        '${ctx?.adjustedHijri.formatted ?? ""} • ${_settings.cityName}',
                    headline: 'إنجاز السنن اليوم: ${(sunanPct * 100).round()}%',
                    body: 'السنن الرواتب والضحى والوتر: $sunanDoneCount/$sunanTotal\n'
                        'صيام التطوع هذا الشهر: ${_voluntaryFastingDates.length} أيام\n'
                        'الختمة المستمرة: ${_activeKhatma != null ? "${(_activeKhatma!.completionPercent * 100).round()}%" : "ابدأ وردك"}',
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
          if (_loading || ctx == null)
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
                  /// 1. Today's Seasonal / Weekly Sunnah Spotlight
                  _buildSpotlightCard(ctx, isDark, goldAccent),
                  const SizedBox(height: 14),

                  /// 2. Daily Sunan Checklist (synced directly with PrayerMonitor)
                  _buildSunanChecklist(sunanPct, isDark, goldAccent),
                  const SizedBox(height: 14),

                  /// 3. Voluntary Fasting Tracker (Monday/Thursday & White Days)
                  _buildVoluntaryFastingCard(
                      ctx, fastedToday, isDark, goldAccent),
                  const SizedBox(height: 18),

                  /// 4. Focused Worship & Charity Hub (Zero Redundancy)
                  _SectionTitle('برامج العبادة والإحسان'),
                  IosInsetGroup(
                    children: [
                      _ActionRow(
                        icon: CupertinoIcons.moon_stars_fill,
                        color: AppColors.evening,
                        title: 'قيام الليل والوتر',
                        subtitle: 'سجل قيامك وركعات الوتر يومياً',
                        onTap: () => _push(const RamadanWorshipScreen(initialTab: 1)),
                      ),
                      _ActionRow(
                        icon: CupertinoIcons.check_mark_circled_solid,
                        color: AppColors.primary,
                        title: 'جدول الطاعات اليومي',
                        subtitle: 'تخصيص ومتابعة العبادات الإضافية اليومية',
                        onTap: () => _push(const RamadanWorshipScreen(initialTab: 0)),
                      ),
                      _ActionRow(
                        icon: CupertinoIcons.bookmark_fill,
                        color: goldAccent,
                        title: 'الختمة المستمرة للقرآن',
                        subtitle: _activeKhatma != null
                            ? '${_activeKhatma!.title}: ${(_activeKhatma!.completionPercent * 100).round()}% (${_activeKhatma!.completedPages}/${_activeKhatma!.totalPages})'
                            : 'أنشئ خطة ختمة مخصصة طوال العام',
                        onTap: () => _push(const RamadanKhatmaScreen()),
                      ),
                      _ActionRow(
                        icon: CupertinoIcons.heart_fill,
                        color: AppColors.heritageBrown,
                        title: 'الصدقة والزكاة وصلة الرحم',
                        subtitle:
                            'المسجل هذا العام: ${_totalCharity.toStringAsFixed(0)} • حاسبة الزكاة',
                        onTap: () => _push(const RamadanCharityScreen()),
                      ),
                    ],
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSpotlightCard(
    RamadanContextInfo ctx,
    bool isDark,
    Color goldAccent,
  ) {
    final spot = _todaySpotlight(ctx);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: goldAccent.withValues(alpha: isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: goldAccent.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          YemeniStarBadge(
            size: 44,
            fillColor: AppColors.primary.withValues(alpha: 0.14),
            borderColor: goldAccent,
            child: Icon(spot.icon, color: goldAccent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spot.title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  spot.body,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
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
    );
  }

  Widget _buildSunanChecklist(double pct, bool isDark, Color goldAccent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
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
                'السنن اليومية والرواتب',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
              Text(
                '${(pct * 100).round()}%',
                style: TextStyle(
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
              value: pct,
              minHeight: 7,
              color: AppColors.primary,
              backgroundColor:
                  isDark ? AppColors.darkBorder : AppColors.surfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          ...RamadanContentData.yearRoundSunanChecklist.map((item) {
            final key = item['key']!;
            final done = _isSunnahItemDone(key);
            final detailText = key == 'yr_rawatib'
                ? 'المسجل اليوم: ${_prayerRecord.rawatibRakaatDone}/${_prayerRecord.rawatibTargetRakaat} ركعة • اضغط للتسجيل في «الصلاة»'
                : item['detail']!;
            return InkWell(
              onTap: () => _toggleSunnah(key),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Icon(
                      done
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      color: done ? AppColors.primary : goldAccent,
                      size: 21,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title']!,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              decoration: done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          Text(
                            detailText,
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
                    if (key == 'yr_rawatib')
                      Icon(
                        CupertinoIcons.chevron_back,
                        size: 14,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildVoluntaryFastingCard(
    RamadanContextInfo ctx,
    bool fastedToday,
    bool isDark,
    Color goldAccent,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          YemeniStarBadge(
            size: 46,
            fillColor: AppColors.secondary.withValues(alpha: 0.14),
            borderColor: goldAccent.withValues(alpha: 0.55),
            child: const Icon(
              CupertinoIcons.checkmark_shield_fill,
              color: AppColors.secondary,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'صيام النوافل (الإثنين والخميس والأيام البيض)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  'سُجّل في ${ctx.adjustedHijri.monthName}: ${_voluntaryFastingDates.length} أيام',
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
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: _toggleTodayFasting,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 38),
              backgroundColor: fastedToday ? AppColors.primary : goldAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              fastedToday ? 'صائم اليوم ✓' : 'سجّل صيام اليوم',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionRow({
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
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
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
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
