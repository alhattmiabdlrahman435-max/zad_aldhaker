import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../ramadan/data/ramadan_content_data.dart';
import '../ramadan/models/ramadan_models.dart';
import '../ramadan/services/prayer_calculator.dart';
import '../ramadan/services/ramadan_database.dart';
import '../ramadan/services/ramadan_notification_service.dart';
import '../ramadan/services/ramadan_share_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/arabic_utils.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/yemeni_ornaments.dart';
import 'favorites_screen.dart';
import 'islamic_calendar_screen.dart';
import 'onboarding_screen.dart';
import 'privacy_policy_screen.dart';
import 'reminders_screen.dart';

class SettingsScreen extends StatefulWidget {
  final VoidCallback? onBrowseHome;
  final bool isPushed;

  const SettingsScreen({
    super.key,
    this.onBrowseHome,
    this.isPushed = false,
  });

  /// Reusable searchable city picker modal (Yemen governorates first, then regional cities).
  static Future<CityPreset?> showSearchableCityPicker(
    BuildContext context, {
    required String currentCityId,
  }) {
    return showModalBottomSheet<CityPreset>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
            final normQ = normalizeArabic(query.trim());
            final filtered = RamadanContentData.cities.where((c) {
              if (normQ.isEmpty) return true;
              return normalizeArabic(c.nameAr).contains(normQ) ||
                  normalizeArabic(c.countryAr).contains(normQ);
            }).toList();

            final yemeniCities =
                filtered.where((c) => c.countryAr == 'اليمن').toList();
            final otherCities =
                filtered.where((c) => c.countryAr != 'اليمن').toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
              ),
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
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'اختر المدينة (اليمن والعالم)',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        onChanged: (v) => setModalState(() => query = v),
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم المحافظة أو المدينة (صنعاء، عدن، تعز...)',
                          hintStyle: const TextStyle(fontSize: 12.5),
                          prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                          filled: true,
                          fillColor: isDark
                              ? AppColors.darkBackground
                              : AppColors.background,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: goldAccent.withValues(alpha: 0.35),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 16),
                        children: [
                          if (yemeniCities.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                              child: Text(
                                'المحافظات والمدن اليمنية (${yemeniCities.length})',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: goldAccent,
                                ),
                              ),
                            ),
                            ...yemeniCities.map((city) {
                              final isCurrent = city.id == currentCityId;
                              return ListTile(
                                leading: Icon(
                                  CupertinoIcons.location_solid,
                                  color: isCurrent
                                      ? AppColors.primary
                                      : goldAccent,
                                  size: 19,
                                ),
                                title: Text(
                                  city.nameAr,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text(
                                  '${city.countryAr} • UTC+${city.timezoneOffset.toStringAsFixed(0)}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                trailing: isCurrent
                                    ? const Icon(CupertinoIcons.checkmark_alt,
                                        color: AppColors.primary)
                                    : null,
                                onTap: () => Navigator.pop(ctx, city),
                              );
                            }),
                          ],
                          if (otherCities.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Text(
                                'مدن عربية وإسلامية',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                            ...otherCities.map((city) {
                              final isCurrent = city.id == currentCityId;
                              return ListTile(
                                leading: Icon(
                                  CupertinoIcons.compass,
                                  color: isCurrent
                                      ? AppColors.primary
                                      : AppColors.secondary,
                                  size: 19,
                                ),
                                title: Text('${city.nameAr} — ${city.countryAr}'),
                                subtitle: Text(
                                  'UTC+${city.timezoneOffset.toStringAsFixed(0)}',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                trailing: isCurrent
                                    ? const Icon(CupertinoIcons.checkmark_alt,
                                        color: AppColors.primary)
                                    : null,
                                onTap: () => Navigator.pop(ctx, city),
                              );
                            }),
                          ],
                          if (filtered.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(
                                child: Text('لم يتم العثور على مدينة مطابقة'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  StorageService? _storageService;
  bool _isLoading = true;

  bool _isDark = false;
  double _fontScale = 1.0;
  bool _hapticsEnabled = true;
  RamadanSettings _seasonSettings = const RamadanSettings();

  @override
  void initState() {
    super.initState();
    appFontSizeScaleNotifier.addListener(_syncFontScale);
    ramadanDataChangedNotifier.addListener(_reloadSeasonalOnly);
    _loadSettings();
  }

  @override
  void dispose() {
    appFontSizeScaleNotifier.removeListener(_syncFontScale);
    ramadanDataChangedNotifier.removeListener(_reloadSeasonalOnly);
    super.dispose();
  }

  void _syncFontScale() {
    if (mounted && _fontScale != appFontSizeScaleNotifier.value) {
      setState(() {
        _fontScale = appFontSizeScaleNotifier.value;
      });
    }
  }

  Future<void> _reloadSeasonalOnly() async {
    try {
      final db = await RamadanDatabase.getInstance();
      final s = await db.getSettings();
      if (!mounted) return;
      setState(() => _seasonSettings = s);
    } catch (_) {}
  }

  Future<void> _loadSettings() async {
    _storageService = await StorageService.getInstance();
    RamadanSettings season = const RamadanSettings();
    try {
      final db = await RamadanDatabase.getInstance();
      season = await db.getSettings();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isDark = _storageService!.isDarkMode();
      _fontScale = _storageService!.getFontSizeScale();
      _hapticsEnabled = _storageService!.isHapticsEnabled();
      _seasonSettings = season;
      _isLoading = false;
    });
  }

  Future<void> _updateSeasonal(RamadanSettings next) async {
    setState(() => _seasonSettings = next);
    final ctx = PrayerCalculator.getRamadanContext(next);
    appActiveSeasonNotifier.value = ctx.activeSeason;
    try {
      final db = await RamadanDatabase.getInstance();
      await db.saveSettings(next);
      await RamadanNotificationService.rescheduleAll(
        requestPermissionIfNeeded: false,
      );
    } catch (_) {}
  }

  Future<void> _toggleDarkMode(bool value) async {
    if (_storageService == null) return;
    setState(() => _isDark = value);
    await _storageService!.setDarkMode(value);
    appThemeNotifier.value = value ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> _changeFontScale(double scale) async {
    if (_storageService == null) return;
    setState(() => _fontScale = scale);
    await _storageService!.setFontSizeScale(scale);
    appFontSizeScaleNotifier.value = scale;
  }

  Future<void> _toggleHaptics(bool value) async {
    if (_storageService == null) return;
    setState(() => _hapticsEnabled = value);
    await _storageService!.setHapticsEnabled(value);
    appHapticsNotifier.value = value;
  }

  Future<void> _pickCity() async {
    final selected = await SettingsScreen.showSearchableCityPicker(
      context,
      currentCityId: _seasonSettings.cityId,
    );
    if (selected != null) {
      await _updateSeasonal(_seasonSettings.copyWith(
        cityId: selected.id,
        cityName: selected.nameAr,
        latitude: selected.latitude,
        longitude: selected.longitude,
        timezoneOffset: selected.timezoneOffset,
        calculationMethod: selected.defaultMethod,
      ));
    }
  }

  Future<void> _pickCalculationMethod() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'طريقة حساب مواقيت الصلاة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...RamadanContentData.calculationMethodNames.entries.map(
                (e) => ListTile(
                  title: Text(e.value),
                  trailing: _seasonSettings.calculationMethod == e.key
                      ? const Icon(CupertinoIcons.checkmark_alt,
                          color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      await _updateSeasonal(_seasonSettings.copyWith(calculationMethod: chosen));
    }
  }

  Future<void> _editManualAdjustments() async {
    final current = Map<String, int>.from(_seasonSettings.prayerAdjustments);
    const labels = {
      'fajr': 'الفجر',
      'sunrise': 'الشروق',
      'dhuhr': 'الظهر',
      'asr': 'العصر',
      'maghrib': 'المغرب',
      'isha': 'العشاء',
    };

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(ctx).cardColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'الفروقات اليدوية للمواقيت (بالدقائق)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    ...labels.entries.map((entry) {
                      final val = current[entry.key] ?? 0;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(entry.value,
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => setModalState(() {
                                  current[entry.key] = (val - 1).clamp(-30, 30);
                                }),
                                icon: const Icon(CupertinoIcons.minus_circle),
                              ),
                              SizedBox(
                                width: 42,
                                child: Text(
                                  val > 0 ? '+$val' : '$val',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              IconButton(
                                onPressed: () => setModalState(() {
                                  current[entry.key] = (val + 1).clamp(-30, 30);
                                }),
                                icon: const Icon(CupertinoIcons.plus_circle),
                              ),
                            ],
                          ),
                        ],
                      );
                    }),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _updateSeasonal(
                            _seasonSettings.copyWith(prayerAdjustments: current));
                      },
                      child: const Text('حفظ التعديلات'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _exportBackup() async {
    final shareOrigin = RamadanShareService.resolveShareOrigin(context);
    final db = await RamadanDatabase.getInstance();
    final json = await db.exportBackupJson();
    await RamadanShareService.exportAndShareFile(
      content: json,
      fileName: 'zad_aldhaker_backup.json',
      shareText: 'نسخة احتياطية لبيانات زاد الذاكر (محلية)',
      sharePositionOrigin: shareOrigin,
    );
  }

  Future<void> _importBackup() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text('استيراد نسخة احتياطية (JSON)'),
        content: TextField(
          controller: controller,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: 'الصق محتوى ملف النسخة الاحتياطية JSON هنا...',
            suffixIcon: IconButton(
              icon: const Icon(CupertinoIcons.doc_on_clipboard),
              onPressed: () async {
                final data = await Clipboard.getData('text/plain');
                if (data?.text != null) {
                  controller.text = data!.text!;
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('استعادة')),
        ],
      ),
    );
    if (confirmed == true && controller.text.trim().isNotEmpty) {
      try {
        final db = await RamadanDatabase.getInstance();
        final count = await db.importBackupJson(controller.text.trim());
        await _loadSettings();
        final ctx = PrayerCalculator.getRamadanContext(_seasonSettings);
        appActiveSeasonNotifier.value = ctx.activeSeason;
        await RamadanNotificationService.rescheduleAll(
          requestPermissionIfNeeded: false,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم استيراد $count سجل بنجاح'),
              backgroundColor: AppColors.primary,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تعذر الاستيراد: $e'),
              backgroundColor: AppColors.destructive,
            ),
          );
        }
      }
    }
    controller.dispose();
  }

  Future<void> _resetToDefaults() async {
    final ok = await showPlatformConfirmDialog(
      context: context,
      title: 'العودة للإعدادات الافتراضية',
      message:
          'سيتم استرجاع إعدادات المدينة وطريقة الحساب والوضع التلقائي مع الاحتفاظ بسجلاتك.',
      confirmLabel: 'استعادة',
    );
    if (ok) {
      await _updateSeasonal(const RamadanSettings());
    }
  }

  Future<void> _deleteAllLocalData() async {
    final ok = await showPlatformConfirmDialog(
      context: context,
      title: 'حذف جميع بيانات المواسم المحلية',
      message:
          'سيتم حذف سجل الصيام والختمات والصدقات والعبادات والملاحظات نهائياً من هذا الجهاز.',
      confirmLabel: 'حذف الكل',
      isDestructive: true,
    );
    if (ok) {
      final db = await RamadanDatabase.getInstance();
      await db.deleteAllRamadanData();
      await RamadanNotificationService.cancelAllRamadanNotifications();
      await _loadSettings();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف جميع بيانات المواسم المحلية')),
        );
      }
    }
  }

  Future<void> _confirmResetStats() async {
    final confirmed = await showPlatformConfirmDialog(
      context: context,
      title: 'إعادة تعيين الإحصائيات',
      message:
          'هل تريد تصفير سجل الالتزام وعدد الأوراد والتسبيحات الإجمالي؟ لن تتأثر المفضلة أو التنبيهات.',
      confirmLabel: 'تصفير',
      isDestructive: true,
    );

    if (confirmed && _storageService != null) {
      await _storageService!.resetProgressStats();
      appDataRefreshNotifier.value++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('تم تصفير سجل الإحصائيات'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  void _showAboutDialog() {
    final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;

    if (isApple) {
      showCupertinoDialog(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text(
            'زاد الذاكر — أذكار المسلم',
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
          ),
          content: const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'تطبيق إسلامي متكامل لليمن والعالم الإسلامي: الأذكار اليومية، مواقيت الصلاة المحلية، وضع رمضان، وضع عشر ذي الحجة، ووضع العبادة طوال السنة دون إنترنت.\n\nالإصدار 1.0.0',
              style: TextStyle(fontFamily: 'Cairo', fontSize: 13),
            ),
          ),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق', style: TextStyle(fontFamily: 'Cairo')),
            ),
          ],
        ),
      );
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: goldAccent.withValues(alpha: 0.5)),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            YemeniStarBadge(
              size: 76,
              fillColor: AppColors.primary.withValues(alpha: 0.14),
              borderColor: goldAccent,
              child: Icon(
                CupertinoIcons.book_fill,
                size: 32,
                color: isDark ? AppColors.darkGold : AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'زاد الذاكر — أذكار المسلم',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 17,
                color: isDark ? AppColors.darkGold : AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            const SanaaniFriezeDivider(horizontalPadding: 24),
            const SizedBox(height: 10),
            Text(
              'تطبيق إسلامي متكامل لليمن والعالم الإسلامي: الأذكار اليومية، مواقيت الصلاة المحلية، وضع رمضان، وضع عشر ذي الحجة، ووضع العبادة طوال السنة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
                fontSize: 13,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'الإصدار 1.0.0',
              style: TextStyle(
                color: goldAccent,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  double get _closestPresetScale {
    const presets = [0.85, 1.0, 1.2, 1.4];
    double best = presets[1];
    double minDiff = 999;
    for (final p in presets) {
      final diff = (_fontScale - p).abs();
      if (diff < minDiff) {
        minDiff = diff;
        best = p;
      }
    }
    return best;
  }

  String _seasonNameAr(ActiveSeason s) {
    switch (s) {
      case ActiveSeason.ramadan:
        return 'وضع رمضان';
      case ActiveSeason.dhulHijjah:
        return 'وضع العشر من ذي الحجة';
      case ActiveSeason.yearRound:
        return 'وضع طوال السنة';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDarkTheme ? AppColors.darkGold : AppColors.accent;
    final ctx = PrayerCalculator.getRamadanContext(_seasonSettings);
    final selectedMode = _seasonSettings.effectiveSeasonMode;
    final bottomInset = widget.isPushed
        ? MediaQuery.paddingOf(context).bottom + 28
        : iosTabBarBottomInset(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'الإعدادات والمزيد',
            automaticallyImplyLeading: widget.isPushed,
            leading: widget.isPushed
                ? CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.pop(context),
                    child: Icon(
                      CupertinoIcons.chevron_forward,
                      color: isDarkTheme ? AppColors.darkGold : AppColors.primary,
                      size: 22,
                    ),
                  )
                : null,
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
              padding: EdgeInsets.fromLTRB(18, 16, 18, bottomInset),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// ── 1. Unified App Season Mode ──
                    _SectionHeading('وضع التطبيق والمواسم'),
                    SanaaSegmentedControl<AppSeasonMode>(
                      height: 44,
                      groupValue: selectedMode,
                      onChanged: (val) => _updateSeasonal(
                        _seasonSettings.copyWith(seasonMode: val),
                      ),
                      options: const [
                        SanaaSegmentOption(
                          value: AppSeasonMode.auto,
                          label: 'تلقائي',
                        ),
                        SanaaSegmentOption(
                          value: AppSeasonMode.ramadan,
                          label: 'رمضان',
                        ),
                        SanaaSegmentOption(
                          value: AppSeasonMode.dhulHijjah,
                          label: 'ذي الحجة',
                        ),
                        SanaaSegmentOption(
                          value: AppSeasonMode.yearRound,
                          label: 'طوال السنة',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.primary
                            .withValues(alpha: isDarkTheme ? 0.18 : 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: goldAccent.withValues(alpha: 0.4),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.sparkles,
                            size: 16,
                            color: goldAccent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              selectedMode == AppSeasonMode.auto
                                  ? 'الوضع النشط حالياً: ${_seasonNameAr(ctx.activeSeason)} (يتبدل تلقائياً حسب التاريخ الهجري)'
                                  : 'الوضع المفعّل يدوياً: ${_seasonNameAr(ctx.activeSeason)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDarkTheme
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    /// ── 2. City & Local Prayer Calculation ──
                    _SectionHeading('المدينة وحساب المواقيت محلياً'),
                    IosInsetGroup(
                      children: [
                        _buildRow(
                          icon: CupertinoIcons.location_solid,
                          iconColor: goldAccent,
                          title: 'المدينة الحالية',
                          subtitle: _seasonSettings.cityName,
                          onTap: _pickCity,
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.compass,
                          iconColor: AppColors.primary,
                          title: 'طريقة حساب الصلاة',
                          subtitle: RamadanContentData.calculationMethodNames[
                                  _seasonSettings.calculationMethod] ??
                              _seasonSettings.calculationMethod,
                          onTap: _pickCalculationMethod,
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.clock,
                          iconColor: AppColors.secondary,
                          title: 'مذهب صلاة العصر',
                          subtitle: _seasonSettings.asrMadhhab == 2
                              ? 'الحنفي'
                              : 'الجمهور (الشافعي والمالكي والحنبلي)',
                          onTap: () => _updateSeasonal(
                            _seasonSettings.copyWith(
                              asrMadhhab:
                                  _seasonSettings.asrMadhhab == 1 ? 2 : 1,
                            ),
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.slider_horizontal_3,
                          iconColor: AppColors.heritageBrown,
                          title: 'الفروقات اليدوية للمواقيت',
                          subtitle: 'تقديم أو تأخير بالدقائق لكل صلاة',
                          onTap: _editManualAdjustments,
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('وقت الإمساك قبل الفجر',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    Text('إجراء احتياطي للسحور والصيام',
                                        style: TextStyle(
                                            fontSize: 11.5, color: Colors.grey)),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () => _updateSeasonal(
                                      _seasonSettings.copyWith(
                                        imsakOffsetMinutes:
                                            (_seasonSettings.imsakOffsetMinutes -
                                                    5)
                                                .clamp(0, 30),
                                      ),
                                    ),
                                    icon:
                                        const Icon(CupertinoIcons.minus_circle),
                                  ),
                                  Text(
                                    '${_seasonSettings.imsakOffsetMinutes} د',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  IconButton(
                                    onPressed: () => _updateSeasonal(
                                      _seasonSettings.copyWith(
                                        imsakOffsetMinutes:
                                            (_seasonSettings.imsakOffsetMinutes +
                                                    5)
                                                .clamp(0, 30),
                                      ),
                                    ),
                                    icon:
                                        const Icon(CupertinoIcons.plus_circle),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('تعديل التاريخ الهجري يدوياً',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    Text('لمراعاة ثبوت رؤية الهلال حسب البلد',
                                        style: TextStyle(
                                            fontSize: 11.5, color: Colors.grey)),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    onPressed: () => _updateSeasonal(
                                      _seasonSettings.copyWith(
                                        hijriOffsetDays:
                                            (_seasonSettings.hijriOffsetDays -
                                                    1)
                                                .clamp(-2, 2),
                                      ),
                                    ),
                                    icon:
                                        const Icon(CupertinoIcons.minus_circle),
                                  ),
                                  Text(
                                    _seasonSettings.hijriOffsetDays > 0
                                        ? '+${_seasonSettings.hijriOffsetDays}'
                                        : '${_seasonSettings.hijriOffsetDays}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  IconButton(
                                    onPressed: () => _updateSeasonal(
                                      _seasonSettings.copyWith(
                                        hijriOffsetDays:
                                            (_seasonSettings.hijriOffsetDays +
                                                    1)
                                                .clamp(-2, 2),
                                      ),
                                    ),
                                    icon:
                                        const Icon(CupertinoIcons.plus_circle),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    /// ── 3. Appearance & Experience ──
                    _SectionHeading('المظهر والتجربة'),
                    IosInsetGroup(
                      children: [
                        _buildRow(
                          icon: CupertinoIcons.moon_stars_fill,
                          iconColor: AppColors.evening,
                          title: 'الوضع الليلي',
                          subtitle: 'مظهر داكن مريح في الإضاءة الخافتة',
                          trailing: CupertinoSwitch(
                            value: _isDark,
                            onChanged: _toggleDarkMode,
                            activeTrackColor: AppColors.primary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.hand_draw_fill,
                          iconColor: AppColors.primary,
                          title: 'الاهتزاز التفاعلي',
                          subtitle: 'اهتزاز لطيف عند العد وإتمام الأذكار',
                          trailing: CupertinoSwitch(
                            value: _hapticsEnabled,
                            onChanged: _toggleHaptics,
                            activeTrackColor: AppColors.primary,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    _SectionHeading('حجم خط الأذكار'),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDarkTheme
                              ? AppColors.darkBorder
                              : AppColors.border,
                          width: 0.7,
                        ),
                      ),
                      child: Column(
                        children: [
                          SanaaSegmentedControl<double>(
                            height: 44,
                            groupValue: _closestPresetScale,
                            onChanged: _changeFontScale,
                            options: const [
                              SanaaSegmentOption(value: 0.85, label: 'صغير'),
                              SanaaSegmentOption(value: 1.0, label: 'متوسط'),
                              SanaaSegmentOption(value: 1.2, label: 'كبير'),
                              SanaaSegmentOption(value: 1.4, label: 'ضخم'),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const SanaaniFriezeDivider(),
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDarkTheme
                                  ? AppColors.darkBackground
                                  : AppColors.background,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: goldAccent.withValues(alpha: 0.3),
                                width: 0.7,
                              ),
                            ),
                            child: Text(
                              '« اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا »',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18 * _fontScale,
                                fontWeight: FontWeight.bold,
                                height: 1.7,
                                color: isDarkTheme
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 22),

                    /// ── 4. Customize Ramadan Portal Cards (collapsible outside Ramadan) ──
                    if (ctx.activeSeason == ActiveSeason.ramadan) ...[
                      _SectionHeading('تخصيص بطاقات بوابة رمضان'),
                      IosInsetGroup(
                        children: _buildPortalCardSwitches(),
                      ),
                      const SizedBox(height: 22),
                    ] else ...[
                      IosInsetGroup(
                        children: [
                          ExpansionTile(
                            tilePadding:
                                const EdgeInsets.symmetric(horizontal: 14),
                            title: const Text(
                              'تخصيص بطاقات بوابة رمضان',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: const Text(
                              'إظهار أو إخفاء أقسام رمضان عند تفعيلها',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            children: _buildPortalCardSwitches(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                    ],

                    /// ── 5. Tools & Occasions ──
                    _SectionHeading('الأدوات والمناسبات'),
                    IosInsetGroup(
                      children: [
                        _buildRow(
                          icon: CupertinoIcons.heart_fill,
                          iconColor: AppColors.heritageBrown,
                          title: 'الأذكار المفضلة',
                          subtitle: 'عرض وإدارة الأذكار المحفوظة',
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              CupertinoPageRoute(
                                builder: (_) => FavoritesScreen(
                                  onBrowseHome: () {
                                    Navigator.pop(context);
                                    widget.onBrowseHome?.call();
                                  },
                                ),
                              ),
                            );
                          },
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.calendar,
                          iconColor: AppColors.secondary,
                          title: 'التقويم الهجري والمناسبات',
                          subtitle: 'استعراض الأشهر الهجرية والمناسبات الإسلامية',
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              CupertinoPageRoute(
                                builder: (_) => const IslamicCalendarScreen(),
                              ),
                            );
                          },
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.bell_circle_fill,
                          iconColor: AppColors.primary,
                          title: 'التنبيهات والتذكير اليومي',
                          subtitle:
                              'تذكير الأذكار، التبكير للصلاة، وتنبيهات المواقيت والمواسم',
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              CupertinoPageRoute(
                                builder: (_) => const RemindersScreen(),
                              ),
                            );
                          },
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.sparkles,
                          iconColor: goldAccent,
                          title: 'جولة تعريفية بالتطبيق',
                          subtitle: 'استعراض الشاشة الترحيبية للتطبيق',
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              CupertinoPageRoute(
                                builder: (_) => const OnboardingScreen(),
                              ),
                            );
                          },
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    /// ── 6. Backup, Privacy & Data ──
                    _SectionHeading('النسخ الاحتياطي والبيانات المحلية'),
                    IosInsetGroup(
                      children: [
                        _buildRow(
                          icon: CupertinoIcons.share,
                          iconColor: AppColors.primary,
                          title: 'تصدير نسخة احتياطية (JSON)',
                          subtitle: 'حفظ ومشاركة جميع سجلاتك دون خادم',
                          onTap: _exportBackup,
                        ),
                        _buildRow(
                          icon: CupertinoIcons.arrow_down_doc,
                          iconColor: AppColors.secondary,
                          title: 'استيراد نسخة احتياطية',
                          subtitle: 'استعادة السجلات من ملف JSON',
                          onTap: _importBackup,
                        ),
                        _buildRow(
                          icon: CupertinoIcons.refresh,
                          iconColor: AppColors.heritageBrown,
                          title: 'العودة إلى الإعدادات الافتراضية',
                          subtitle: 'استرجاع المدينة والوضع التلقائي الافتراضي',
                          onTap: _resetToDefaults,
                        ),
                        _buildRow(
                          icon: CupertinoIcons.arrow_counterclockwise,
                          iconColor: AppColors.heritageBrown,
                          title: 'تصفير سجل الإحصائيات',
                          subtitle:
                              'إعادة ضبط عداد الأوراد والتسبيحات وسلسلة الأيام',
                          onTap: _confirmResetStats,
                        ),
                        _buildRow(
                          icon: CupertinoIcons.trash,
                          iconColor: AppColors.destructive,
                          title: 'حذف جميع بيانات المواسم المحلية',
                          subtitle: 'حذف سجلات الصيام والختمات والعبادات',
                          onTap: _deleteAllLocalData,
                        ),
                        _buildRow(
                          icon: CupertinoIcons.shield_lefthalf_fill,
                          iconColor: AppColors.secondary,
                          title: 'سياسة الخصوصية',
                          subtitle: 'بيان الخصوصية والرابط الرسمي المعتمد',
                          onTap: () {
                            Navigator.of(context, rootNavigator: true).push(
                              CupertinoPageRoute(
                                builder: (_) => const PrivacyPolicyScreen(),
                              ),
                            );
                          },
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        _buildRow(
                          icon: CupertinoIcons.info_circle_fill,
                          iconColor: AppColors.primary,
                          title: 'عن زاد الذاكر — أذكار المسلم',
                          subtitle: 'تفاصيل التطبيق والإصدار الحالي',
                          onTap: _showAboutDialog,
                          trailing: Icon(
                            CupertinoIcons.chevron_back,
                            size: 15,
                            color: isDarkTheme
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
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

  List<Widget> _buildPortalCardSwitches() {
    return [
      SwitchListTile.adaptive(
        title: const Text('متابعة الصيام'),
        value: _seasonSettings.showFastingCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showFastingCard: v)),
      ),
      SwitchListTile.adaptive(
        title: const Text('ختمة القرآن'),
        value: _seasonSettings.showKhatmaCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showKhatmaCard: v)),
      ),
      SwitchListTile.adaptive(
        title: const Text('برنامج العبادات اليومي'),
        value: _seasonSettings.showWorshipCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showWorshipCard: v)),
      ),
      SwitchListTile.adaptive(
        title: const Text('التراويح والقيام والوتر'),
        value: _seasonSettings.showNightPrayerCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showNightPrayerCard: v)),
      ),
      SwitchListTile.adaptive(
        title: const Text('السحور والإفطار'),
        value: _seasonSettings.showMealsCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showMealsCard: v)),
      ),
      SwitchListTile.adaptive(
        title: const Text('الصدقة والزكاة'),
        value: _seasonSettings.showCharityCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showCharityCard: v)),
      ),
      SwitchListTile.adaptive(
        title: const Text('التحديات الشخصية'),
        value: _seasonSettings.showChallengesCard,
        activeTrackColor: AppColors.primary,
        onChanged: (v) =>
            _updateSeasonal(_seasonSettings.copyWith(showChallengesCard: v)),
      ),
    ];
  }

  Widget _buildRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDarkTheme ? AppColors.darkGold : AppColors.accent;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              YemeniStarBadge(
                size: 40,
                fillColor:
                    iconColor.withValues(alpha: isDarkTheme ? 0.18 : 0.11),
                borderColor: goldAccent.withValues(alpha: 0.42),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: isDarkTheme
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDarkTheme
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String text;
  const _SectionHeading(this.text);

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 8),
      child: Text(
        text,
        style: AppTextStyles.titleSmall.copyWith(
          fontSize: 15.5,
          color:
              isDarkTheme ? AppColors.darkTextPrimary : AppColors.textPrimary,
        ),
      ),
    );
  }
}
