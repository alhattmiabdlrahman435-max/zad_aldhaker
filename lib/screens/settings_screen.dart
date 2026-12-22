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

part 'settings_city_picker_part.dart';
part 'settings_dialogs_part.dart';
part 'settings_sections_top_part.dart';
part 'settings_sections_bottom_part.dart';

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
  }) =>
      _showSearchableCityPickerImpl(context, currentCityId: currentCityId);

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
                    ..._buildTopSettingsSections(
                      context: context,
                      isDarkTheme: isDarkTheme,
                      goldAccent: goldAccent,
                      ctx: ctx,
                      selectedMode: selectedMode,
                    ),
                    const SizedBox(height: 22),
                    ..._buildBottomSettingsSections(
                      context: context,
                      isDarkTheme: isDarkTheme,
                      goldAccent: goldAccent,
                      ctx: ctx,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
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
  final IconData? icon;
  const _SectionHeading(this.text, {this.icon});

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final accent = isDarkTheme ? AppColors.darkGold : AppColors.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 9),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: accent),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isDarkTheme
                  ? AppColors.darkTextPrimary
                  : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
