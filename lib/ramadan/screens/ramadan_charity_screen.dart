import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ios_components.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../services/ramadan_share_service.dart';

class RamadanCharityScreen extends StatefulWidget {
  const RamadanCharityScreen({super.key});

  @override
  State<RamadanCharityScreen> createState() => _RamadanCharityScreenState();
}

class _RamadanCharityScreenState extends State<RamadanCharityScreen> {
  List<CharityRecord> _records = [];
  double _monthlyGoal = 10000;
  bool _zakatFitrDone = false;
  RamadanContextInfo? _ctx;
  bool _loading = true;

  // Zakat al-Mal & Fitr calculators
  final _cashCtrl = TextEditingController();
  final _goldGramPriceCtrl = TextEditingController(text: '25000');
  final _fitrPerPersonCtrl = TextEditingController(text: '1500');
  final _familyCountCtrl = TextEditingController(text: '1');
  double? _zakatMalResult;
  double? _zakatFitrResult;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _goldGramPriceCtrl.dispose();
    _fitrPerPersonCtrl.dispose();
    _familyCountCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final ctx = PrayerCalculator.getRamadanContext(settings);
    final recs = await db.getCharityRecords(ctx.ramadanYear);
    final goalStr = await db.getSettingValue('charity_goal_${ctx.ramadanYear}');
    final fitrDone = await db.getSettingValue('zakat_fitr_done_${ctx.ramadanYear}') == '1';

    if (!mounted) return;
    setState(() {
      _ctx = ctx;
      _records = recs;
      _monthlyGoal = double.tryParse(goalStr ?? '') ?? 10000;
      _zakatFitrDone = fitrDone;
      _loading = false;
    });
  }

  Future<void> _addRecordDialog() async {
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    CharityCategory category = CharityCategory.sadaqah;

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
                      const Text('تسجيل صدقة أو زكاة',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      SanaaSegmentedControl<CharityCategory>(
                        groupValue: category,
                        onChanged: (c) => setModalState(() => category = c),
                        options: const [
                          SanaaSegmentOption(value: CharityCategory.sadaqah, label: 'صدقة'),
                          SanaaSegmentOption(value: CharityCategory.zakatFitr, label: 'زكاة الفطر'),
                          SanaaSegmentOption(value: CharityCategory.zakatMal, label: 'زكاة المال'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'المبلغ'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: descCtrl,
                        decoration: const InputDecoration(labelText: 'وصف اختياري (إفطار، كفالة، فقير...)'),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () async {
                          final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                          if (amt > 0 && _ctx != null) {
                            final db = await RamadanDatabase.getInstance();
                            await db.addCharityRecord(CharityRecord(
                              ramadanYear: _ctx!.ramadanYear,
                              dayNumber: _ctx!.ramadanDay,
                              amount: amt,
                              category: category,
                              description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                              createdAt: DateTime.now(),
                            ));
                            if (category == CharityCategory.zakatFitr) {
                              await db.setSettingValue('zakat_fitr_done_${_ctx!.ramadanYear}', '1');
                            }
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _load();
                        },
                        child: const Text('حفظ السجل'),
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
    amountCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _exportCharityReport() async {
    final total = _records.fold<double>(0, (sum, r) => sum + r.amount);
    final buf = StringBuffer()
      ..writeln('تقرير الصدقة والزكاة — رمضان ${_ctx?.ramadanYear ?? ""}')
      ..writeln('إجمالي المسجل: ${total.toStringAsFixed(2)}')
      ..writeln('الهدف الشهري: ${_monthlyGoal.toStringAsFixed(2)}')
      ..writeln('زكاة الفطر: ${_zakatFitrDone ? "مُخرجة" : "لم تُسجل بعد"}')
      ..writeln('--- التفاصيل ---');
    for (final r in _records) {
      buf.writeln('يوم ${r.dayNumber} | ${_catName(r.category)} | ${r.amount} | ${r.description ?? "-"}');
    }
    await RamadanShareService.exportAndShareFile(
      content: buf.toString(),
      fileName: 'ramadan_charity_report.txt',
      shareText: 'تقرير الصدقة والزكاة الشخصي',
      context: context,
    );
  }

  String _catName(CharityCategory c) {
    switch (c) {
      case CharityCategory.sadaqah:
        return 'صدقة';
      case CharityCategory.zakatFitr:
        return 'زكاة الفطر';
      case CharityCategory.zakatMal:
        return 'زكاة المال';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final totalCharity = _records.fold<double>(0, (s, r) => s + r.amount);
    final pct = _monthlyGoal > 0 ? (totalCharity / _monthlyGoal).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'الصدقة والزكاة',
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
              onPressed: _exportCharityReport,
              child: Icon(
                CupertinoIcons.share,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 20,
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
                      /// Summary & Goal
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('مجموع الصدقات المسجلة',
                                    style: TextStyle(fontWeight: FontWeight.bold)),
                                Text(
                                  totalCharity.toStringAsFixed(0),
                                  style: TextStyle(
                                    fontSize: 22,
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
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('الهدف الشهري: ${_monthlyGoal.toStringAsFixed(0)}'),
                                TextButton(
                                  onPressed: () async {
                                    final ctrl = TextEditingController(
                                        text: _monthlyGoal.toStringAsFixed(0));
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      useRootNavigator: true,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('تحديد هدف الصدقة الشهري'),
                                        content: TextField(
                                          controller: ctrl,
                                          keyboardType: TextInputType.number,
                                        ),
                                        actions: [
                                          TextButton(
                                              onPressed: () => Navigator.pop(ctx, false),
                                              child: const Text('إلغاء')),
                                          ElevatedButton(
                                              onPressed: () => Navigator.pop(ctx, true),
                                              child: const Text('حفظ')),
                                        ],
                                      ),
                                    );
                                    if (ok == true && _ctx != null) {
                                      final g = double.tryParse(ctrl.text.trim()) ?? _monthlyGoal;
                                      final db = await RamadanDatabase.getInstance();
                                      await db.setSettingValue(
                                          'charity_goal_${_ctx!.ramadanYear}', g.toString());
                                      await _load();
                                    }
                                    ctrl.dispose();
                                  },
                                  child: const Text('تعديل الهدف'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ElevatedButton.icon(
                              onPressed: _addRecordDialog,
                              icon: const Icon(CupertinoIcons.plus),
                              label: const Text('إضافة صدقة أو زكاة'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      /// Zakat al-Fitr Status & Calculator
                      Container(
                        padding: const EdgeInsets.all(16),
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
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('توثيق إخراج زكاة الفطر',
                                  style: TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: const Text('تُخرج قبل صلاة عيد الفطر'),
                              value: _zakatFitrDone,
                              activeTrackColor: AppColors.primary,
                              onChanged: (v) async {
                                if (_ctx == null) return;
                                final db = await RamadanDatabase.getInstance();
                                await db.setSettingValue(
                                    'zakat_fitr_done_${_ctx!.ramadanYear}', v ? '1' : '0');
                                await _load();
                              },
                            ),
                            const SizedBox(height: 8),
                            const Text('حاسبة زكاة الفطر (حسب القيمة التي تدخلها)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _fitrPerPersonCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'قيمة الفرد'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _familyCountCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'عدد الأفراد'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    final per = double.tryParse(_fitrPerPersonCtrl.text) ?? 0;
                                    final cnt = int.tryParse(_familyCountCtrl.text) ?? 1;
                                    setState(() => _zakatFitrResult = per * cnt);
                                  },
                                  child: const Text('احسب زكاة الفطر'),
                                ),
                                if (_zakatFitrResult != null)
                                  Text(
                                    'المستحق: ${_zakatFitrResult!.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: goldAccent,
                                      fontSize: 15,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      /// Zakat al-Mal Calculator
                      Container(
                        padding: const EdgeInsets.all(16),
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
                            const Text('حاسبة زكاة المال (2.5%)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _cashCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'إجمالي المال المدخر الذي حال عليه الحول',
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _goldGramPriceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'سعر جرام الذهب (عيار 21/24 لتقدير النصاب 85 جم)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    final cash = double.tryParse(_cashCtrl.text) ?? 0;
                                    final gram = double.tryParse(_goldGramPriceCtrl.text) ?? 0;
                                    final nisab = gram * 85;
                                    setState(() {
                                      _zakatMalResult = cash >= nisab && nisab > 0 ? cash * 0.025 : 0;
                                    });
                                  },
                                  child: const Text('احسب زكاة المال'),
                                ),
                                if (_zakatMalResult != null)
                                  Text(
                                    _zakatMalResult! > 0
                                        ? 'الزكاة: ${_zakatMalResult!.toStringAsFixed(2)}'
                                        : 'لم يبلغ النصاب',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: _zakatMalResult! > 0 ? AppColors.primary : Colors.grey,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'الافتراضات: احتساب نصاب الذهب (85 جراماً × السعر المدخل) بنسبة 2.5% عند تمام الحول. والفرق بينهما: زكاة الفطر تتعلق بالأبدان وتجب بنهاية رمضان، وزكاة المال تتعلق بالنصاب والحول. يُرجع لأهل العلم في المسائل التفصيلية والديون وعروض التجارة.',
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.5,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      const Text('سجل الصدقات',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (_records.isEmpty)
                        const Text('لا توجد صدقات مسجلة بعد.')
                      else
                        ..._records.map((r) => ListTile(
                              title: Text('${_catName(r.category)} — ${r.amount.toStringAsFixed(0)}'),
                              subtitle: Text('اليوم ${r.dayNumber} رمضان${r.description != null ? " • ${r.description}" : ""}'),
                              trailing: IconButton(
                                icon: const Icon(CupertinoIcons.trash, size: 18),
                                onPressed: () async {
                                  if (r.id != null) {
                                    final db = await RamadanDatabase.getInstance();
                                    await db.deleteCharityRecord(r.id!);
                                    await _load();
                                  }
                                },
                              ),
                            )),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
