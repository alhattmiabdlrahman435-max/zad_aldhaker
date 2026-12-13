import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../quran/screens/mushaf_reader_screen.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ios_components.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../widgets/ramadan_share_cards.dart';

class RamadanKhatmaScreen extends StatefulWidget {
  const RamadanKhatmaScreen({super.key});

  @override
  State<RamadanKhatmaScreen> createState() => _RamadanKhatmaScreenState();
}

class _RamadanKhatmaScreenState extends State<RamadanKhatmaScreen> {
  List<KhatmaPlan> _plans = [];
  RamadanContextInfo? _ctx;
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
    final plans = await db.getKhatmaPlans();
    if (!mounted) return;
    setState(() {
      _ctx = ctx;
      _plans = plans;
      _loading = false;
    });
  }

  Future<void> _createPlanDialog() async {
    final titleCtrl = TextEditingController(text: 'ختمة رمضان المبارك');
    int selectedDays = 30;
    final customDaysCtrl = TextEditingController(text: '20');
    bool isCustom = false;

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).cardColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('إنشاء خطة ختمة جديدة',
                          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(labelText: 'اسم الختمة'),
                      ),
                      const SizedBox(height: 12),
                      const Text('اختر المدة:', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final d in [30, 15, 10])
                            ChoiceChip(
                              label: Text('$d يوماً (${(604 / d).ceil()} صفحة/يوم)'),
                              selected: !isCustom && selectedDays == d,
                              onSelected: (_) => setModalState(() {
                                isCustom = false;
                                selectedDays = d;
                              }),
                            ),
                          ChoiceChip(
                            label: const Text('خطة مخصصة'),
                            selected: isCustom,
                            onSelected: (_) => setModalState(() => isCustom = true),
                          ),
                        ],
                      ),
                      if (isCustom) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: customDaysCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'عدد الأيام المخصص'),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () async {
                          final days = isCustom
                              ? (int.tryParse(customDaysCtrl.text) ?? 30).clamp(1, 365)
                              : selectedDays;
                          final db = await RamadanDatabase.getInstance();
                          await db.createKhatmaPlan(KhatmaPlan(
                            title: titleCtrl.text.trim().isEmpty
                                ? 'ختمة القرآن'
                                : titleCtrl.text.trim(),
                            totalPages: 604,
                            totalDays: days,
                            createdAt: DateTime.now(),
                          ));
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load();
                        },
                        child: const Text('بدء الختمة'),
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
    titleCtrl.dispose();
    customDaysCtrl.dispose();
  }

  Future<void> _logProgressDialog(KhatmaPlan plan) async {
    final pagesCtrl = TextEditingController(
      text: '${plan.dailyTargetPages(_ctx?.ramadanDay ?? 1)}',
    );
    final surahCtrl = TextEditingController(text: plan.lastSurah);
    int juz = plan.currentJuz;

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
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
                      Text('تسجيل قراءة: ${plan.title}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: pagesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'عدد الصفحات المقروءة الآن'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: surahCtrl,
                        decoration: const InputDecoration(labelText: 'آخر سورة / موضع توقفت عنده'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('الجزء الحالي:'),
                          DropdownButton<int>(
                            value: juz,
                            items: List.generate(
                              30,
                              (i) => DropdownMenuItem(value: i + 1, child: Text('الجزء ${i + 1}')),
                            ),
                            onChanged: (v) {
                              if (v != null) setModalState(() => juz = v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () async {
                          final read = int.tryParse(pagesCtrl.text.trim()) ?? 0;
                          if (read > 0 && plan.id != null) {
                            final now = DateTime.now();
                            final dateIso =
                                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                            final db = await RamadanDatabase.getInstance();
                            await db.logKhatmaReading(
                              planId: plan.id!,
                              dateIso: dateIso,
                              pagesRead: read,
                              newTotalPages: plan.completedPages + read,
                              currentJuz: juz,
                              lastSurah: surahCtrl.text.trim().isEmpty
                                  ? plan.lastSurah
                                  : surahCtrl.text.trim(),
                            );
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load();
                        },
                        child: const Text('حفظ القراءة'),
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
    pagesCtrl.dispose();
    surahCtrl.dispose();
  }

  Future<void> _togglePause(KhatmaPlan plan) async {
    final db = await RamadanDatabase.getInstance();
    final nextStatus = plan.status == KhatmaStatus.paused
        ? KhatmaStatus.active
        : KhatmaStatus.paused;
    await db.updateKhatmaPlan(KhatmaPlan(
      id: plan.id,
      title: plan.title,
      totalPages: plan.totalPages,
      totalDays: plan.totalDays,
      completedPages: plan.completedPages,
      currentJuz: plan.currentJuz,
      lastSurah: plan.lastSurah,
      status: nextStatus,
      reminderTime: plan.reminderTime,
      createdAt: plan.createdAt,
    ));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ramadanDay = _ctx?.ramadanDay ?? 1;
    final activePlans = _plans.where((p) => p.status != KhatmaStatus.completed).toList();
    final completedPlans = _plans.where((p) => p.status == KhatmaStatus.completed).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'ختمة القرآن الكريم',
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
              onPressed: _createPlanDialog,
              child: Icon(
                CupertinoIcons.plus_circle_fill,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 24,
              ),
            ),
          ),
          if (_loading)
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
                      if (activePlans.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.border,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(CupertinoIcons.book_fill, size: 42, color: goldAccent),
                              const SizedBox(height: 10),
                              const Text(
                                'لم تنشئ خطة ختمة بعد',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'أنشئ خطة 30 أو 15 أو 10 أيام أو خطة مخصصة، وسيتولى التطبيق توزيع الورد اليومي وتعديله تلقائياً.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12.5),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                onPressed: _createPlanDialog,
                                icon: const Icon(CupertinoIcons.plus),
                                label: const Text('إنشاء ختمة جديدة'),
                              ),
                            ],
                          ),
                        ),
                      ...activePlans.map((plan) {
                        final dailyReq = plan.dailyTargetPages(ramadanDay);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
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
                                      plan.title,
                                      style: const TextStyle(
                                          fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(CupertinoIcons.share, size: 19),
                                    onPressed: () {
                                      showShareCardPreviewSheet(
                                        context: context,
                                        title: 'مشاركة تقدم الختمة',
                                        fileName: 'khatma_progress_${plan.id}',
                                        shareMessage:
                                            'تقدمي في ${plan.title}: ${(plan.completionPercent * 100).round()}%',
                                        cardContent: SanaaShareCardFrame(
                                          badge: 'ختمة القرآن في رمضان',
                                          headline: plan.title,
                                          body:
                                              'أنجزت ${plan.completedPages} من ${plan.totalPages} صفحة (${(plan.completionPercent * 100).round()}%)\nالجزء ${plan.currentJuz} • ${plan.lastSurah}',
                                          footer: 'زاد الذاكر — أذكار المسلم',
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      plan.status == KhatmaStatus.paused
                                          ? CupertinoIcons.play_circle
                                          : CupertinoIcons.pause_circle,
                                      size: 20,
                                    ),
                                    onPressed: () => _togglePause(plan),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: plan.completionPercent,
                                  minHeight: 7,
                                  color: AppColors.primary,
                                  backgroundColor:
                                      isDark ? AppColors.darkBorder : AppColors.surfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'المقروء: ${plan.completedPages} / ${plan.totalPages} صفحة (${(plan.completionPercent * 100).round()}%)',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                              Text(
                                'آخر موضع: الجزء ${plan.currentJuz} — ${plan.lastSurah}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: goldAccent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'الورد المطلوب اليوم (مع إعادة التوزيع): $dailyReq صفحة',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? AppColors.darkGold : AppColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () => _logProgressDialog(plan),
                                child: const Text('تسجيل قراءة اليوم'),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final startPage =
                                      (plan.completedPages + 1).clamp(1, 604);
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => MushafReaderScreen(
                                        initialPage: startPage,
                                      ),
                                    ),
                                  );
                                  _load();
                                },
                                icon: const Icon(
                                  CupertinoIcons.book_fill,
                                  size: 18,
                                ),
                                label: Text(
                                  'افتح المصحف لقراءة الورد (ص ${(plan.completedPages + 1).clamp(1, 604)})',
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      if (completedPlans.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const Text('سجل الختمات المكتملة',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ...completedPlans.map((p) => ListTile(
                              leading: const Icon(CupertinoIcons.checkmark_seal_fill,
                                  color: AppColors.success),
                              title: Text(p.title),
                              subtitle: Text('${p.totalPages} صفحة في خطة ${p.totalDays} يوماً'),
                            )),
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
