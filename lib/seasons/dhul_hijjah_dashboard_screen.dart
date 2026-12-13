import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../ramadan/data/ramadan_content_data.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/screens/ramadan_charity_screen.dart';
import '../ramadan/screens/ramadan_khatma_screen.dart';
import '../ramadan/screens/ramadan_worship_screen.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/widgets/ramadan_share_cards.dart';
import '../theme/app_colors.dart';
import '../utils/hijri_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/yemeni_ornaments.dart';

class DhulHijjahDashboardScreen extends StatefulWidget {
  final bool isTabRoot;
  final VoidCallback? onOpenSettings;

  const DhulHijjahDashboardScreen({
    super.key,
    this.isTabRoot = false,
    this.onOpenSettings,
  });

  @override
  State<DhulHijjahDashboardScreen> createState() =>
      _DhulHijjahDashboardScreenState();
}

class _DhulHijjahDashboardScreenState extends State<DhulHijjahDashboardScreen> {
  RamadanSettings _settings = const RamadanSettings();
  RamadanContextInfo? _ctx;
  PrayerTimesDay? _todayPrayers;
  Set<int> _fastingDays = <int>{};
  int _takbeerCount = 0;
  int _takbeerTarget = 33;
  Set<String> _doneDeeds = <String>{};
  KhatmaPlan? _activeKhatma;
  bool _loading = true;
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
      final prayers = PrayerCalculator.calculateForDate(DateTime.now(), settings);
      final fastingDays = await db.getDhulHijjahFastingDays(ctx.dhulHijjahYear);
      final takbeer = await db.getDhulHijjahTakbeerCount(_todayIso());
      final deeds = await db.getDailyChecklistDone('dh_deeds', _todayIso());
      final khatmas = await db.getKhatmaPlans();
      final activeKhatma =
          khatmas.where((k) => k.status == KhatmaStatus.active).firstOrNull;

      if (!mounted) return;
      setState(() {
        _settings = settings;
        _ctx = ctx;
        _todayPrayers = prayers;
        _fastingDays = fastingDays;
        _takbeerCount = takbeer;
        _doneDeeds = deeds;
        _activeKhatma = activeKhatma;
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

  Future<void> _incrementTakbeer() async {
    if (appHapticsNotifier.value) {
      HapticFeedback.lightImpact();
    }
    final next = _takbeerCount + 1;
    setState(() => _takbeerCount = next);
    final db = await RamadanDatabase.getInstance();
    await db.setDhulHijjahTakbeerCount(_todayIso(), next);
  }

  Future<void> _resetTakbeer() async {
    setState(() => _takbeerCount = 0);
    final db = await RamadanDatabase.getInstance();
    await db.setDhulHijjahTakbeerCount(_todayIso(), 0);
  }

  Future<void> _toggleFastingDay(int day) async {
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
    final ctx = _ctx;
    if (ctx == null) return;
    final db = await RamadanDatabase.getInstance();
    final updated = await db.toggleDhulHijjahFastingDay(ctx.dhulHijjahYear, day);
    if (mounted) setState(() => _fastingDays = updated);
  }

  Future<void> _toggleDeed(String key) async {
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
    final db = await RamadanDatabase.getInstance();
    final updated = await db.toggleDailyChecklistItem('dh_deeds', _todayIso(), key);
    if (mounted) setState(() => _doneDeeds = updated);
  }

  ({String label, Duration remaining}) _nextCountdown(PrayerTimesDay prayers) {
    final now = DateTime.now();
    if (now.isBefore(prayers.fajr)) {
      return (label: 'المتبقي على الفجر', remaining: prayers.fajr.difference(now));
    }
    if (now.isBefore(prayers.dhuhr)) {
      return (label: 'المتبقي على الظهر', remaining: prayers.dhuhr.difference(now));
    }
    if (now.isBefore(prayers.asr)) {
      return (label: 'المتبقي على العصر', remaining: prayers.asr.difference(now));
    }
    if (now.isBefore(prayers.maghrib)) {
      return (
        label: 'المتبقي على المغرب (الإفطار)',
        remaining: prayers.maghrib.difference(now),
      );
    }
    if (now.isBefore(prayers.isha)) {
      return (label: 'المتبقي على العشاء', remaining: prayers.isha.difference(now));
    }
    return (
      label: 'المتبقي على فجر الغد',
      remaining: prayers.fajr.add(const Duration(days: 1)).difference(now),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;
    final prayers = _todayPrayers;
    final bottomPad = widget.isTabRoot ? iosTabBarBottomInset(context) : 28.0;
    final totalDeeds = RamadanContentData.dhulHijjahDeedsChecklist.length;
    final deedsPct = totalDeeds > 0 ? (_doneDeeds.length / totalDeeds).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'عشر ذي الحجة',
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
                  title: 'بطاقة عشر ذي الحجة',
                  fileName: 'dhul_hijjah_day_${ctx?.dhulHijjahDay ?? 1}',
                  shareMessage: 'زاد الذاكر — عشر ذي الحجة المباركة',
                  cardContent: SanaaShareCardFrame(
                    badge: ctx != null && ctx.isDhulHijjahByDate
                        ? 'اليوم ${ctx.dhulHijjahDay} من ذي الحجة • ${_settings.cityName}'
                        : 'عشر ذي الحجة • ${_settings.cityName}',
                    headline: '«مَا مِنْ أَيَّامٍ الْعَمَلُ الصَّالِحُ فِيهَا أَحَبُّ إِلَى اللَّهِ مِنْ هَذِهِ الْأَيَّامِ»',
                    body: 'التكبيرات اليوم: $_takbeerCount\n'
                        'صيام التسع المباركة: ${_fastingDays.length}/9 أيام\n'
                        'إنجاز أعمال اليوم: ${(deedsPct * 100).round()}%',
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
          if (_loading || ctx == null || prayers == null)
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
                  if (ctx.isAdhaEidWindow)
                    _SeasonBanner(
                      icon: CupertinoIcons.sparkles,
                      title: 'عيد أضحى مبارك — تقبل الله منا ومنكم!',
                      subtitle: 'تُكمل أيام التشريق التكبير بعد الصلوات، ويُحرم صيام العيد وأيام التشريق.',
                      color: goldAccent,
                    )
                  else if (ctx.isArafahDay)
                    _SeasonBanner(
                      icon: CupertinoIcons.sun_max_fill,
                      title: 'يوم عرفة المبارك (9 ذو الحجة)',
                      subtitle: '«صيام يوم عرفة أحتسب على الله أن يكفر السنة التي قبله والسنة التي بعده» — رواه مسلم',
                      color: goldAccent,
                    ),

                  /// 1. Hero Card
                  _buildHeroCard(ctx, prayers, goldAccent, isDark),
                  const SizedBox(height: 14),

                  /// 2. Interactive Takbeer Counter
                  _buildTakbeerCard(isDark, goldAccent),
                  const SizedBox(height: 14),

                  /// 3. Fasting 1..9 Dhul-Hijjah & Arafah
                  _buildFastingNineCard(ctx, isDark, goldAccent),
                  const SizedBox(height: 14),

                  /// 4. Daily Deeds Checklist
                  _buildDeedsCard(deedsPct, isDark, goldAccent),
                  const SizedBox(height: 18),

                  /// 5. Focused Dhul-Hijjah Worship Tools
                  _SectionHeader('برامج العشر والأضحية'),
                  IosInsetGroup(
                    children: [
                      _HubRow(
                        icon: CupertinoIcons.bookmark_fill,
                        color: AppColors.primary,
                        title: 'ختمة العشر المباركات',
                        subtitle: _activeKhatma != null
                            ? '${_activeKhatma!.title}: ${(_activeKhatma!.completionPercent * 100).round()}%'
                            : 'ابدأ خطة ختمة في 10 أيام (3 أجزاء يومياً)',
                        onTap: () => _push(const RamadanKhatmaScreen()),
                      ),
                      _HubRow(
                        icon: CupertinoIcons.moon_stars_fill,
                        color: AppColors.evening,
                        title: 'قيام الليل والوتر',
                        subtitle: 'متابعة التهجد وصلاة الوتر',
                        onTap: () => _push(const RamadanWorshipScreen(initialTab: 1)),
                      ),
                      _HubRow(
                        icon: CupertinoIcons.heart_fill,
                        color: AppColors.heritageBrown,
                        title: 'الصدقة والأضحية وصلة الرحم',
                        subtitle: 'توثيق الصدقات اليومية في العشر',
                        onTap: () => _push(const RamadanCharityScreen()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  /// 6. Udhiyah Fiqh & Etiquette
                  _SectionHeader('دليل الأضحية وآداب العشر'),
                  IosInsetGroup(
                    children: RamadanContentData.udhiyahEtiquette.map((item) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['title']!,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item['detail']!,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  /// 7. Verified Duas & Talbiyah
                  _SectionHeader('أدعية عرفة والتكبير والأضحية'),
                  ...RamadanContentData.dhulHijjahDuas.map((dua) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: goldAccent.withValues(alpha: 0.4),
                          width: 0.7,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  dua.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: goldAccent,
                                  ),
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: dua.text));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تم نسخ الدعاء'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                                icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            dua.text,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.7,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${dua.source} (${dua.grade})',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
    RamadanContextInfo ctx,
    PrayerTimesDay prayers,
    Color goldAccent,
    bool isDark,
  ) {
    final next = _nextCountdown(prayers);
    final badgeText = ctx.isDhulHijjahByDate
        ? 'اليوم ${ctx.dhulHijjahDay} من ذي الحجة • ${_settings.cityName}'
        : 'وضع العشر من ذي الحجة • ${_settings.cityName}';

    return ClipRRect(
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
          border: Border.all(color: goldAccent.withValues(alpha: 0.5)),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.24),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            badgeText,
                            style: const TextStyle(
                              color: AppColors.goldLight,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        HijriDate.formatGregorian(ctx.gregorian),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          next.label,
                          style: const TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          PrayerCalculator.formatCountdown(next.remaining),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _HeroTime('الفجر', PrayerCalculator.formatTime12Ar(prayers.fajr)),
                      _HeroTime('الظهر', PrayerCalculator.formatTime12Ar(prayers.dhuhr)),
                      _HeroTime('العصر', PrayerCalculator.formatTime12Ar(prayers.asr)),
                      _HeroTime('المغرب', PrayerCalculator.formatTime12Ar(prayers.maghrib)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTakbeerCard(bool isDark, Color goldAccent) {
    final progress = _takbeerTarget > 0
        ? (_takbeerCount / _takbeerTarget).clamp(0.0, 1.0)
        : 1.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: goldAccent.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.speaker_2_fill, color: goldAccent, size: 18),
                  const SizedBox(width: 7),
                  const Text(
                    'التكبير المطلق والمقيد',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final t in [33, 100, 0])
                    GestureDetector(
                      onTap: () => setState(() => _takbeerTarget = t),
                      child: Container(
                        margin: const EdgeInsets.only(right: 5),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _takbeerTarget == t
                              ? AppColors.primary
                              : (isDark
                                  ? AppColors.darkSurfaceVariant
                                  : AppColors.background),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t == 0 ? 'مفتوح' : '$t',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _takbeerTarget == t
                                ? Colors.white
                                : (isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBackground : AppColors.background,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              RamadanContentData.dhulHijjahTakbeerFormula,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, height: 1.7),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _incrementTakbeer,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.secondary],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(CupertinoIcons.hand_raised_fill,
                            color: AppColors.goldLight, size: 19),
                        const SizedBox(width: 8),
                        Text(
                          _takbeerTarget > 0
                              ? 'كبّر الآن ($_takbeerCount / $_takbeerTarget)'
                              : 'كبّر الآن ($_takbeerCount)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _resetTakbeer,
                tooltip: 'تصفير العداد',
                icon: const Icon(CupertinoIcons.arrow_counterclockwise),
              ),
            ],
          ),
          if (_takbeerTarget > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                color: goldAccent,
                backgroundColor:
                    isDark ? AppColors.darkBorder : AppColors.surfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFastingNineCard(
    RamadanContextInfo ctx,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'صيام التسع المباركة ويوم عرفة',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
              Text(
                '${_fastingDays.length} / 9',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'اضغط على اليوم لتسجيل صيامه (1–9 ذي الحجة). يُحرم صيام يوم العيد (10) وأيام التشريق (11–13).',
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(9, (idx) {
              final day = idx + 1;
              final done = _fastingDays.contains(day);
              final isArafah = day == 9;
              return GestureDetector(
                onTap: () => _toggleFastingDay(day),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: done
                        ? AppColors.primary
                        : (isArafah
                            ? goldAccent.withValues(alpha: 0.16)
                            : (isDark
                                ? AppColors.darkSurfaceVariant
                                : AppColors.background)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: done
                          ? AppColors.primary
                          : (isArafah
                              ? goldAccent
                              : (isDark ? AppColors.darkBorder : AppColors.border)),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (done) ...[
                        const Icon(CupertinoIcons.checkmark_alt,
                            color: Colors.white, size: 14),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        isArafah ? '9 عرفة' : '$day ذو الحجة',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: done
                              ? Colors.white
                              : (isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildDeedsCard(double pct, bool isDark, Color goldAccent) {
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
                'أعمال اليوم الصالحة في العشر',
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
          ...RamadanContentData.dhulHijjahDeedsChecklist.map((item) {
            final key = item['key']!;
            final done = _doneDeeds.contains(key);
            return InkWell(
              onTap: () => _toggleDeed(key),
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
                            item['detail']!,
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
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SeasonBanner extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  const _SeasonBanner({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 11.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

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

class _HeroTime extends StatelessWidget {
  final String label;
  final String time;
  const _HeroTime(this.label, this.time);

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
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _HubRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubRow({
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
