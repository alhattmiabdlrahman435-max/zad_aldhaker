import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../ramadan/services/ramadan_database.dart';
import '../theme/app_colors.dart';
import '../utils/hijri_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/yemeni_ornaments.dart';

class IslamicCalendarScreen extends StatefulWidget {
  final DateTime? nowOverride;

  const IslamicCalendarScreen({super.key, this.nowOverride});

  @override
  State<IslamicCalendarScreen> createState() => _IslamicCalendarScreenState();
}

class _IslamicCalendarScreenState extends State<IslamicCalendarScreen> {
  int _hijriOffsetDays = 0;
  late HijriDate _todayHijri;
  late DateTime _todayGregorian;
  late int _displayYear;
  late int _displayMonth;
  bool _userNavigatedMonth = false;

  static const List<String> _weekHeaders = [
    'أحد',
    'إثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
    'سبت',
  ];

  @override
  void initState() {
    super.initState();
    _todayGregorian = widget.nowOverride ?? DateTime.now();
    _todayHijri = HijriDate.fromGregorian(_todayGregorian);
    _displayYear = _todayHijri.year;
    _displayMonth = _todayHijri.month;
    ramadanDataChangedNotifier.addListener(_loadOffset);
    _loadOffset();
  }

  @override
  void dispose() {
    ramadanDataChangedNotifier.removeListener(_loadOffset);
    super.dispose();
  }

  Future<void> _loadOffset() async {
    try {
      final db = await RamadanDatabase.getInstance();
      final settings = await db.getSettings();
      if (!mounted) return;
      final offset = settings.hijriOffsetDays;
      final now = widget.nowOverride ?? DateTime.now();
      final adjustedToday = HijriDate.fromGregorian(
        now.add(Duration(days: offset)),
      );
      setState(() {
        _hijriOffsetDays = offset;
        _todayGregorian = now;
        _todayHijri = adjustedToday;
        if (!_userNavigatedMonth) {
          _displayYear = adjustedToday.year;
          _displayMonth = adjustedToday.month;
        }
      });
    } catch (_) {}
  }

  void _previousMonth() {
    setState(() {
      _userNavigatedMonth = true;
      if (_displayMonth == 1) {
        _displayMonth = 12;
        _displayYear--;
      } else {
        _displayMonth--;
      }
    });
  }

  void _nextMonth() {
    setState(() {
      _userNavigatedMonth = true;
      if (_displayMonth == 12) {
        _displayMonth = 1;
        _displayYear++;
      } else {
        _displayMonth++;
      }
    });
  }

  void _goToToday() {
    setState(() {
      _userNavigatedMonth = false;
      _displayYear = _todayHijri.year;
      _displayMonth = _todayHijri.month;
    });
  }

  DateTime _adjustedGregorianFor(HijriDate hijri) {
    return hijri.toGregorian().subtract(Duration(days: _hijriOffsetDays));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final daysCount = HijriDate.daysInMonth(_displayYear, _displayMonth);
    final firstDayGregorian = _adjustedGregorianFor(
      HijriDate(year: _displayYear, month: _displayMonth, day: 1),
    );
    final leadingBlanks = firstDayGregorian.weekday % 7; // Sunday = 0

    // Collect Islamic occasions in the displayed month
    final occasions = <Map<String, dynamic>>[];
    for (int d = 1; d <= daysCount; d++) {
      final h = HijriDate(year: _displayYear, month: _displayMonth, day: d);
      if (h.occasionName != null) {
        occasions.add({
          'day': d,
          'name': h.occasionName!,
          'gregorian': _adjustedGregorianFor(h),
        });
      }
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'التقويم الهجري',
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
              onPressed: _goToToday,
              child: Text(
                'اليوم',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, iosTabBarBottomInset(context)),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// Today Summary Banner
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
                        border: Border.all(color: goldAccent.withValues(alpha: 0.45)),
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
                                  size: 56,
                                  fillColor: AppColors.accent.withValues(alpha: 0.22),
                                  borderColor: AppColors.goldLight.withValues(alpha: 0.7),
                                  child: Text(
                                    '${_todayHijri.day}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _todayHijri.formatted,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        HijriDate.formatGregorian(_todayGregorian),
                                        style: TextStyle(
                                          color: AppColors.goldLight.withValues(alpha: 0.92),
                                          fontSize: 12.5,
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

                  const SizedBox(height: 16),

                  /// Calendar Grid Card
                  Container(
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
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CupertinoButton(
                              padding: const EdgeInsets.all(6),
                              onPressed: _previousMonth,
                              child: Icon(
                                CupertinoIcons.chevron_forward,
                                size: 20,
                                color: isDark ? AppColors.darkGold : AppColors.primary,
                              ),
                            ),
                            Text(
                              '${HijriDate.monthNames[_displayMonth - 1]} $_displayYear هـ',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              ),
                            ),
                            CupertinoButton(
                              padding: const EdgeInsets.all(6),
                              onPressed: _nextMonth,
                              child: Icon(
                                CupertinoIcons.chevron_back,
                                size: 20,
                                color: isDark ? AppColors.darkGold : AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const SanaaniFriezeDivider(),
                        const SizedBox(height: 12),

                        /// Weekday headers
                        Row(
                          children: _weekHeaders.map((w) {
                            final isFriday = w == 'جمعة';
                            return Expanded(
                              child: Center(
                                child: Text(
                                  w,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isFriday
                                        ? goldAccent
                                        : (isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.textSecondary),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),

                        /// Month Grid
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 4,
                            childAspectRatio: (0.92 /
                                    MediaQuery.textScalerOf(context)
                                        .scale(1.0)
                                        .clamp(1.0, 1.5))
                                .clamp(0.62, 0.92),
                          ),
                          itemCount: leadingBlanks + daysCount,
                          itemBuilder: (context, index) {
                            if (index < leadingBlanks) return const SizedBox.shrink();
                            final day = index - leadingBlanks + 1;
                            final h = HijriDate(year: _displayYear, month: _displayMonth, day: day);
                            final g = _adjustedGregorianFor(h);
                            final isToday = _displayYear == _todayHijri.year &&
                                _displayMonth == _todayHijri.month &&
                                day == _todayHijri.day;
                            final hasOccasion = h.occasionName != null;

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isToday
                                    ? AppColors.primary
                                    : (hasOccasion
                                        ? goldAccent.withValues(alpha: 0.14)
                                        : Colors.transparent),
                                borderRadius: BorderRadius.circular(12),
                                border: isToday
                                    ? Border.all(color: goldAccent, width: 1.2)
                                    : null,
                              ),
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$day',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          height: 1.15,
                                          fontWeight: isToday || hasOccasion
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                          color: isToday
                                              ? Colors.white
                                              : (hasOccasion
                                                  ? goldAccent
                                                  : (isDark
                                                      ? AppColors.darkTextPrimary
                                                      : AppColors.textPrimary)),
                                        ),
                                      ),
                                      Text(
                                        '${g.day}',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          height: 1.15,
                                          color: isToday
                                              ? Colors.white.withValues(alpha: 0.85)
                                              : (isDark
                                                  ? AppColors.darkTextSecondary
                                                  : AppColors.textSecondary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  if (occasions.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      'مناسبات هذا الشهر',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    IosInsetGroup(
                      children: occasions.map((o) {
                        final g = o['gregorian'] as DateTime;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              YemeniStarBadge(
                                size: 36,
                                fillColor: goldAccent.withValues(alpha: 0.15),
                                borderColor: goldAccent.withValues(alpha: 0.55),
                                child: Text(
                                  '${o['day']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: goldAccent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      o['name'] as String,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? AppColors.darkTextPrimary
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      HijriDate.formatGregorian(g),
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
}
