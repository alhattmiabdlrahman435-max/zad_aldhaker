import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../utils/hijri_utils.dart';
import '../../widgets/ios_components.dart';
import '../../widgets/yemeni_ornaments.dart';
import '../../screens/reminders_screen.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../services/ramadan_notification_service.dart';
import '../services/ramadan_share_service.dart';
import '../widgets/ramadan_share_cards.dart';
import 'ramadan_settings_screen.dart';

class _MonthlyDayEntry {
  final int hijriDay;
  final HijriDate hijriDate;
  final PrayerTimesDay prayers;
  final bool isToday;

  const _MonthlyDayEntry({
    required this.hijriDay,
    required this.hijriDate,
    required this.prayers,
    required this.isToday,
  });
}

class RamadanImsakiyahScreen extends StatefulWidget {
  final bool initialCurrentMonth;

  const RamadanImsakiyahScreen({
    super.key,
    this.initialCurrentMonth = false,
  });

  @override
  State<RamadanImsakiyahScreen> createState() => _RamadanImsakiyahScreenState();
}

class _RamadanImsakiyahScreenState extends State<RamadanImsakiyahScreen> {
  RamadanSettings _settings = const RamadanSettings();
  List<_MonthlyDayEntry> _days = [];
  int _selectedYear = 1448;
  int _selectedMonth = 9;
  HijriDate _todayHijri = HijriDate.fromGregorian(DateTime.now());
  bool _monthInitialized = false;
  bool _isLoading = true;
  final Set<int> _dayReminders = {};

  @override
  void initState() {
    super.initState();
    ramadanDataChangedNotifier.addListener(_loadData);
    _loadData();
  }

  @override
  void dispose() {
    ramadanDataChangedNotifier.removeListener(_loadData);
    super.dispose();
  }

  Future<void> _loadData() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final todayHijri = HijriDate.fromGregorian(
      DateTime.now().add(Duration(days: settings.hijriOffsetDays)),
    );

    if (!_monthInitialized) {
      if (widget.initialCurrentMonth) {
        _selectedYear = todayHijri.year;
        _selectedMonth = todayHijri.month;
      } else {
        _selectedYear =
            todayHijri.month > 9 ? todayHijri.year + 1 : todayHijri.year;
        _selectedMonth = 9;
      }
      _monthInitialized = true;
    }

    final entries = _buildMonthEntries(
      settings: settings,
      todayHijri: todayHijri,
      hYear: _selectedYear,
      hMonth: _selectedMonth,
    );

    final savedDays = await db.getSettingValue('imsakiyah_day_alerts');
    final parsedSet = <int>{};
    if (savedDays != null && savedDays.isNotEmpty) {
      for (final s in savedDays.split(',')) {
        final v = int.tryParse(s);
        if (v != null) parsedSet.add(v);
      }
    }

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _todayHijri = todayHijri;
      _days = entries;
      _dayReminders
        ..clear()
        ..addAll(parsedSet);
      _isLoading = false;
    });
  }

  List<_MonthlyDayEntry> _buildMonthEntries({
    required RamadanSettings settings,
    required HijriDate todayHijri,
    required int hYear,
    required int hMonth,
  }) {
    final daysCount = HijriDate.daysInMonth(hYear, hMonth);
    return List.generate(daysCount, (idx) {
      final d = idx + 1;
      final hDate = HijriDate(year: hYear, month: hMonth, day: d);
      final gDate = hDate
          .toGregorian()
          .subtract(Duration(days: settings.hijriOffsetDays));
      final prayers = PrayerCalculator.calculateForDate(gDate, settings);
      final isToday = todayHijri.year == hYear &&
          todayHijri.month == hMonth &&
          todayHijri.day == d;
      return _MonthlyDayEntry(
        hijriDay: d,
        hijriDate: hDate,
        prayers: prayers,
        isToday: isToday,
      );
    });
  }

  void _selectMonth(int year, int month) {
    setState(() {
      _selectedYear = year;
      _selectedMonth = month;
      _days = _buildMonthEntries(
        settings: _settings,
        todayHijri: _todayHijri,
        hYear: year,
        hMonth: month,
      );
    });
  }

  void _stepMonth(int delta) {
    int m = _selectedMonth + delta;
    int y = _selectedYear;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    _selectMonth(y, m);
  }

  Future<void> _toggleDayAlert(_MonthlyDayEntry entry) async {
    final d = entry.hijriDay;
    final enabled = !_dayReminders.contains(d);
    setState(() {
      if (enabled) {
        _dayReminders.add(d);
      } else {
        _dayReminders.remove(d);
      }
    });
    final db = await RamadanDatabase.getInstance();
    await db.setSettingValue('imsakiyah_day_alerts', _dayReminders.join(','));
    await RamadanNotificationService.scheduleDaySpecificIftarReminder(
      ramadanDay: d,
      maghribTime: entry.prayers.maghrib,
      minutesBefore: 15,
      enabled: enabled,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? 'تم تفعيل تنبيه قبل إفطار اليوم $d بـ 15 دقيقة'
                : 'تم إلغاء تنبيه اليوم $d',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  void _shareSchedule() {
    if (_days.isEmpty) return;
    final isRamadan = _selectedMonth == 9;
    final monthName = HijriDate.monthNames[(_selectedMonth - 1).clamp(0, 11)];
    final titleText = isRamadan
        ? 'إمساكية رمضان $_selectedYear هـ — ${_settings.cityName}'
        : 'مواقيت $monthName $_selectedYear هـ — ${_settings.cityName}';

    final highlightedEntry = _days.firstWhere(
      (e) => e.isToday,
      orElse: () => _days.first,
    );
    final todayPrayers = highlightedEntry.prayers;

    final buffer = StringBuffer()
      ..writeln(titleText)
      ..writeln(
        isRamadan
            ? 'اليوم | الإمساك | الفجر | الظهر | العصر | المغرب | العشاء'
            : 'اليوم | الفجر | الشروق | الظهر | العصر | المغرب | العشاء',
      );
    for (final entry in _days) {
      final p = entry.prayers;
      if (isRamadan) {
        buffer.writeln(
          '${entry.hijriDay} | ${PrayerCalculator.formatTime12Ar(p.imsak)} | ${PrayerCalculator.formatTime12Ar(p.fajr)} | ${PrayerCalculator.formatTime12Ar(p.dhuhr)} | ${PrayerCalculator.formatTime12Ar(p.asr)} | ${PrayerCalculator.formatTime12Ar(p.maghrib)} | ${PrayerCalculator.formatTime12Ar(p.isha)}',
        );
      } else {
        buffer.writeln(
          '${entry.hijriDay} | ${PrayerCalculator.formatTime12Ar(p.fajr)} | ${PrayerCalculator.formatTime12Ar(p.sunrise)} | ${PrayerCalculator.formatTime12Ar(p.dhuhr)} | ${PrayerCalculator.formatTime12Ar(p.asr)} | ${PrayerCalculator.formatTime12Ar(p.maghrib)} | ${PrayerCalculator.formatTime12Ar(p.isha)}',
        );
      }
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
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
                  isRamadan ? 'مشاركة الإمساكية' : 'مشاركة جدول المواقيت',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(CupertinoIcons.photo_fill, color: AppColors.primary),
                  title: const Text('مشاركة كبطاقة صورة'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showShareCardPreviewSheet(
                      context: context,
                      title: 'بطاقة مواقيت ${_settings.cityName}',
                      fileName: 'schedule_${_settings.cityId}_$_selectedMonth',
                      shareMessage: titleText,
                      cardContent: SanaaShareCardFrame(
                        badge: '$monthName $_selectedYear هـ • ${_settings.cityName}',
                        headline:
                            'مواقيت اليوم ${highlightedEntry.hijriDay} من $monthName',
                        body:
                            '${isRamadan ? 'الإمساك: ${PrayerCalculator.formatTime12Ar(todayPrayers.imsak)}\n' : ''}'
                            'الفجر: ${PrayerCalculator.formatTime12Ar(todayPrayers.fajr)}  •  الشروق: ${PrayerCalculator.formatTime12Ar(todayPrayers.sunrise)}\n'
                            'الظهر: ${PrayerCalculator.formatTime12Ar(todayPrayers.dhuhr)}  •  العصر: ${PrayerCalculator.formatTime12Ar(todayPrayers.asr)}\n'
                            'المغرب: ${PrayerCalculator.formatTime12Ar(todayPrayers.maghrib)}  •  العشاء: ${PrayerCalculator.formatTime12Ar(todayPrayers.isha)}',
                        footer: 'زاد الذاكر — حساب محلي دون إنترنت',
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(CupertinoIcons.doc_text_fill, color: AppColors.accent),
                  title: const Text('مشاركة جدول الشهر كاملاً (ملف نصي)'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await RamadanShareService.exportAndShareFile(
                      content: buffer.toString(),
                      fileName: 'schedule_${_settings.cityId}_$_selectedMonth.txt',
                      shareText: titleText,
                      context: context,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final isRamadanMonth = _selectedMonth == 9;
    final monthName = HijriDate.monthNames[(_selectedMonth - 1).clamp(0, 11)];
    final isCurrentHijriMonth = _selectedYear == _todayHijri.year &&
        _selectedMonth == _todayHijri.month;

    final navTitle = (!widget.initialCurrentMonth && isRamadanMonth)
        ? 'إمساكية رمضان'
        : 'مواقيت $monthName';

    final todayPrayers =
        PrayerCalculator.calculateForDate(DateTime.now(), _settings);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: navTitle,
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 22,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  onPressed: _shareSchedule,
                  child: Icon(
                    CupertinoIcons.share,
                    color: isDark ? AppColors.darkGold : AppColors.primary,
                    size: 20,
                  ),
                ),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  onPressed: () {
                    Navigator.of(context, rootNavigator: true).push(
                      CupertinoPageRoute(builder: (_) => const RamadanSettingsScreen()),
                    );
                  },
                  child: Icon(
                    CupertinoIcons.slider_horizontal_3,
                    color: isDark ? AppColors.darkGold : AppColors.primary,
                    size: 20,
                  ),
                ),
              ],
            ),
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
                16,
                14,
                16,
                MediaQuery.paddingOf(context).bottom + 92,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  /// Hijri Month Switcher
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'الشهر السابق',
                              onPressed: () => _stepMonth(-1),
                              icon: const Icon(CupertinoIcons.chevron_forward, size: 19),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '$monthName $_selectedYear هـ',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${_settings.cityName} • ${_days.length} يوماً',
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
                            IconButton(
                              tooltip: 'الشهر التالي',
                              onPressed: () => _stepMonth(1),
                              icon: const Icon(CupertinoIcons.chevron_back, size: 19),
                            ),
                          ],
                        ),
                        if (!isCurrentHijriMonth || !isRamadanMonth)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 8,
                              children: [
                                if (!isCurrentHijriMonth)
                                  ActionChip(
                                    avatar: const Icon(
                                      CupertinoIcons.calendar_today,
                                      size: 14,
                                    ),
                                    label: Text(
                                      'الشهر الحالي (${_todayHijri.monthName})',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    onPressed: () => _selectMonth(
                                      _todayHijri.year,
                                      _todayHijri.month,
                                    ),
                                  ),
                                if (!isRamadanMonth)
                                  ActionChip(
                                    avatar: const Icon(
                                      CupertinoIcons.moon_stars,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'شهر رمضان',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                    onPressed: () => _selectMonth(
                                      _todayHijri.month > 9
                                          ? _todayHijri.year + 1
                                          : _todayHijri.year,
                                      9,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  /// Today's Prayer Highlights & Qiyam Calculator
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? [const Color(0xFF133329), const Color(0xFF0D201A)]
                            : [AppColors.primary, AppColors.secondary],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: goldAccent.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'مواقيت اليوم (${_todayHijri.formatted})',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              color: AppColors.accent.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(14),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  CupertinoPageRoute(
                                    builder: (_) => const RemindersScreen(),
                                  ),
                                );
                              },
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(CupertinoIcons.bell_fill, size: 13, color: Colors.white),
                                  SizedBox(width: 5),
                                  Text(
                                    'التنبيهات',
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 11.5,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (isRamadanMonth)
                              _PrayerPill(
                                'الإمساك',
                                PrayerCalculator.formatTime12Ar(todayPrayers.imsak),
                              ),
                            _PrayerPill(
                              'الفجر',
                              PrayerCalculator.formatTime12Ar(todayPrayers.fajr),
                            ),
                            _PrayerPill(
                              'الشروق',
                              PrayerCalculator.formatTime12Ar(todayPrayers.sunrise),
                            ),
                            _PrayerPill(
                              'الظهر',
                              PrayerCalculator.formatTime12Ar(todayPrayers.dhuhr),
                            ),
                            _PrayerPill(
                              'العصر',
                              PrayerCalculator.formatTime12Ar(todayPrayers.asr),
                            ),
                            _PrayerPill(
                              isRamadanMonth ? 'المغرب (الإفطار)' : 'المغرب',
                              PrayerCalculator.formatTime12Ar(todayPrayers.maghrib),
                            ),
                            _PrayerPill(
                              'العشاء',
                              PrayerCalculator.formatTime12Ar(todayPrayers.isha),
                            ),
                            _PrayerPill(
                              'الثلث الأخير',
                              PrayerCalculator.formatTime12Ar(
                                todayPrayers.qiyamLastThirdStart,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'حساب الثلث الأخير لقيام الليل: بتقسيم المدة بين غروب الشمس والفجر إلى ثلاثة أجزاء، ويبدأ الثلث الأخير من ${PrayerCalculator.formatTime12Ar(todayPrayers.qiyamLastThirdStart)}.',
                          style: TextStyle(
                            color: AppColors.goldLight.withValues(alpha: 0.9),
                            fontSize: 11,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (isRamadanMonth) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: goldAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: goldAccent.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(CupertinoIcons.info_circle_fill, size: 17, color: goldAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'تنبيه فقهي: وقت الإمساك المضبوط (${_settings.imsakOffsetMinutes} دقيقة قبل الفجر) هو وقت احتياطي تنظيمي للسحور، وليس وقتاً شرعياً مستقلاً؛ إذ يبدأ الإمساك الشرعي بطلوع الفجر الصادق.',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.5,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  /// Full Monthly Prayer Table
                  Text(
                    'جدول شهر $monthName كاملاً (${_days.length} يوماً)',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),

                  ..._days.map((entry) {
                    final dayNum = entry.hijriDay;
                    final d = entry.prayers;
                    final isToday = entry.isToday;
                    final isLastTenRamadan = isRamadanMonth && dayNum >= 21;
                    final hasAlert = _dayReminders.contains(dayNum);
                    final weekdayAr = HijriDate.arabicWeekDays[d.date.weekday % 7];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isToday
                            ? AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.08)
                            : Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isToday
                              ? goldAccent
                              : (isDark ? AppColors.darkBorder : AppColors.border),
                          width: isToday ? 1.4 : 0.7,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              YemeniStarBadge(
                                size: 34,
                                fillColor: (isToday || isLastTenRamadan)
                                    ? goldAccent.withValues(alpha: 0.18)
                                    : AppColors.primary.withValues(alpha: 0.10),
                                borderColor: goldAccent.withValues(alpha: 0.5),
                                child: Text(
                                  '$dayNum',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? AppColors.darkGold
                                        : AppColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            '$dayNum $monthName • $weekdayAr ${d.date.day}/${d.date.month}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                              color: isDark
                                                  ? AppColors.darkTextPrimary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        if (isToday) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'اليوم',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      isRamadanMonth
                                          ? 'إمساك: ${PrayerCalculator.formatTime12Ar(d.imsak)}  |  فجر: ${PrayerCalculator.formatTime12Ar(d.fajr)}  |  مغرب: ${PrayerCalculator.formatTime12Ar(d.maghrib)}'
                                          : 'فجر: ${PrayerCalculator.formatTime12Ar(d.fajr)}  |  ظهر: ${PrayerCalculator.formatTime12Ar(d.dhuhr)}  |  مغرب: ${PrayerCalculator.formatTime12Ar(d.maghrib)}',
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
                              if (isRamadanMonth)
                                IconButton(
                                  onPressed: () => _toggleDayAlert(entry),
                                  icon: Icon(
                                    hasAlert
                                        ? CupertinoIcons.bell_fill
                                        : CupertinoIcons.bell,
                                    size: 18,
                                    color: hasAlert
                                        ? goldAccent
                                        : (isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.textSecondary),
                                  ),
                                  tooltip: 'تنبيه قبل إفطار هذا اليوم',
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _MiniTimeLabel('الشروق', PrayerCalculator.formatTime12Ar(d.sunrise)),
                              if (isRamadanMonth)
                                _MiniTimeLabel('الظهر', PrayerCalculator.formatTime12Ar(d.dhuhr)),
                              _MiniTimeLabel('العصر', PrayerCalculator.formatTime12Ar(d.asr)),
                              _MiniTimeLabel('العشاء', PrayerCalculator.formatTime12Ar(d.isha)),
                            ],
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
}

class _PrayerPill extends StatelessWidget {
  final String label;
  final String time;

  const _PrayerPill(this.label, this.time);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.goldLight.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.goldLight.withValues(alpha: 0.9),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            time,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTimeLabel extends StatelessWidget {
  final String label;
  final String value;

  const _MiniTimeLabel(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      '$label: $value',
      style: TextStyle(
        fontSize: 10.5,
        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
      ),
    );
  }
}
