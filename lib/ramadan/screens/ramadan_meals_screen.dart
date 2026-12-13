import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/ios_components.dart';
import '../data/ramadan_content_data.dart';
import '../models/ramadan_models.dart';
import '../services/prayer_calculator.dart';
import '../services/ramadan_database.dart';
import '../services/ramadan_notification_service.dart';

class RamadanMealsScreen extends StatefulWidget {
  const RamadanMealsScreen({super.key});

  @override
  State<RamadanMealsScreen> createState() => _RamadanMealsScreenState();
}

class _RamadanMealsScreenState extends State<RamadanMealsScreen> {
  String _selectedMealTime = 'iftar';
  String _selectedCategory = 'الكل';
  Set<String> _favoriteMealIds = {};
  MealDayLog _todayLog = MealDayLog(dateIso: _todayIso());
  PrayerTimesDay? _todayPrayers;
  bool _waterReminderEnabled = false;
  Timer? _timer;
  bool _loading = true;

  final _suhoorController = TextEditingController();
  final _iftarController = TextEditingController();
  final _notesController = TextEditingController();

  static String _todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _suhoorController.dispose();
    _iftarController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final settings = await db.getSettings();
    final prayers = PrayerCalculator.calculateForDate(DateTime.now(), settings);
    final log = await db.getMealLog(_todayIso());
    final favRaw = await db.getSettingValue('favorite_meal_ids');
    final waterRem = await db.getSettingValue('water_reminder_enabled');

    if (!mounted) return;
    setState(() {
      _todayPrayers = prayers;
      _todayLog = log;
      _suhoorController.text = log.suhoorMeal ?? '';
      _iftarController.text = log.iftarMeal ?? '';
      _notesController.text = log.notes ?? '';
      _favoriteMealIds =
          (favRaw == null || favRaw.isEmpty) ? {} : favRaw.split(',').toSet();
      _waterReminderEnabled = waterRem == '1';
      _loading = false;
    });
  }

  Future<void> _saveLog({int? waterCups, List<String>? prepChecked}) async {
    final updated = MealDayLog(
      dateIso: _todayLog.dateIso,
      suhoorMeal: _suhoorController.text.trim().isEmpty ? null : _suhoorController.text.trim(),
      iftarMeal: _iftarController.text.trim().isEmpty ? null : _iftarController.text.trim(),
      waterCups: waterCups ?? _todayLog.waterCups,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      prepChecked: prepChecked ?? _todayLog.prepChecked,
    );
    setState(() => _todayLog = updated);
    final db = await RamadanDatabase.getInstance();
    await db.saveMealLog(updated);
  }

  Future<void> _toggleFav(String id) async {
    setState(() {
      if (_favoriteMealIds.contains(id)) {
        _favoriteMealIds.remove(id);
      } else {
        _favoriteMealIds.add(id);
      }
    });
    final db = await RamadanDatabase.getInstance();
    await db.setSettingValue('favorite_meal_ids', _favoriteMealIds.join(','));
  }

  Future<void> _toggleWaterReminder(bool val) async {
    setState(() => _waterReminderEnabled = val);
    final db = await RamadanDatabase.getInstance();
    await db.setSettingValue('water_reminder_enabled', val ? '1' : '0');
    await RamadanNotificationService.scheduleWaterReminder(
      enabled: val,
      hour: 22,
      minute: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final prayers = _todayPrayers;

    String countdownLabel = 'المتبقي للإفطار';
    Duration countdown = Duration.zero;
    if (prayers != null) {
      final now = DateTime.now();
      if (now.isBefore(prayers.fajr)) {
        countdownLabel = 'المتبقي للفجر (نهاية السحور)';
        countdown = prayers.fajr.difference(now);
      } else if (now.isBefore(prayers.maghrib)) {
        countdownLabel = 'المتبقي للإفطار (المغرب)';
        countdown = prayers.maghrib.difference(now);
      } else {
        final nextFajr = prayers.fajr.add(const Duration(days: 1));
        countdownLabel = 'المتبقي للسحور والفجر القادم';
        countdown = nextFajr.difference(now);
      }
    }

    final ideas = RamadanContentData.mealIdeas.where((m) {
      if (m.mealTime != _selectedMealTime) return false;
      if (_selectedCategory == 'المفضلة') return _favoriteMealIds.contains(m.id);
      if (_selectedCategory != 'الكل') return m.category == _selectedCategory;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'السحور والإفطار',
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
                      /// Countdown Banner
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
                          border: Border.all(color: goldAccent.withValues(alpha: 0.45)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              countdownLabel,
                              style: const TextStyle(color: AppColors.goldLight, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              PrayerCalculator.formatCountdown(countdown),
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

                      /// Water Tracker between Iftar and Suhoor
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
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(CupertinoIcons.drop_fill, color: Color(0xFF286B8C)),
                                    const SizedBox(width: 8),
                                    Text(
                                      'شرب الماء (${_todayLog.waterCups} كوب)',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () => _saveLog(
                                          waterCups: (_todayLog.waterCups - 1).clamp(0, 20)),
                                      icon: const Icon(CupertinoIcons.minus_circle),
                                    ),
                                    IconButton(
                                      onPressed: () => _saveLog(
                                          waterCups: (_todayLog.waterCups + 1).clamp(0, 20)),
                                      icon: const Icon(CupertinoIcons.plus_circle_fill,
                                          color: AppColors.primary),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('تذكير بشرب الماء بين الإفطار والسحور',
                                  style: TextStyle(fontSize: 13)),
                              value: _waterReminderEnabled,
                              activeTrackColor: AppColors.primary,
                              onChanged: _toggleWaterReminder,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      /// Today's Meals Log & Notes
                      const Text('توثيق وجبتي اليوم والملاحظات',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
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
                          children: [
                            TextField(
                              controller: _suhoorController,
                              decoration: const InputDecoration(
                                labelText: 'وجبة السحور',
                                prefixIcon: Icon(CupertinoIcons.sunrise),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _iftarController,
                              decoration: const InputDecoration(
                                labelText: 'وجبة الإفطار',
                                prefixIcon: Icon(CupertinoIcons.sunset),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _notesController,
                              decoration: const InputDecoration(
                                labelText: 'ملاحظات شخصية حول الوجبات',
                                prefixIcon: Icon(CupertinoIcons.doc_text),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () async {
                                await _saveLog();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تم حفظ سجل الوجبات بنجاح'),
                                      backgroundColor: AppColors.primary,
                                    ),
                                  );
                                }
                              },
                              child: const Text('حفظ سجل اليوم'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      /// Iftar Prep Checklist
                      const Text('تجهيزات الإفطار',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      IosInsetGroup(
                        children: RamadanContentData.iftarPrepChecklist.map((item) {
                          final checked = _todayLog.prepChecked.contains(item);
                          return CheckboxListTile(
                            value: checked,
                            activeColor: AppColors.primary,
                            title: Text(item, style: const TextStyle(fontSize: 13.5)),
                            onChanged: (v) {
                              final next = List<String>.from(_todayLog.prepChecked);
                              if (v == true) {
                                if (!next.contains(item)) next.add(item);
                              } else {
                                next.remove(item);
                              }
                              _saveLog(prepChecked: next);
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      /// Meal Ideas (Light, Filling, Quick, Favorites)
                      const Text('أفكار وجبات مقترحة',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SanaaSegmentedControl<String>(
                        groupValue: _selectedMealTime,
                        onChanged: (v) => setState(() => _selectedMealTime = v),
                        options: const [
                          SanaaSegmentOption(value: 'iftar', label: 'الإفطار'),
                          SanaaSegmentOption(value: 'suhoor', label: 'السحور'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: ['الكل', 'خفيفة', 'مشبعة', 'سريعة', 'المفضلة'].map((cat) {
                            final sel = _selectedCategory == cat;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedCategory = cat),
                              child: Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: sel ? AppColors.primary : Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: sel
                                        ? goldAccent
                                        : (isDark ? AppColors.darkBorder : AppColors.border),
                                  ),
                                ),
                                child: Text(
                                  cat,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: sel ? FontWeight.bold : FontWeight.w500,
                                    color: sel
                                        ? Colors.white
                                        : (isDark
                                            ? AppColors.darkTextPrimary
                                            : AppColors.textPrimary),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...ideas.map((m) {
                        final isFav = _favoriteMealIds.contains(m.id);
                        return Container(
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
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: goldAccent.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            m.category,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: goldAccent,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            m.title,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold, fontSize: 13.5),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      m.ingredients,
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
                                onPressed: () => _toggleFav(m.id),
                                icon: Icon(
                                  isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                                  color: isFav ? AppColors.heritageBrown : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      const SizedBox(height: 10),
                      Text(
                        'ملاحظة: هذه الأفكار للاسترشاد الغذائي العام فقط وليست بديلاً عن استشارة مختص أو طبيب للحالات الصحية الخاصة.',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
