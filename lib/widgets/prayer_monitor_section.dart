import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart' show appDataRefreshNotifier, appHapticsNotifier;
import '../models/prayer_tracker_models.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/screens/ramadan_imsakiyah_screen.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_share_service.dart';
import '../screens/qibla_compass_screen.dart';
import '../services/prayer_report_service.dart';
import '../services/prayer_tracker_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/arabic_utils.dart';
import 'yemeni_ornaments.dart';

/// Controls which slice of the prayer feature is shown so the Prayer tab
/// (`dailyTracker`) and Progress tab (`reportsAndRewards`) never duplicate UI.
enum PrayerMonitorMode {
  dailyTracker,
  reportsAndRewards,
}

/// Complete Prayer Monitor widget: tracks the 5 obligatory prayers with strict
/// Fiqh time-window locking (single smart tap), 12 confirmed Sunan Rawatib,
/// Duha & Witr, dopamine combo/vault/rank loops, and 7d/30d/90d reports.
class PrayerMonitorSection extends StatefulWidget {
  final DateTime? nowOverride;
  final PrayerMonitorMode mode;
  final VoidCallback? onOpenReports;

  const PrayerMonitorSection({
    super.key,
    this.nowOverride,
    this.mode = PrayerMonitorMode.dailyTracker,
    this.onOpenReports,
  });

  @override
  State<PrayerMonitorSection> createState() => _PrayerMonitorSectionState();
}

class _PrayerMonitorSectionState extends State<PrayerMonitorSection> {
  bool _loading = true;
  bool _isFetching = false;
  DateTime? _lastExpiredSyncAt;
  late DateTime _selectedDate = _effectiveNow;
  int _windowDays = 7;
  Timer? _liveTicker;

  DailyPrayerRecord _dayRecord = DailyPrayerRecord.empty(
    PrayerTrackerService.dateToIso(DateTime.now()),
  );
  PrayerAnalyticsSummary? _analytics;
  RamadanSettings _settings = const RamadanSettings();
  String _personalReward = '';
  bool _earlyReminders = false;

  DateTime get _effectiveNow => widget.nowOverride ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    appDataRefreshNotifier.addListener(_onExternalRefresh);
    _loadAll();
    if (widget.nowOverride == null) {
      _liveTicker = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    _analytics = null;
    _loading = true;
    _loadAll(silent: false);
  }

  @override
  void dispose() {
    _liveTicker?.cancel();
    appDataRefreshNotifier.removeListener(_onExternalRefresh);
    super.dispose();
  }

  void _onExternalRefresh() {
    if (mounted) _loadAll(silent: true);
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (_isFetching && silent) return;
    _isFetching = true;
    try {
      if (!silent && mounted) setState(() => _loading = true);
      final now = _effectiveNow;
      final selectedIso = PrayerTrackerService.dateToIso(_selectedDate);
      final todayIso = PrayerTrackerService.dateToIso(now);
      final shouldSyncExpired = selectedIso == todayIso &&
          (_lastExpiredSyncAt == null ||
              now.difference(_lastExpiredSyncAt!).abs() >=
                  const Duration(seconds: 45));

      final meta = await Future.wait<dynamic>([
        PrayerTrackerService.loadLocationSettings(),
        PrayerTrackerService.getPersonalRewardGoal(),
        PrayerTrackerService.isEarlyRemindersEnabled(),
        PrayerTrackerService.getRecordForIso(selectedIso),
      ]);
      final settings = meta[0] as RamadanSettings;
      final personalReward = meta[1] as String;
      final earlyReminders = meta[2] as bool;
      var dayRec = meta[3] as DailyPrayerRecord;

      if (shouldSyncExpired) {
        _lastExpiredSyncAt = now;
        dayRec = await PrayerTrackerService.syncExpiredTodayIfTracking(
          settings: settings,
          nowOverride: now,
        );
      }
      final analytics = await PrayerTrackerService.getAnalytics(
        windowDays: _windowDays,
        nowOverride: now,
      );
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _dayRecord = PrayerTrackerService.effectiveRecordForDate(
          dayRec,
          settings,
          nowOverride: now,
        );
        _analytics = analytics;
        _personalReward = personalReward;
        _earlyReminders = earlyReminders;
        _loading = false;
      });
    } finally {
      _isFetching = false;
    }
  }

  void _applyFeedback(PrayerActionFeedback fb) {
    if (!mounted) return;
    final now = _effectiveNow;
    setState(() {
      _dayRecord = PrayerTrackerService.effectiveRecordForDate(
        fb.record,
        _settings,
        nowOverride: now,
      );
      _analytics = fb.analytics;
    });
    if (appHapticsNotifier.value) {
      if (fb.isPositiveMilestone) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
    if (fb.isPositiveMilestone && fb.celebrationTitle != null) {
      _showCelebrationDialog(
        title: fb.celebrationTitle!,
        message: fb.celebrationMessage ?? '',
        pointsDelta: fb.pointsDelta,
      );
    } else if (fb.celebrationTitle != null && fb.pointsDelta >= 0) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.primaryDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fb.celebrationTitle!,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              if (fb.celebrationMessage != null) ...[
                const SizedBox(height: 2),
                Text(
                  fb.celebrationMessage!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
  }

  void _showCelebrationDialog({
    required String title,
    required String message,
    required int pointsDelta,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: goldAccent, width: 1.5),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              YemeniStarBadge(
                size: 72,
                fillColor: goldAccent.withValues(alpha: 0.20),
                borderColor: goldAccent,
                child: Icon(
                  CupertinoIcons.sparkles,
                  color: goldAccent,
                  size: 32,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                ),
              ),
              if (pointsDelta > 0) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '+$pointsDelta نقطة همّة',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: isDark ? goldAccent : AppColors.primary,
                    ),
                  ),
                ),
              ],
              if (message.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, height: 1.55),
                ),
              ],
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('الحمد لله، واصل التقدّم'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onSingleTapPrayer(PrayerId prayer) async {
    final fb = await PrayerTrackerService.tapSinglePrayerAction(
      dateIso: _dayRecord.dateIso,
      prayer: prayer,
      settings: _settings,
      nowOverride: _effectiveNow,
      analyticsWindowDays: _windowDays,
    );
    _applyFeedback(fb);
  }

  Future<void> _onUndoPrayer(PrayerId prayer) async {
    final persisted = await PrayerTrackerService.getRecordForIso(_dayRecord.dateIso);
    final st = persisted.statuses[prayer] ?? PrayerStatus.none;
    if (st == PrayerStatus.none) return;
    final fb = await PrayerTrackerService.setPrayerStatus(
      dateIso: _dayRecord.dateIso,
      prayer: prayer,
      status: st, // toggles back to none
      nowOverride: _effectiveNow,
      analyticsWindowDays: _windowDays,
    );
    _applyFeedback(fb);
  }

  Future<void> _onClaimDailyVault() async {
    final fb = await PrayerTrackerService.claimDailyVault(
      dateIso: _dayRecord.dateIso,
      nowOverride: _effectiveNow,
      analyticsWindowDays: _windowDays,
    );
    _applyFeedback(fb);
  }

  Future<void> _onToggleSunnah(PrayerId prayer, {required bool isBefore}) async {
    final fb = await PrayerTrackerService.togglePrayerSunnah(
      dateIso: _dayRecord.dateIso,
      prayer: prayer,
      isBefore: isBefore,
      nowOverride: _effectiveNow,
      analyticsWindowDays: _windowDays,
    );
    _applyFeedback(fb);
  }

  Future<void> _onToggleExtra({bool? duha, bool? witr}) async {
    final fb = await PrayerTrackerService.toggleExtraNafila(
      dateIso: _dayRecord.dateIso,
      duha: duha,
      witr: witr,
      nowOverride: _effectiveNow,
      analyticsWindowDays: _windowDays,
    );
    _applyFeedback(fb);
  }

  Future<void> _changeDay(int deltaDays) async {
    final now = _effectiveNow;
    final today = DateTime(now.year, now.month, now.day);
    final candidate = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    ).add(Duration(days: deltaDays));
    if (candidate.isAfter(today)) return;
    _selectedDate = candidate;
    await _loadAll(silent: true);
  }

  Future<void> _editPersonalRewardGoal() async {
    final ctrl = TextEditingController(text: _personalReward);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('مكافأتي الشخصية للالتزام'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'حدّد مكافأة حلال تُكافئ بها نفسك عندما تُتم ٧ أيام متتالية من الصلاة في وقتها:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'مثال: قهوة مختصة، كتاب جديد، أو نزهة عائلية...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (saved != null) {
      await PrayerTrackerService.setPersonalRewardGoal(saved);
      if (mounted) setState(() => _personalReward = saved.trim());
    }
  }

  void _showPrayerAcademySheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: Theme.of(ctx).cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.book_fill, color: goldAccent),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'أكاديمية الصلاة على وقتها والنوافل',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(CupertinoIcons.xmark_circle_fill),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      children: const [
                        _AcademyCard(
                          title: '١. أحب الأعمال إلى الله: الصلاة على وقتها',
                          body:
                              'سُئِل النبي ﷺ: أَيُّ الْعَمَلِ أَحَبُّ إِلَى اللَّهِ؟ قَالَ: «الصَّلَاةُ عَلَى وَقْتِهَا» [متفق عليه].\n'
                              '• الاستعداد قبل الأذان بـ ١٠ دقائق بالوضوء يقطع طريق التسويف.\n'
                              '• لا تُؤخّر الصلاة عن أول وقتها إلا لعذرٍ معتبر، وتذكّر: «مَنْ صَلَّى الْبَرْدَيْنِ (الفجر والعصر) دَخَلَ الْجَنَّةَ» [متفق عليه].',
                        ),
                        SizedBox(height: 10),
                        _AcademyCard(
                          title: '٢. السنن الرواتب المؤكدة (١٢ ركعة = بيت في الجنة)',
                          body:
                              'قال النبي ﷺ: «مَنْ صَلَّى اثْنَتَيْ عَشْرَةَ رَكْعَةً فِي يَوْمٍ وَلَيْلَةٍ بُنِيَ لَهُ بِهِنَّ بَيْتٌ فِي الْجَنَّةِ» [رواه مسلم]:\n'
                              '• قبل الفجر: ركعتان (خير من الدنيا وما فيها).\n'
                              '• قبل الظهر: ٤ ركعات (بتسليمتين).\n'
                              '• بعد الظهر: ركعتان.\n'
                              '• بعد المغرب: ركعتان.\n'
                              '• بعد العشاء: ركعتان.',
                        ),
                        SizedBox(height: 10),
                        _AcademyCard(
                          title: '٣. نوافل عظيمة الأجر طوال اليوم',
                          body:
                              '• صلاة الضحى: من بعد الشروق بربع ساعة إلى قبيل الظهر، أقلها ركعتان وتجزئ عن صدقة ٣٦٠ مفصلاً [صحيح مسلم].\n'
                              '• أربع قبل العصر: «رَحِمَ اللَّهُ امْرَأً صَلَّى قَبْلَ الْعَصْرِ أَرْبَعًا» [أبو داود والترمذي].\n'
                              '• صلاة الوتر: «اجْعَلُوا آخِرَ صَلَاتِكُمْ بِاللَّيْلِ وِتْرًا» [متفق عليه]، ولو ركعة قبل النوم.',
                        ),
                        SizedBox(height: 10),
                        _AcademyCard(
                          title: '٤. كيف تُدمن الصلاة في وقتها خطوة بخطوة؟',
                          body:
                              '• فعّل «منبّه التبكير» أسفل البطاقة لتستعد قبل الأذان بعشر دقائق.\n'
                              '• راقب في قسم التحليلات أي صلاة تتأخر فيها أكثر وعالج سببها (كالنوم المبكر لصلاة الفجر أو ضبط المنبّه لصلاة العصر).\n'
                              '• اجعل إتمام الـ ١٢ ركعة راتبة عهداً يومياً، وافرح بارتقاء رتبتك وأوسمتك في التطبيق.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;

    if (_loading || _analytics == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final summary = _analytics!;
    final now = _effectiveNow;
    final windows = PrayerTrackerService.computeWindowsForDate(
      _dayRecord.dateIso,
      _settings,
    );
    final isToday = PrayerTrackerService.dateToIso(now) == _dayRecord.dateIso;

    if (widget.mode == PrayerMonitorMode.reportsAndRewards) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildRewardHeroCard(summary, isDark, goldAccent),
          const SizedBox(height: 12),
          _buildPersonalRewardCard(summary, isDark, goldAccent),
          const SizedBox(height: 16),
          _buildLateAnalyticsSection(summary, isDark, goldAccent),
          const SizedBox(height: 18),
          _buildBadgesSection(summary, isDark, goldAccent),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isToday) ...[
          _buildLiveSpotlightCard(windows, now, isDark, goldAccent),
          const SizedBox(height: 12),
        ],
        _buildQuickPrayerToolsRow(isDark, goldAccent),
        const SizedBox(height: 12),
        _buildDailyVaultCard(isDark, goldAccent),
        const SizedBox(height: 14),
        _buildDailyPrayersCard(windows, now, isToday, isDark, goldAccent),
        const SizedBox(height: 16),
        _buildCoachingSection(isDark, goldAccent),
      ],
    );
  }

  Widget _buildQuickPrayerToolsRow(bool isDark, Color goldAccent) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(builder: (_) => const QiblaCompassScreen()),
              );
            },
            icon: const Icon(CupertinoIcons.compass_fill, size: 17),
            label: const Text(
              'اتجاه القبلة',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: isDark ? goldAccent : AppColors.primary,
              backgroundColor: Theme.of(context).cardColor,
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(
                  builder: (_) => const RamadanImsakiyahScreen(
                    initialCurrentMonth: true,
                  ),
                ),
              );
            },
            icon: const Icon(CupertinoIcons.calendar, size: 17),
            label: const Text(
              'المواقيت الشهرية',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: isDark ? goldAccent : AppColors.primary,
              backgroundColor: Theme.of(context).cardColor,
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatRemainingDuration(Duration d) {
    if (d.inMinutes <= 0) return 'أقل من دقيقة';
    final hours = d.inHours;
    final mins = d.inMinutes % 60;
    if (hours > 0 && mins > 0) return '$hours س و$mins د';
    if (hours > 0) return '$hours س';
    return '$mins د';
  }

  Widget _buildLiveSpotlightCard(
    Map<PrayerId, PrayerTimeWindow> windows,
    DateTime now,
    bool isDark,
    Color goldAccent,
  ) {
    PrayerId? openPrayer;
    PrayerWindowPhase? openPhase;
    for (final p in PrayerId.values) {
      final st = _dayRecord.statuses[p]!;
      final phase = windows[p]!.phaseAt(now);
      if (st == PrayerStatus.none &&
          (phase == PrayerWindowPhase.onTime ||
              phase == PrayerWindowPhase.late)) {
        openPrayer = p;
        openPhase = phase;
        break;
      }
    }

    if (openPrayer != null && openPhase != null) {
      final win = windows[openPrayer]!;
      final isOnTime = openPhase == PrayerWindowPhase.onTime;
      final cutoff = isOnTime ? win.onTimeEnd : win.end;
      final rem = cutoff.difference(now);
      final accent = isOnTime ? AppColors.success : AppColors.warning;
      final title = openPrayer.displayNameForDate(_dayRecord.dateIso);

      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.6), width: 1.2),
        ),
        child: Row(
          children: [
            Icon(
              isOnTime
                  ? CupertinoIcons.sparkles
                  : CupertinoIcons.exclamationmark_circle_fill,
              color: accent,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isOnTime
                        ? 'الفرصة الذهبية الآن: صلاة $title'
                        : 'أدرك صلاة $title قبل خروج وقتها!',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : accent,
                    ),
                  ),
                  Text(
                    isOnTime
                        ? 'متبقي ${_formatRemainingDuration(rem)} لتُحسب في وقتها'
                        : 'يخرج وقتها نهائياً بعد ${_formatRemainingDuration(rem)}',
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
            FilledButton(
              onPressed: () => _onSingleTapPrayer(openPrayer!),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                isOnTime ? 'صلّيت ✓' : 'صلّيت ⏱',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Next upcoming prayer
    PrayerId? nextPrayer;
    for (final p in PrayerId.values) {
      if (windows[p]!.phaseAt(now) == PrayerWindowPhase.upcoming) {
        nextPrayer = p;
        break;
      }
    }
    if (nextPrayer == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: goldAccent.withValues(alpha: 0.4),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            Icon(CupertinoIcons.moon_stars_fill, color: goldAccent, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'انتهت صلوات اليوم — اختم يومك بصلاة الوتر وتهيّأ لصلاة الفجر.',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    final nextWin = windows[nextPrayer]!;
    final rem = nextWin.start.difference(now);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
          Icon(CupertinoIcons.clock_fill, color: goldAccent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'الصلاة القادمة: ${nextPrayer.displayNameForDate(_dayRecord.dateIso)} '
              '(${PrayerCalculator.formatTime12Ar(nextWin.start)}) • '
              'متبقي ${_formatRemainingDuration(rem)}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyVaultCard(bool isDark, Color goldAccent) {
    final claimed = _dayRecord.vaultClaimed;
    final eligible = _dayRecord.isVaultEligible;
    final progressCount = _dayRecord.onTimeCount.clamp(0, 3);
    return InkWell(
      onTap: (eligible && !claimed) ? _onClaimDailyVault : null,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          gradient: (eligible && !claimed)
              ? LinearGradient(
                  colors: [
                    goldAccent.withValues(alpha: 0.25),
                    AppColors.primary.withValues(alpha: 0.14),
                  ],
                )
              : null,
          color: (eligible && !claimed) ? null : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: claimed
                ? AppColors.success
                : (eligible
                    ? goldAccent
                    : (isDark ? AppColors.darkBorder : AppColors.border)),
            width: eligible && !claimed ? 1.3 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Icon(
              claimed
                  ? CupertinoIcons.checkmark_seal_fill
                  : (eligible
                      ? CupertinoIcons.gift_fill
                      : CupertinoIcons.lock_fill),
              color: claimed
                  ? AppColors.success
                  : (eligible ? goldAccent : Colors.grey),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    claimed
                        ? 'فُتح صندوق المكافأة اليومية (+٢٥ نقطة)'
                        : (eligible
                            ? 'صندوق المكافأة اليومية جاهز! اضغط لفتحه (+٢٥ نقطة)'
                            : 'صندوق المكافأة اليومية (أتمّ ٣ صلوات في وقتها أو الرواتب)'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (!claimed && !eligible) ...[
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: progressCount / 3.0,
                        minHeight: 4,
                        color: goldAccent,
                        backgroundColor: isDark
                            ? AppColors.darkBorder
                            : AppColors.surfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRewardHeroCard(
    PrayerAnalyticsSummary summary,
    bool isDark,
    Color goldAccent,
  ) {
    final tier = summary.rank;
    final double tierProgress;
    final String nextText;
    if (tier.nextMinPoints == null) {
      tierProgress = 1.0;
      nextText = 'بلغت أعلى رتبة في المحافظة — ثبّتك الله!';
    } else {
      final span = (tier.nextMinPoints! - tier.minPoints).clamp(1, 10000);
      tierProgress = ((summary.totalPoints - tier.minPoints) / span)
          .clamp(0.0, 1.0);
      final remainingPts = (tier.nextMinPoints! - summary.totalPoints).clamp(0, 10000);
      nextText = 'باقي $remainingPts نقطة للوصول إلى رتبة «${tier.nextTitle}»';
    }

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
          border: Border.all(
            color: goldAccent.withValues(alpha: 0.45),
            width: 0.9,
          ),
        ),
        child: Stack(
          children: [
            const YemeniQamariyaBackdrop(
              color: AppColors.goldLight,
              opacity: 0.09,
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      YemeniStarBadge(
                        size: 58,
                        fillColor: AppColors.accent.withValues(alpha: 0.25),
                        borderColor: AppColors.goldLight.withValues(alpha: 0.85),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'م${tier.level}',
                              style: const TextStyle(
                                color: AppColors.goldLight,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'نظام المكافأة • المستوى ${tier.level}',
                              style: TextStyle(
                                color: AppColors.goldLight.withValues(alpha: 0.92),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              tier.title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${summary.totalPoints} نقطة همّة • سلسلة ٥/٥: ${summary.currentOnTimeStreak} يوم',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.88),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: tierProgress,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      color: AppColors.goldLight,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    nextText,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.goldLight.withValues(alpha: 0.35),
                        width: 0.7,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.house_fill,
                          color: AppColors.goldLight,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _dayRecord.isBaitFilJannahComplete
                                ? 'أتممت رواتب اليوم (${_dayRecord.rawatibTargetRakaat}/${_dayRecord.rawatibTargetRakaat} ركعة) — بُني لك بيت في الجنة بإذن الله!'
                                : 'السنن الرواتب اليوم: ${_dayRecord.rawatibRakaatDone} من ${_dayRecord.isFriday ? '١٠ ركعات (بعدية الجمعة ٤)' : '١٢ ركعة'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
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
    );
  }

  Widget _buildPersonalRewardCard(
    PrayerAnalyticsSummary summary,
    bool isDark,
    Color goldAccent,
  ) {
    final streakRatio = (summary.currentOnTimeStreak / 7).clamp(0.0, 1.0);
    final goalReached = summary.currentOnTimeStreak >= 7;
    return InkWell(
      onTap: _editPersonalRewardGoal,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: goalReached
                ? AppColors.success
                : goldAccent.withValues(alpha: 0.4),
            width: goalReached ? 1.4 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: goldAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                goalReached ? CupertinoIcons.gift_fill : CupertinoIcons.gift,
                color: goalReached ? AppColors.success : goldAccent,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _personalReward.isEmpty
                        ? 'حدّد مكافأتك الشخصية (تحدي ٧ أيام بلا تأخير)'
                        : 'مكافأتك عند ٧ أيام التزام: $_personalReward',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: streakRatio,
                      minHeight: 5,
                      color: goalReached ? AppColors.success : goldAccent,
                      backgroundColor: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    goalReached
                        ? 'مبارك! استحققت مكافأتك الشخصية'
                        : '${summary.currentOnTimeStreak} من ٧ أيام متتالية في وقتها • اضغط للتعديل',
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
            Icon(
              CupertinoIcons.pencil_circle,
              color: goldAccent,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyPrayersCard(
    Map<PrayerId, PrayerTimeWindow> windows,
    DateTime now,
    bool isToday,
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
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الصلوات الخمس والسنن الرواتب',
                      style: AppTextStyles.titleSmall.copyWith(
                        fontSize: 16,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      isToday
                          ? 'اليوم • ${formatFriendlyArabicDate(_dayRecord.dateIso)}'
                          : formatFriendlyArabicDate(_dayRecord.dateIso),
                      style: TextStyle(
                        fontSize: 12,
                        color: goldAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'اليوم السابق',
                onPressed: () => _changeDay(-1),
                icon: const Icon(CupertinoIcons.chevron_right_circle, size: 22),
              ),
              IconButton(
                tooltip: 'اليوم التالي',
                onPressed: isToday ? null : () => _changeDay(1),
                icon: Icon(
                  CupertinoIcons.chevron_left_circle,
                  size: 22,
                  color: isToday ? Colors.grey.withValues(alpha: 0.35) : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _MiniBadgePill(
                label: 'في وقتها: ${_dayRecord.onTimeCount}/٥',
                color: AppColors.success,
              ),
              const SizedBox(width: 6),
              if (_dayRecord.lateCount > 0) ...[
                _MiniBadgePill(
                  label: 'متأخرة: ${_dayRecord.lateCount}',
                  color: AppColors.warning,
                ),
                const SizedBox(width: 6),
              ],
              _MiniBadgePill(
                label:
                    'الرواتب: ${_dayRecord.rawatibRakaatDone}/${_dayRecord.isFriday ? '١٠' : '١٢'} ركعة',
                color: goldAccent,
              ),
            ],
          ),
          if (_dayRecord.isFriday) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: goldAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: goldAccent.withValues(alpha: 0.45),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(CupertinoIcons.sparkles, color: goldAccent, size: 17),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'يوم الجمعة: صلاة الجمعة ركعتان مع الخطبتين، وليس قبلها راتبة بل تبكير وتحية المسجد، وسنتها البعدية ٤ ركعات.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          /// ── 5-Node Daily Prayer Combo Chain ──
          Row(
            children: List.generate(PrayerId.values.length, (i) {
              final p = PrayerId.values[i];
              final st = _dayRecord.statuses[p]!;
              final nodeColor = switch (st) {
                PrayerStatus.onTime => AppColors.success,
                PrayerStatus.late => AppColors.warning,
                PrayerStatus.missed => Colors.redAccent,
                PrayerStatus.none => isDark
                    ? AppColors.darkBorder
                    : AppColors.surfaceVariant,
              };
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: nodeColor,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          switch (st) {
                            PrayerStatus.onTime => Icons.check_rounded,
                            PrayerStatus.late => Icons.schedule_rounded,
                            PrayerStatus.missed => Icons.close_rounded,
                            PrayerStatus.none => Icons.circle_outlined,
                          },
                          size: 14,
                          color: st == PrayerStatus.none
                              ? Colors.grey
                              : Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        p.displayNameForDate(_dayRecord.dateIso),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          const SanaaniFriezeDivider(),
          const SizedBox(height: 12),
          ...PrayerId.values.map((prayer) {
            final st = _dayRecord.statuses[prayer]!;
            final win = windows[prayer]!;
            final phase = win.phaseAt(now);
            final startStr = PrayerCalculator.formatTime12Ar(win.start);
            final onTimeEndStr = PrayerCalculator.formatTime12Ar(win.onTimeEnd);
            final endStr = PrayerCalculator.formatTime12Ar(win.end);
            final beforeDone = _dayRecord.sunnahBeforeDone[prayer] ?? false;
            final afterDone = _dayRecord.sunnahAfterDone[prayer] ?? false;
            final title = prayer.displayNameForDate(_dayRecord.dateIso);
            final rakaatCount = prayer.fardRakaatForDate(_dayRecord.dateIso);
            final beforeLbl = prayer.beforeLabelForDate(_dayRecord.dateIso);
            final afterLbl = prayer.afterLabelForDate(_dayRecord.dateIso);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceVariant.withValues(alpha: 0.6)
                    : AppColors.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: st == PrayerStatus.onTime
                      ? AppColors.success.withValues(alpha: 0.5)
                      : st == PrayerStatus.late
                          ? AppColors.warning.withValues(alpha: 0.6)
                          : st == PrayerStatus.missed
                              ? Colors.redAccent.withValues(alpha: 0.5)
                              : (isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border),
                  width: st == PrayerStatus.none ? 0.7 : 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _dayRecord.isFriday && prayer == PrayerId.dhuhr
                                  ? '(ركعتان + الخطبتان)'
                                  : '($rakaatCount ركعات)',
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
                      Text(
                        '$startStr - $endStr',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: goldAccent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'الوقت المختار (في وقتها) حتى $onTimeEndStr'
                    '${prayer == PrayerId.isha ? ' • ينتهي بنصف الليل الشرعي' : ''}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _SinglePrayerActionButton(
                    prayerTitle: title,
                    prayer: prayer,
                    recordedStatus: st,
                    phase: phase,
                    window: win,
                    remainingLabel: switch (phase) {
                      PrayerWindowPhase.upcoming =>
                        _formatRemainingDuration(win.start.difference(now)),
                      PrayerWindowPhase.onTime =>
                        _formatRemainingDuration(win.onTimeEnd.difference(now)),
                      PrayerWindowPhase.late =>
                        _formatRemainingDuration(win.end.difference(now)),
                      PrayerWindowPhase.expired => endStr,
                    },
                    onPrimaryTap: () => _onSingleTapPrayer(prayer),
                    onUndoTap: (st == PrayerStatus.onTime ||
                                st == PrayerStatus.late) &&
                            phase != PrayerWindowPhase.expired
                        ? () => _onUndoPrayer(prayer)
                        : null,
                  ),
                  if (beforeLbl != null || afterLbl != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (beforeLbl != null)
                          _SunnahToggleChip(
                            label: beforeLbl,
                            done: beforeDone,
                            isOptional: prayer.hasOptionalBeforeNafila ||
                                (_dayRecord.isFriday &&
                                    prayer == PrayerId.dhuhr),
                            onTap: () =>
                                _onToggleSunnah(prayer, isBefore: true),
                          ),
                        if (afterLbl != null)
                          _SunnahToggleChip(
                            label: afterLbl,
                            done: afterDone,
                            isOptional: false,
                            onTap: () =>
                                _onToggleSunnah(prayer, isBefore: false),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Text(
            'النوافل اليومية المكمّلة (+١٥ نقطة لكل نافلة)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: goldAccent,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _SunnahToggleChip(
                  label: 'صلاة الضحى (٢-٨)',
                  done: _dayRecord.duhaDone,
                  isOptional: false,
                  onTap: () => _onToggleExtra(duha: !_dayRecord.duhaDone),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SunnahToggleChip(
                  label: 'صلاة الوتر',
                  done: _dayRecord.witrDone,
                  isOptional: false,
                  onTap: () => _onToggleExtra(witr: !_dayRecord.witrDone),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLateAnalyticsSection(
    PrayerAnalyticsSummary summary,
    bool isDark,
    Color goldAccent,
  ) {
    final mostDelayed = summary.mostDelayedPrayer;
    final mostDelayedStat =
        mostDelayed != null ? summary.perPrayer[mostDelayed] : null;
    final todayIso = PrayerTrackerService.dateToIso(DateTime.now());

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'إحصائيات التأخير والمحافظة',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 16,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceVariant
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.border,
                    width: 0.7,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _WindowChip(
                      label: '٧ أيام',
                      selected: _windowDays == 7,
                      onTap: () {
                        _windowDays = 7;
                        _loadAll(silent: true);
                      },
                    ),
                    _WindowChip(
                      label: 'شهري',
                      selected: _windowDays == 30,
                      onTap: () {
                        _windowDays = 30;
                        _loadAll(silent: true);
                      },
                    ),
                    _WindowChip(
                      label: '٣ أشهر',
                      selected: _windowDays == 90,
                      onTap: () {
                        _windowDays = 90;
                        _loadAll(silent: true);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showPrintReportSheet(summary),
              icon: const Icon(CupertinoIcons.printer_fill, size: 17),
              label: const Text('معاينة وطباعة تقرير الالتزام'),
              style: OutlinedButton.styleFrom(
                foregroundColor: isDark ? goldAccent : AppColors.primary,
                side: BorderSide(color: goldAccent.withValues(alpha: 0.55)),
                padding: const EdgeInsets.symmetric(vertical: 9),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _AnalyticsKpiBox(
                  title: 'في وقتها',
                  value: '${summary.onTimeOverallPercent.round()}%',
                  sub: '${summary.totalOnTime} صلاة',
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AnalyticsKpiBox(
                  title: 'أيام فيها تأخير',
                  value: '${summary.daysWithLateOrMissed}',
                  sub: '${summary.totalLate} متأخرة • ${summary.totalMissed} فاتت',
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _AnalyticsKpiBox(
                  title: 'أفضل سلسلة ٥/٥',
                  value: '${summary.bestOnTimeStreak} ي',
                  sub: '${summary.perfectDaysCount} يوم مثالي',
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: goldAccent.withValues(alpha: isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: goldAccent.withValues(alpha: 0.35),
                width: 0.7,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SunnahCounterMini(
                  label: 'بيوت في الجنة',
                  value: '${summary.windowRawatibFullDaysCount}',
                  color: AppColors.primary,
                ),
                _SunnahCounterMini(
                  label: 'ركعات الرواتب',
                  value: '${summary.windowRawatibRakaatTotal}',
                  color: goldAccent,
                ),
                _SunnahCounterMini(
                  label: 'الضحى',
                  value: '${summary.windowDuhaDays}',
                  color: AppColors.success,
                ),
                _SunnahCounterMini(
                  label: 'الوتر',
                  value: '${summary.windowWitrDays}',
                  color: AppColors.secondary,
                ),
              ],
            ),
          ),
          if (summary.weeklyTrendBuckets.length > 1) ...[
            const SizedBox(height: 14),
            Text(
              'مسار التطوّر عبر الأسابيع (${summary.periodTitleAr})',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: goldAccent,
              ),
            ),
            const SizedBox(height: 8),
            ...summary.weeklyTrendBuckets.map((b) {
              final pct = (b.onTimePercent / 100.0).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${b.label} (${b.rangeLabel})',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          b.totalLogged == 0
                              ? 'لا توجد بيانات'
                              : '${b.onTimePercent.round()}% • ${b.totalRawatibRakaat} ركعة رواتب',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 5,
                        color: pct >= 0.85
                            ? AppColors.success
                            : pct >= 0.6
                                ? goldAccent
                                : AppColors.warning,
                        backgroundColor: isDark
                            ? AppColors.darkBorder
                            : AppColors.surfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (mostDelayed != null && mostDelayedStat != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.exclamationmark_triangle_fill,
                    color: AppColors.warning,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'أكثر صلاة تحتاج منك انتباهاً: صلاة ${mostDelayed.displayNameForDate(_dayRecord.dateIso)} '
                      '(تأخرت ${mostDelayedStat.lateCount} مرة'
                      '${mostDelayedStat.missedCount > 0 ? ' وفاتت ${mostDelayedStat.missedCount}' : ''}). '
                      '${mostDelayed == PrayerId.fajr ? 'نم مبكراً وضع المنبّه بعيداً عن السرير!' : 'استعد بالوضوء قبل الأذان بـ ١٠ دقائق!'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'خريطة الصلوات الخمس (من السبت إلى الجمعة)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: goldAccent,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 72),
              ...List.generate(summary.recentRecords.length, (idx) {
                final rec = summary.recentRecords[idx];
                final dName =
                    PrayerReportService.weekDayNamesSatToFri[idx % 7];
                final isCurrentDay = rec.dateIso == todayIso;
                return Expanded(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 3, vertical: 2),
                      decoration: isCurrentDay
                          ? BoxDecoration(
                              color: goldAccent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            )
                          : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          dName,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: isCurrentDay
                                ? goldAccent
                                : (isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 6),
          ...PrayerId.values.map((p) {
            final rowTitle = p.displayNameForDate(_dayRecord.dateIso);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      rowTitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  ...summary.recentRecords.map((rec) {
                    final st = rec.statuses[p]!;
                    final dotColor = switch (st) {
                      PrayerStatus.onTime => AppColors.success,
                      PrayerStatus.late => AppColors.warning,
                      PrayerStatus.missed => Colors.redAccent,
                      PrayerStatus.none => isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceVariant,
                    };
                    return Expanded(
                      child: Center(
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
          const SizedBox(height: 12),
          Text(
            'نسبة الالتزام لكل صلاة',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: goldAccent,
            ),
          ),
          const SizedBox(height: 8),
          ...PrayerId.values.map((p) {
            final stat = summary.perPrayer[p]!;
            final pct = stat.onTimePercent / 100.0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.displayNameForDate(_dayRecord.dateIso),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        stat.totalLogged == 0
                            ? 'لم تُسجّل بعد'
                            : 'وقتها ${stat.onTimeCount} • متأخرة ${stat.lateCount}'
                                '${stat.missedCount > 0 ? ' • فاتت ${stat.missedCount}' : ''}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 6,
                      color: stat.delayBurden > 0
                          ? AppColors.warning
                          : AppColors.success,
                      backgroundColor: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 10),
          Text(
            'الأيام التي صُلّي فيها متأخراً أو فاتت صلاة',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: goldAccent,
            ),
          ),
          const SizedBox(height: 6),
          if (summary.lateDays.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'سجلك ناصع في هذه الفترة! لم تُسجّل أي صلاة متأخرة.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.success,
                ),
              ),
            )
          else
            ...summary.lateDays.take(10).map((d) {
              final lateNames = d.latePrayers
                  .map((p) => p.displayNameForDate(d.dateIso))
                  .join('، ');
              final missedNames = d.missedPrayers
                  .map((p) => p.displayNameForDate(d.dateIso))
                  .join('، ');
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceVariant
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.clock_fill,
                      size: 16,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatFriendlyArabicDate(d.dateIso),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (lateNames.isNotEmpty)
                            Text(
                              'متأخرة: $lateNames',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (missedNames.isNotEmpty)
                            Text(
                              'فاتت: $missedNames',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  void _showPrintReportSheet(PrayerAnalyticsSummary initialSummary) {
    final boundaryKey = GlobalKey();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final todayIso = PrayerTrackerService.dateToIso(DateTime.now());
    int reportWindowDays = initialSummary.windowDays;
    PrayerAnalyticsSummary activeSummary = initialSummary;
    bool switchingPeriod = false;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> switchScope(int days) async {
            if (days == reportWindowDays) return;
            setSheetState(() => switchingPeriod = true);
            final next = await PrayerTrackerService.getAnalytics(
              windowDays: days,
            );
            if (!ctx.mounted) return;
            setSheetState(() {
              reportWindowDays = days;
              activeSummary = next;
              switchingPeriod = false;
            });
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: DraggableScrollableSheet(
              initialChildSize: 0.88,
              minChildSize: 0.55,
              maxChildSize: 0.96,
              expand: false,
              builder: (ctx, scrollCtrl) => Container(
                decoration: BoxDecoration(
                  color: Theme.of(ctx).cardColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkBorder : AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                        child: Row(
                          children: [
                            Icon(CupertinoIcons.printer_fill, color: goldAccent),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'التقرير الاحترافي للطباعة',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(CupertinoIcons.xmark_circle_fill),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceVariant
                                : AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Center(
                                  child: _WindowChip(
                                    label: 'أسبوعي (٧)',
                                    selected: reportWindowDays == 7,
                                    onTap: () => switchScope(7),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Center(
                                  child: _WindowChip(
                                    label: 'شهري (٣٠)',
                                    selected: reportWindowDays == 30,
                                    onTap: () => switchScope(30),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Center(
                                  child: _WindowChip(
                                    label: '٣ أشهر (٩٠)',
                                    selected: reportWindowDays == 90,
                                    onTap: () => switchScope(90),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: switchingPeriod
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                ),
                              )
                            : ListView(
                                controller: scrollCtrl,
                                padding: const EdgeInsets.all(16),
                                children: [
                                  RepaintBoundary(
                                    key: boundaryKey,
                                    child: _PrintableReportCard(
                                      summary: activeSummary,
                                      cityName: _settings.cityName,
                                      dateIso: todayIso,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Builder(
                              builder: (btnCtx) => ElevatedButton.icon(
                                onPressed: () async {
                                  await RamadanShareService
                                      .captureAndShareWidget(
                                    boundaryKey,
                                    fileName:
                                        'prayer_report_${reportWindowDays}d_$todayIso',
                                    shareText: activeSummary.periodTitleAr,
                                    context: btnCtx,
                                  );
                                },
                                icon: const Icon(
                                  CupertinoIcons.printer,
                                  size: 18,
                                ),
                                label: const Text(
                                  'طباعة / مشاركة التقرير المصوّر',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Builder(
                                    builder: (btnCtx) => OutlinedButton.icon(
                                      onPressed: () async {
                                        final html = PrayerReportService
                                            .buildPrintableHtml(
                                          summary: activeSummary,
                                          cityName: _settings.cityName,
                                          hijriOffsetDays:
                                              _settings.hijriOffsetDays,
                                        );
                                        await RamadanShareService
                                            .exportAndShareFile(
                                          content: html,
                                          fileName:
                                              'prayer_report_${reportWindowDays}d_$todayIso.html',
                                          shareText:
                                              '${activeSummary.periodTitleAr} (ملف طباعة A4)',
                                          context: btnCtx,
                                        );
                                      },
                                      icon: const Icon(
                                        CupertinoIcons.doc_richtext,
                                        size: 16,
                                      ),
                                      label: const Text('ملف طباعة A4 HTML'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: isDark
                                            ? goldAccent
                                            : AppColors.primary,
                                        side: BorderSide(
                                          color: goldAccent.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      final txt = PrayerReportService
                                          .buildPlainTextReport(
                                        summary: activeSummary,
                                        cityName: _settings.cityName,
                                        hijriOffsetDays:
                                            _settings.hijriOffsetDays,
                                      );
                                      Clipboard.setData(
                                        ClipboardData(text: txt),
                                      );
                                      Navigator.pop(ctx);
                                      ScaffoldMessenger.maybeOf(context)
                                          ?.showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'تم نسخ التقرير النصي',
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      CupertinoIcons.doc_on_doc,
                                      size: 16,
                                    ),
                                    label: const Text('نسخ التقرير'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isDark
                                          ? goldAccent
                                          : AppColors.primary,
                                      side: BorderSide(
                                        color: goldAccent.withValues(
                                          alpha: 0.55,
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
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
            ),
          );
        },
      ),
    );
  }

  Widget _buildBadgesSection(
    PrayerAnalyticsSummary summary,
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
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.rosette, color: goldAccent, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'الأوسمة والمكافآت',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
              ),
              Text(
                '${summary.badges.where((b) => b.unlocked).length} / ${summary.badges.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: goldAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...summary.badges.map((badge) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: badge.unlocked
                    ? AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.08)
                    : (isDark
                        ? AppColors.darkSurfaceVariant
                        : AppColors.background),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: badge.unlocked
                      ? goldAccent.withValues(alpha: 0.65)
                      : (isDark ? AppColors.darkBorder : AppColors.border),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    badge.unlocked
                        ? CupertinoIcons.checkmark_seal_fill
                        : CupertinoIcons.lock_fill,
                    color: badge.unlocked ? goldAccent : Colors.grey,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          badge.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          badge.description,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        if (!badge.unlocked) ...[
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: badge.progressFraction,
                              minHeight: 4,
                              color: goldAccent,
                              backgroundColor: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.surfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCoachingSection(bool isDark, Color goldAccent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.bell_circle_fill, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'منبّه التبكير للصلاة (قبل الأذان بـ ١٠ د)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'يُذكّرك بالوضوء والتهيؤ للصلاة في أول وقتها',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _earlyReminders,
                activeThumbColor: AppColors.primary,
                onChanged: (v) async {
                  await PrayerTrackerService.setEarlyRemindersEnabled(v);
                  if (mounted) setState(() => _earlyReminders = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _showPrayerAcademySheet,
              icon: const Icon(CupertinoIcons.book_fill, size: 18),
              label: const Text('تعلّم فضل الصلاة على وقتها والسنن الرواتب'),
              style: OutlinedButton.styleFrom(
                foregroundColor: isDark ? goldAccent : AppColors.primary,
                side: BorderSide(color: goldAccent.withValues(alpha: 0.55)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          if (widget.onOpenReports != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: widget.onOpenReports,
                icon: const Icon(CupertinoIcons.chart_bar_fill, size: 17),
                label: const Text(
                  'عرض التقارير والأوسمة ونظام النقاط في «تقدمي»',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SinglePrayerActionButton extends StatelessWidget {
  final String prayerTitle;
  final PrayerId prayer;
  final PrayerStatus recordedStatus;
  final PrayerWindowPhase phase;
  final PrayerTimeWindow window;
  final String remainingLabel;
  final VoidCallback onPrimaryTap;
  final VoidCallback? onUndoTap;

  const _SinglePrayerActionButton({
    required this.prayerTitle,
    required this.prayer,
    required this.recordedStatus,
    required this.phase,
    required this.window,
    required this.remainingLabel,
    required this.onPrimaryTap,
    this.onUndoTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pts = prayer == PrayerId.fajr ? 30 : 25;

    // Case 1: Already recorded as onTime / late
    if (recordedStatus == PrayerStatus.onTime ||
        recordedStatus == PrayerStatus.late) {
      final isOnTime = recordedStatus == PrayerStatus.onTime;
      final c = isOnTime ? AppColors.success : AppColors.warning;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: c.withValues(alpha: isDark ? 0.24 : 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: [
            Icon(
              isOnTime
                  ? CupertinoIcons.checkmark_alt_circle_fill
                  : CupertinoIcons.clock_fill,
              color: c,
              size: 19,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isOnTime
                    ? 'تمت الصلاة في وقتها ✓ (+$pts نقطة)'
                    : 'صُلّيت متأخرة عن أول الوقت ⏱ (+٥ نقاط)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : c,
                ),
              ),
            ),
            if (onUndoTap != null)
              GestureDetector(
                onTap: onUndoTap,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'تراجع',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : c,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Case 2: Upcoming (before Adhan -> locked)
    if (phase == PrayerWindowPhase.upcoming) {
      final startStr = PrayerCalculator.formatTime12Ar(window.start);
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkCard.withValues(alpha: 0.65)
              : AppColors.surfaceVariant.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(CupertinoIcons.lock_fill, size: 15, color: Colors.grey),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'يُفتح عند الأذان ($startStr) • متبقي $remainingLabel',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Case 3: Expired or missed -> automatic missed state
    if (recordedStatus == PrayerStatus.missed ||
        phase == PrayerWindowPhase.expired) {
      final endStr = PrayerCalculator.formatTime12Ar(window.end);
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: isDark ? 0.18 : 0.09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.xmark_circle_fill,
              size: 18,
              color: Colors.redAccent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'فاتت — انتهى وقتها عند $endStr',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.red[200] : Colors.red[800],
                ),
              ),
            ),
            InkWell(
              onTap: onPrimaryTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'توثيق القضاء',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.red[200] : Colors.red[900],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Case 4 & 5: Active open window (onTime vs late) — SINGLE SMART TAP BUTTON
    final isOnTime = phase == PrayerWindowPhase.onTime;
    final btnColor = isOnTime ? AppColors.success : AppColors.warning;
    return Material(
      color: btnColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPrimaryTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isOnTime
                    ? CupertinoIcons.checkmark_alt_circle_fill
                    : CupertinoIcons.clock_fill,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isOnTime
                          ? 'صلّيتُ $prayerTitle الآن ✓ (+$pts نقطة)'
                          : 'صلّيتُ $prayerTitle الآن ⏱ (متأخرة)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      isOnTime
                          ? 'الوقت المختار مفتوح • متبقي $remainingLabel'
                          : 'أدركها قبل خروج الوقت بعد $remainingLabel',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SunnahToggleChip extends StatelessWidget {
  final String label;
  final bool done;
  final bool isOptional;
  final VoidCallback onTap;

  const _SunnahToggleChip({
    required this.label,
    required this.done,
    required this.isOptional,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isOptional ? AppColors.accent : AppColors.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: done
              ? activeColor.withValues(alpha: isDark ? 0.25 : 0.12)
              : (isDark ? AppColors.darkCard : Colors.white),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: done
                ? activeColor
                : (isDark ? AppColors.darkBorder : AppColors.border),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
              size: 16,
              color: done ? activeColor : Colors.grey,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: done
                      ? (isDark ? Colors.white : activeColor)
                      : (isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadgePill extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadgePill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _AnalyticsKpiBox extends StatelessWidget {
  final String title;
  final String value;
  final String sub;
  final Color color;

  const _AnalyticsKpiBox({
    required this.title,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceVariant : AppColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AcademyCard extends StatelessWidget {
  final String title;
  final String body;

  const _AcademyCard({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceVariant : AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.7,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: const TextStyle(fontSize: 13, height: 1.7),
          ),
        ],
      ),
    );
  }
}

class _WindowChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _WindowChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = selected
        ? Colors.white
        : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary);
    final parts = label.split(' ');
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < parts.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Text(
                parts[i],
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrintableReportCard extends StatelessWidget {
  final PrayerAnalyticsSummary summary;
  final String cityName;
  final String dateIso;

  const _PrintableReportCard({
    required this.summary,
    required this.cityName,
    required this.dateIso,
  });

  @override
  Widget build(BuildContext context) {
    final eval = summary.masteryEvaluation;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accent, width: 1.3),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: AppColors.textPrimary, fontFamily: 'Cairo'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.periodTitleAr,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        '${summary.rank.title} • ${summary.totalPoints} نقطة همّة',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.heritageBrown,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.secondary],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        eval.code,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppColors.goldLight,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        eval.title,
                        style: const TextStyle(
                          fontSize: 8.5,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'المدينة: $cityName • ${formatFriendlyArabicDate(dateIso)}',
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border(
                  right: BorderSide(color: AppColors.primary, width: 3),
                ),
              ),
              child: Text(
                'توصية المداومة: ${eval.advice}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ReportStat('في وقتها', '${summary.onTimeOverallPercent.round()}%'),
                      _ReportStat('بيوت الجنة', '${summary.windowRawatibFullDaysCount}'),
                      _ReportStat('ركعات الرواتب', '${summary.windowRawatibRakaatTotal}'),
                      _ReportStat('أفضل سلسلة', '${summary.bestOnTimeStreak} ي'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ReportStat('الضحى', '${summary.windowDuhaDays}'),
                      _ReportStat('الوتر', '${summary.windowWitrDays}'),
                      _ReportStat('متأخرة', '${summary.totalLate}'),
                      _ReportStat('أيام تأخير', '${summary.daysWithLateOrMissed}'),
                    ],
                  ),
                ],
              ),
            ),
            if (summary.weeklyTrendBuckets.length > 1) ...[
              const SizedBox(height: 10),
              const Text(
                'مسار الأسابيع في الفترة',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              ...summary.weeklyTrendBuckets.take(6).map((b) {
                final pct = b.onTimePercent.round();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 78,
                        child: Text(
                          b.label,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (pct / 100.0).clamp(0.0, 1.0),
                            minHeight: 5,
                            color: pct >= 85
                                ? AppColors.success
                                : AppColors.accent,
                            backgroundColor: AppColors.surfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$pct%',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 10),
            const Text(
              'جدول الأسبوع (السبت ← الجمعة)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(width: 64),
                ...PrayerReportService.weekDayNamesSatToFri.map(
                  (d) => Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          d,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ...PrayerId.values.map((p) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        p.displayNameForDate(dateIso),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    ...summary.recentRecords.map((rec) {
                      final st = rec.statuses[p]!;
                      final sym = switch (st) {
                        PrayerStatus.onTime => '✓',
                        PrayerStatus.late => '⏱',
                        PrayerStatus.missed => '✕',
                        PrayerStatus.none => '—',
                      };
                      final clr = switch (st) {
                        PrayerStatus.onTime => AppColors.success,
                        PrayerStatus.late => AppColors.warning,
                        PrayerStatus.missed => Colors.redAccent,
                        PrayerStatus.none => Colors.grey,
                      };
                      return Expanded(
                        child: Center(
                          child: Text(
                            sym,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: clr,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            }),
            if (summary.lateDays.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'تفصيل أيام التأخير:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.warning,
                ),
              ),
              ...summary.lateDays.take(5).map((d) {
                final names = d.latePrayers
                    .map((p) => p.displayNameForDate(d.dateIso))
                    .join('، ');
                return Text(
                  '• ${formatFriendlyArabicDate(d.dateIso)}: $names',
                  style: const TextStyle(fontSize: 10.5),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReportStat extends StatelessWidget {
  final String label;
  final String value;

  const _ReportStat(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: AppColors.primary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _SunnahCounterMini extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SunnahCounterMini({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
