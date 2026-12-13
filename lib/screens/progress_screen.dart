import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../services/prayer_tracker_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/arabic_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/prayer_monitor_section.dart';
import '../widgets/yemeni_ornaments.dart';
import '../main.dart';

class ProgressScreen extends StatefulWidget {
  final ValueNotifier<int>? activeSegmentNotifier;

  const ProgressScreen({super.key, this.activeSegmentNotifier});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  StorageService? _storageService;
  bool _isLoading = true;

  int _streak = 0;
  int _totalCompletions = 0;
  int _totalTasbeeh = 0;
  List<String> _completionDates = [];
  bool _completedToday = false;
  int _activeTab = 1; // 0 = Prayer Monitor & Rewards, 1 = Adhkar & Tasbeeh (Tab 2 hosts main PrayerMonitorScreen)

  static const List<String> _shortWeekDays = [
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
    appDataRefreshNotifier.addListener(_onRefreshSignal);
    widget.activeSegmentNotifier?.addListener(_onSegmentSignal);
    if (widget.activeSegmentNotifier != null) {
      _activeTab = widget.activeSegmentNotifier!.value;
    }
    _loadProgress();
  }

  @override
  void dispose() {
    appDataRefreshNotifier.removeListener(_onRefreshSignal);
    widget.activeSegmentNotifier?.removeListener(_onSegmentSignal);
    super.dispose();
  }

  void _onSegmentSignal() {
    final next = widget.activeSegmentNotifier?.value;
    if (next != null && next != _activeTab && mounted) {
      setState(() => _activeTab = next);
    }
  }

  void _onRefreshSignal() {
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    _storageService ??= await StorageService.getInstance();
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    if (!mounted) return;
    setState(() {
      _streak = _storageService!.getCurrentStreak();
      _totalCompletions = _storageService!.getTotalCompletions();
      _totalTasbeeh = _storageService!.getTotalTasbeehCount();
      _completionDates = _storageService!.getCompletionDates();
      _completedToday = _completionDates.contains(todayStr);
      _isLoading = false;
    });
  }

  List<Map<String, dynamic>> _getWeeklyChartData() {
    final List<Map<String, dynamic>> list = [];
    final now = DateTime.now();
    final todayOnly = DateTime(now.year, now.month, now.day);
    final weekStart = PrayerTrackerService.saturdayOfWeek(todayOnly);

    for (int i = 0; i < 7; i++) {
      final date = weekStart.add(Duration(days: i));
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final isCompleted = _completionDates.contains(dateStr);
      final dayName = _shortWeekDays[date.weekday % 7];

      list.add({
        'day': dayName,
        'completed': isCompleted,
        'isToday': date == todayOnly,
        'date': dateStr,
      });
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final weeklyData = _getWeeklyChartData();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final sortedDates = List<String>.from(_completionDates)
      ..sort((a, b) => b.compareTo(a));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          const SanaaCupertinoSliverNavBar(
            title: 'تقدمي وإحصاءاتي',
            automaticallyImplyLeading: false,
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
                16,
                18,
                iosTabBarBottomInset(context),
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// ── Top Section Switcher: Prayer Monitor vs Adhkar Progress ──
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.border,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ProgressTabPill(
                              label: 'الأوراد والتسبيح',
                              icon: CupertinoIcons.flame_fill,
                              selected: _activeTab == 1,
                              onTap: () => setState(() => _activeTab = 1),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _ProgressTabPill(
                              label: 'تقارير الصلاة والرواتب',
                              icon: CupertinoIcons.clock_fill,
                              selected: _activeTab == 0,
                              onTap: () => setState(() => _activeTab = 0),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_activeTab == 0)
                      const PrayerMonitorSection(
                        mode: PrayerMonitorMode.reportsAndRewards,
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                        /// ── Yemeni Streak Medallion Hero Card ──
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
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
                                  padding: const EdgeInsets.all(20),
                                  child: Row(
                                    children: [
                                      YemeniStarBadge(
                                        size: 66,
                                        fillColor: AppColors.accent.withValues(alpha: 0.24),
                                        borderColor: AppColors.goldLight.withValues(alpha: 0.8),
                                        child: const Icon(
                                          CupertinoIcons.flame_fill,
                                          color: AppColors.goldLight,
                                          size: 30,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'الالتزام المتتالي',
                                              style: TextStyle(
                                                color: AppColors.goldLight.withValues(alpha: 0.92),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$_streak ${_streak >= 2 && _streak <= 10 ? "أيام" : "يوم"}',
                                              style: const TextStyle(
                                                fontSize: 27,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                                height: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _streak > 0
                                                  ? 'أحسنت! واصل المحافظة على وردك اليومي.'
                                                  : 'ابدأ بقراءة أي ورد اليوم لتبدأ سلسلة التزامك.',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.85),
                                                fontSize: 11.5,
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

                        const SizedBox(height: 14),

                        /// ── 3 Mini Stat Cards ──
                        Row(
                          children: [
                            Expanded(
                              child: _buildStatMiniCard(
                                icon: CupertinoIcons.checkmark_seal_fill,
                                iconColor: AppColors.primary,
                                title: 'الأوراد المكتملة',
                                value: '$_totalCompletions',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildStatMiniCard(
                                icon: CupertinoIcons.circle_grid_hex_fill,
                                iconColor: goldAccent,
                                title: 'التسبيحات',
                                value: '$_totalTasbeeh',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _buildStatMiniCard(
                                icon: CupertinoIcons.calendar_today,
                                iconColor: _completedToday
                                    ? AppColors.success
                                    : AppColors.heritageBrown,
                                title: 'ورد اليوم',
                                value: _completedToday ? 'مكتمل' : 'متاح',
                                valueColor: _completedToday
                                    ? AppColors.success
                                    : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 22),

                        Padding(
                          padding: const EdgeInsets.only(right: 4, bottom: 10),
                          child: Text(
                            'نشاط الأسبوع الحالي',
                            style: AppTextStyles.titleSmall.copyWith(
                              fontSize: 16.5,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            ),
                          ),
                        ),

                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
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
                                children: weeklyData.map((data) {
                                  final completed = data['completed'] as bool;
                                  final isToday = data['isToday'] as bool;
                                  return Expanded(
                                    child: Column(
                                      children: [
                                        Container(
                                          height: 88,
                                          width: 15,
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? AppColors.darkBackground
                                                : AppColors.surfaceVariant,
                                            borderRadius: BorderRadius.circular(10),
                                            border: isToday
                                                ? Border.all(
                                                    color: goldAccent.withValues(alpha: 0.75),
                                                    width: 1.2,
                                                  )
                                                : null,
                                          ),
                                          alignment: Alignment.bottomCenter,
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 450),
                                            height: completed ? 88 : 10,
                                            width: 15,
                                            decoration: BoxDecoration(
                                              gradient: completed
                                                  ? LinearGradient(
                                                      begin: Alignment.topCenter,
                                                      end: Alignment.bottomCenter,
                                                      colors: [goldAccent, AppColors.primary],
                                                    )
                                                  : null,
                                              color: completed ? null : Colors.transparent,
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          data['day'] as String,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isToday
                                                ? goldAccent
                                                : (completed
                                                    ? AppColors.primary
                                                    : (isDark
                                                        ? AppColors.darkTextSecondary
                                                        : AppColors.textSecondary)),
                                            fontWeight: isToday || completed
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 14),
                              const SanaaniFriezeDivider(),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Container(
                                    height: 9,
                                    width: 9,
                                    decoration: BoxDecoration(
                                      color: goldAccent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'الأيام التي أتممت فيها ورداً من الأذكار',
                                    style: TextStyle(
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        Padding(
                          padding: const EdgeInsets.only(right: 4, bottom: 10),
                          child: Text(
                            'سجل النشاطات',
                            style: AppTextStyles.titleSmall.copyWith(
                              fontSize: 16.5,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                            ),
                          ),
                        ),

                        sortedDates.isEmpty
                            ? Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: isDark ? AppColors.darkBorder : AppColors.border,
                                    width: 0.7,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'لا توجد نشاطات مسجلة بعد — ابدأ بأذكار اليوم!',
                                    style: TextStyle(
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              )
                            : IosInsetGroup(
                                children: sortedDates.take(7).map((dateStr) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 12),
                                    child: Row(
                                      children: [
                                        YemeniStarBadge(
                                          size: 36,
                                          fillColor:
                                              AppColors.primary.withValues(alpha: 0.12),
                                          borderColor:
                                              goldAccent.withValues(alpha: 0.5),
                                          child: const Icon(
                                            CupertinoIcons.checkmark_alt,
                                            color: AppColors.primary,
                                            size: 17,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'أتممت الورد اليومي بنجاح',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                  color: isDark
                                                      ? AppColors.darkTextPrimary
                                                      : AppColors.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                formatFriendlyArabicDate(dateStr),
                                                style: TextStyle(
                                                  color: isDark
                                                      ? AppColors.darkTextSecondary
                                                      : AppColors.textSecondary,
                                                  fontSize: 12,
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
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatMiniCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    Color? valueColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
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
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              color: valueColor ??
                  (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressTabPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ProgressTabPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected ? AppColors.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? Colors.white
                        : (isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
