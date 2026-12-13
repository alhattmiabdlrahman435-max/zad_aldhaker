import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ios_components.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../services/ramadan_notification_service.dart';

class RamadanFastingScreen extends StatefulWidget {
  const RamadanFastingScreen({super.key});

  @override
  State<RamadanFastingScreen> createState() => _RamadanFastingScreenState();
}

class _RamadanFastingScreenState extends State<RamadanFastingScreen> {
  RamadanContextInfo? _ctx;
  Map<int, FastingRecord> _records = {};
  bool _fastingReminderEnabled = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final ctx = PrayerCalculator.getRamadanContext(settings);
    final recs = await db.getFastingRecordsForYear(ctx.ramadanYear);
    final reminders = await db.getReminders();
    final logRem = reminders.where((r) => r.key == 'fasting_log').firstOrNull;

    if (!mounted) return;
    setState(() {
      _ctx = ctx;
      _records = recs;
      _fastingReminderEnabled = logRem?.enabled ?? false;
      _loading = false;
    });
  }

  Future<void> _toggleReminder(bool val) async {
    setState(() => _fastingReminderEnabled = val);
    final db = await RamadanDatabase.getInstance();
    final reminders = await db.getReminders();
    final existing = reminders.firstWhere((r) => r.key == 'fasting_log');
    await db.saveReminder(RamadanReminderConfig(
      key: existing.key,
      title: existing.title,
      description: existing.description,
      enabled: val,
      offsetMinutes: existing.offsetMinutes,
      isRelativeToPrayer: existing.isRelativeToPrayer,
      soundName: existing.soundName,
    ));
    await RamadanNotificationService.rescheduleAll();
  }

  Future<void> _editDay(int dayNumber) async {
    final ctx = _ctx;
    if (ctx == null) return;
    final current = _records[dayNumber];
    FastingStatus selectedStatus = current?.status ?? FastingStatus.unselected;
    final noteController = TextEditingController(text: current?.excuseNote ?? '');

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final isDark = Theme.of(modalCtx).brightness == Brightness.dark;
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(modalCtx).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(modalCtx).cardColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تسجيل صيام اليوم $dayNumber من رمضان',
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _StatusChoiceChip(
                            label: 'صائم',
                            color: AppColors.success,
                            selected: selectedStatus == FastingStatus.fasting,
                            onTap: () => setModalState(() => selectedStatus = FastingStatus.fasting),
                          ),
                          _StatusChoiceChip(
                            label: 'غير صائم',
                            color: AppColors.heritageBrown,
                            selected: selectedStatus == FastingStatus.notFasting,
                            onTap: () => setModalState(() => selectedStatus = FastingStatus.notFasting),
                          ),
                          _StatusChoiceChip(
                            label: 'قضاء',
                            color: AppColors.accent,
                            selected: selectedStatus == FastingStatus.qada,
                            onTap: () => setModalState(() => selectedStatus = FastingStatus.qada),
                          ),
                          _StatusChoiceChip(
                            label: 'لم يُحدد',
                            color: Colors.grey,
                            selected: selectedStatus == FastingStatus.unselected,
                            onTap: () => setModalState(() => selectedStatus = FastingStatus.unselected),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: noteController,
                        decoration: InputDecoration(
                          labelText: 'ملاحظة أو عذر خاص (اختياري ومحفوظ محلياً فقط)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          fillColor: isDark ? AppColors.darkBackground : AppColors.background,
                          filled: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () async {
                          final db = await RamadanDatabase.getInstance();
                          await db.saveFastingRecord(FastingRecord(
                            ramadanYear: ctx.ramadanYear,
                            dayNumber: dayNumber,
                            status: selectedStatus,
                            excuseNote: noteController.text.trim().isEmpty
                                ? null
                                : noteController.text.trim(),
                            updatedAt: DateTime.now(),
                          ));
                          if (modalCtx.mounted) Navigator.pop(modalCtx);
                          await _load();
                        },
                        child: const Text('حفظ الحالة'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    noteController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;

    int fastedCount = 0;
    int notFastedCount = 0;
    int qadaCount = 0;
    for (final r in _records.values) {
      if (r.status == FastingStatus.fasting) fastedCount++;
      if (r.status == FastingStatus.notFasting) notFastedCount++;
      if (r.status == FastingStatus.qada) qadaCount++;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'متابعة الصيام',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 22,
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
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.paddingOf(context).bottom + 92,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                      /// Summary Stats
                      Row(
                        children: [
                          _FastingStatCard('أيام الصيام', '$fastedCount', AppColors.success),
                          const SizedBox(width: 8),
                          _FastingStatCard('المتبقي', '${ctx.daysRemainingInRamadan}', AppColors.primary),
                          const SizedBox(width: 8),
                          _FastingStatCard('أيام القضاء', '$qadaCount', goldAccent),
                          const SizedBox(width: 8),
                          _FastingStatCard('أعذار/أخرى', '$notFastedCount', AppColors.heritageBrown),
                        ],
                      ),

                      const SizedBox(height: 12),

                      /// Quick Action for Today (never assumed automatically)
                      Container(
                        padding: const EdgeInsets.all(14),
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
                            Text(
                              'حالة اليوم (${ctx.ramadanDay} رمضان)',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'يُترك اليوم دون تحديد افتراضياً حتى تختار حالتك بنفسك.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => _editDay(ctx.ramadanDay),
                                icon: const Icon(CupertinoIcons.pencil, size: 17),
                                label: Text(
                                  _records[ctx.ramadanDay] == null ||
                                          _records[ctx.ramadanDay]!.status ==
                                              FastingStatus.unselected
                                      ? 'تسجيل حالة صيام اليوم'
                                      : 'تعديل حالة اليوم (${_statusLabel(_records[ctx.ramadanDay]!.status)})',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      /// Optional Reminder Toggle
                      IosInsetGroup(
                        children: [
                          SwitchListTile.adaptive(
                            title: const Text('تذكير يومي بتسجيل حالة الصيام'),
                            subtitle: const Text('تذكير اختياري في المساء'),
                            value: _fastingReminderEnabled,
                            activeTrackColor: AppColors.primary,
                            onChanged: _toggleReminder,
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),
                      Text(
                        'السجل الشهري للصيام (${ctx.ramadanLength} يوماً)',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),

                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.9,
                        ),
                        itemCount: ctx.ramadanLength,
                        itemBuilder: (_, index) {
                          final day = index + 1;
                          final rec = _records[day];
                          final status = rec?.status ?? FastingStatus.unselected;
                          final color = _statusColor(status, isDark);
                          final isToday = ctx.isRamadanByDate && day == ctx.ramadanDay;

                          return GestureDetector(
                            onTap: () => _editDay(day),
                            child: Container(
                              decoration: BoxDecoration(
                                color: status == FastingStatus.unselected
                                    ? Theme.of(context).cardColor
                                    : color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isToday
                                      ? goldAccent
                                      : (status == FastingStatus.unselected
                                          ? (isDark ? AppColors.darkBorder : AppColors.border)
                                          : color),
                                  width: isToday ? 1.5 : 0.8,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$day',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _statusShortLabel(status),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: color,
                                    ),
                                  ),
                                  if (rec?.excuseNote != null)
                                    Icon(CupertinoIcons.lock_fill, size: 9, color: goldAccent),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  String _statusLabel(FastingStatus s) {
    switch (s) {
      case FastingStatus.fasting:
        return 'صائم';
      case FastingStatus.notFasting:
        return 'غير صائم';
      case FastingStatus.qada:
        return 'قضاء';
      case FastingStatus.unselected:
        return 'لم يُحدد';
    }
  }

  String _statusShortLabel(FastingStatus s) {
    switch (s) {
      case FastingStatus.fasting:
        return 'صائم';
      case FastingStatus.notFasting:
        return 'مفطر';
      case FastingStatus.qada:
        return 'قضاء';
      case FastingStatus.unselected:
        return '—';
    }
  }

  Color _statusColor(FastingStatus s, bool isDark) {
    switch (s) {
      case FastingStatus.fasting:
        return AppColors.success;
      case FastingStatus.notFasting:
        return AppColors.heritageBrown;
      case FastingStatus.qada:
        return isDark ? AppColors.darkGold : AppColors.accent;
      case FastingStatus.unselected:
        return isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    }
  }
}

class _FastingStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _FastingStatCard(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 0.7,
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChoiceChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _StatusChoiceChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : color,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
