import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../utils/hijri_utils.dart';
import '../../widgets/ios_components.dart';
import '../data/ramadan_content_data.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../widgets/ramadan_share_cards.dart';

class RamadanCalendarEidScreen extends StatefulWidget {
  final int initialTab;
  const RamadanCalendarEidScreen({super.key, this.initialTab = 0});

  @override
  State<RamadanCalendarEidScreen> createState() => _RamadanCalendarEidScreenState();
}

class _RamadanCalendarEidScreenState extends State<RamadanCalendarEidScreen> {
  int _tab = 0;
  RamadanSettings _settings = const RamadanSettings();
  RamadanContextInfo? _ctx;
  List<RamadanNoteOrEvent> _items = [];
  List<String> _eidChecklist = [];
  bool _eidPrayerLogged = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _load();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final ctx = PrayerCalculator.getRamadanContext(settings);
    final items = await db.getNotesAndEvents(ctx.ramadanYear);
    final rawChecklist = await db.getSettingValue('eid_checklist_${ctx.ramadanYear}');
    final eidLogged = await db.getSettingValue('eid_prayer_${ctx.ramadanYear}') == '1';

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _ctx = ctx;
      _items = items;
      _eidChecklist = (rawChecklist == null || rawChecklist.isEmpty)
          ? []
          : rawChecklist.split('||');
      _eidPrayerLogged = eidLogged;
      _loading = false;
    });
  }

  Future<void> _addNoteOrEvent(int dayNumber) async {
    final titleCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    bool isEvent = false;

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
                  Text('إضافة ليوم $dayNumber رمضان',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    title: const Text('تسجيل كحدث/مناسبة'),
                    value: isEvent,
                    activeTrackColor: AppColors.primary,
                    onChanged: (v) => setModalState(() => isEvent = v),
                  ),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'العنوان'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: detailsCtrl,
                    decoration: const InputDecoration(labelText: 'التفاصيل (اختياري)'),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () async {
                      if (titleCtrl.text.trim().isNotEmpty && _ctx != null) {
                        final db = await RamadanDatabase.getInstance();
                        await db.addNoteOrEvent(RamadanNoteOrEvent(
                          ramadanYear: _ctx!.ramadanYear,
                          dayNumber: dayNumber,
                          title: titleCtrl.text.trim(),
                          details: detailsCtrl.text.trim().isEmpty
                              ? null
                              : detailsCtrl.text.trim(),
                          isEvent: isEvent,
                        ));
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _load();
                    },
                    child: const Text('حفظ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    detailsCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final ctx = _ctx;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'التقويم الرمضاني وعيد الفطر',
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: SanaaSegmentedControl<int>(
                groupValue: _tab,
                onChanged: (v) => setState(() => _tab = v),
                options: const [
                  SanaaSegmentOption(value: 0, label: 'تقويم رمضان'),
                  SanaaSegmentOption(value: 1, label: 'الاستعداد للعيد'),
                ],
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
          else if (_tab == 0)
            _buildCalendarTab(isDark, goldAccent, ctx)
          else
            _buildEidTab(isDark, goldAccent, ctx),
        ],
      ),
    );
  }

  Widget _buildCalendarTab(bool isDark, Color goldAccent, RamadanContextInfo ctx) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.paddingOf(context).bottom + 92),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
        /// Hijri manual adjustment & expected Eid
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('المتبقي من رمضان: ${ctx.daysRemainingInRamadan} يوماً',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    'فرق الرؤية: ${_settings.hijriOffsetDays > 0 ? "+${_settings.hijriOffsetDays}" : _settings.hijriOffsetDays}',
                    style: TextStyle(color: goldAccent, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'العيد المتوقع فلكياً: ${HijriDate.formatGregorian(ctx.expectedEidDate)} (يعتمد الإعلان الشرعي على ثبوت رؤية الهلال).',
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.85,
          ),
          itemCount: ctx.ramadanLength,
          itemBuilder: (_, idx) {
            final day = idx + 1;
            final g = HijriDate(year: ctx.ramadanYear, month: 9, day: day)
                .toGregorian()
                .subtract(Duration(days: _settings.hijriOffsetDays));
            final isFriday = g.weekday == DateTime.friday;
            final isOddLastTen = day >= 21 && day.isOdd;
            final isToday = ctx.isRamadanByDate && ctx.ramadanDay == day;
            final hasItem = _items.any((e) => e.dayNumber == day);

            return GestureDetector(
              onTap: () => _addNoteOrEvent(day),
              child: Container(
                decoration: BoxDecoration(
                  color: isToday
                      ? AppColors.primary
                      : (isOddLastTen
                          ? goldAccent.withValues(alpha: 0.14)
                          : Theme.of(context).cardColor),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isToday
                        ? goldAccent
                        : (isFriday
                            ? AppColors.secondary
                            : (isDark ? AppColors.darkBorder : AppColors.border)),
                    width: isToday || isFriday ? 1.3 : 0.7,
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
                        color: isToday
                            ? Colors.white
                            : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                      ),
                    ),
                    if (isFriday)
                      Text(
                        'جمعة',
                        style: TextStyle(
                          fontSize: 9,
                          color: isToday ? AppColors.goldLight : AppColors.secondary,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    else if (isOddLastTen)
                      Text(
                        'وتر',
                        style: TextStyle(
                          fontSize: 9,
                          color: isToday ? AppColors.goldLight : goldAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (hasItem)
                      Icon(CupertinoIcons.bookmark_fill,
                          size: 10, color: isToday ? Colors.white : goldAccent),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('الملاحظات والأحداث الشخصية',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            TextButton.icon(
              onPressed: () => _addNoteOrEvent(ctx.ramadanDay),
              icon: const Icon(CupertinoIcons.plus, size: 16),
              label: const Text('إضافة'),
            ),
          ],
        ),
        if (_items.isEmpty)
          const Text('انقر على أي يوم في التقويم لإضافة ملاحظة أو مناسبة.')
        else
          ..._items.map((item) => ListTile(
                leading: Icon(
                  item.isEvent ? CupertinoIcons.calendar_badge_plus : CupertinoIcons.doc_text,
                  color: goldAccent,
                ),
                title: Text('${item.dayNumber} رمضان — ${item.title}'),
                subtitle: item.details != null ? Text(item.details!) : null,
                trailing: IconButton(
                  icon: const Icon(CupertinoIcons.trash, size: 17),
                  onPressed: () async {
                    if (item.id != null) {
                      final db = await RamadanDatabase.getInstance();
                      await db.deleteNoteOrEvent(item.id!, isEvent: item.isEvent);
                      await _load();
                    }
                  },
                ),
              )),
        ],
      ),
      ),
    );
  }

  Widget _buildEidTab(bool isDark, Color goldAccent, RamadanContextInfo ctx) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.paddingOf(context).bottom + 92),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [const Color(0xFF133329), const Color(0xFF0D201A)]
                  : [AppColors.primary, AppColors.secondary],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: goldAccent.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ctx.isEidWindow
                    ? 'تقبل الله منا ومنكم — عيد فطر مبارك!'
                    : 'العد التنازلي لعيد الفطر: ${ctx.daysRemainingInRamadan} يوماً',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'الموعد الفلكي المتوقع: ${HijriDate.formatGregorian(ctx.expectedEidDate)} (رهن ثبوت رؤية الهلال).',
                style: TextStyle(color: AppColors.goldLight.withValues(alpha: 0.9), fontSize: 12),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
                      onPressed: () {
                        showShareCardPreviewSheet(
                          context: context,
                          title: 'بطاقة تهنئة عيد الفطر',
                          fileName: 'eid_greeting',
                          shareMessage: 'تقبل الله منا ومنكم صالح الأعمال، عيد فطر مبارك!',
                          cardContent: const SanaaShareCardFrame(
                            badge: 'عيد فطر مبارك',
                            headline: 'تقبّل الله طاعتكم',
                            body: 'تقبل الله منا ومنكم الصيام والقيام وصالح الأعمال، وأعاده الله عليكم باليُمن والبركات.',
                            footer: 'زاد الذاكر — هوية صنعانية أصيلة',
                          ),
                        );
                      },
                      icon: const Icon(CupertinoIcons.share, size: 17),
                      label: const Text('بطاقة تهنئة العيد'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        /// Eid Takbeerat
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: goldAccent.withValues(alpha: 0.45),
              width: 0.7,
            ),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('تكبيرات عيد الفطر',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text(
                RamadanContentData.eidTakbeeratText,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.8),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        /// Eid Prayer & Prep Checklist
        IosInsetGroup(
          children: [
            SwitchListTile.adaptive(
              title: const Text('تسجيل صلاة العيد'),
              value: _eidPrayerLogged,
              activeTrackColor: AppColors.primary,
              onChanged: (v) async {
                final db = await RamadanDatabase.getInstance();
                await db.setSettingValue('eid_prayer_${ctx.ramadanYear}', v ? '1' : '0');
                await _load();
              },
            ),
            ...RamadanContentData.eidPrepChecklist.map((task) {
              final done = _eidChecklist.contains(task);
              return CheckboxListTile(
                value: done,
                activeColor: AppColors.primary,
                title: Text(task, style: const TextStyle(fontSize: 13.5)),
                onChanged: (v) async {
                  final next = List<String>.from(_eidChecklist);
                  if (v == true) {
                    if (!next.contains(task)) next.add(task);
                  } else {
                    next.remove(task);
                  }
                  final db = await RamadanDatabase.getInstance();
                  await db.setSettingValue('eid_checklist_${ctx.ramadanYear}', next.join('||'));
                  await _load();
                },
              );
            }),
          ],
        ),
        const SizedBox(height: 14),

        const Text('أحكام وآداب عيد الفطر',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...RamadanContentData.eidEtiquette.map((e) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  width: 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e['title']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    e['detail']!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )),
        ],
      ),
      ),
    );
  }
}
