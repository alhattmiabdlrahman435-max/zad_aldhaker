part of 'settings_screen.dart';

extension _SettingsSectionsTopPart on _SettingsScreenState {
  Widget _buildOverviewBanner({
    required bool isDarkTheme,
    required Color goldAccent,
    required RamadanContextInfo ctx,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDarkTheme
                ? const [Color(0xFF14352B), Color(0xFF0C201A)]
                : const [AppColors.primary, AppColors.secondary],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: goldAccent.withValues(alpha: 0.45),
            width: 0.85,
          ),
        ),
        child: Stack(
          children: [
            const YemeniQamariyaBackdrop(
              color: AppColors.goldLight,
              opacity: 0.09,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      YemeniStarBadge(
                        size: 46,
                        fillColor: AppColors.accent.withValues(alpha: 0.22),
                        borderColor:
                            AppColors.goldLight.withValues(alpha: 0.72),
                        child: const Icon(
                          CupertinoIcons.slider_horizontal_3,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'تخصيص تجربتك في زاد الذاكر',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_seasonSettings.cityName} • ${_seasonNameAr(ctx.activeSeason)}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _overviewPill(
                        icon: CupertinoIcons.location_solid,
                        label: _seasonSettings.cityName,
                        onTap: _pickCity,
                      ),
                      _overviewPill(
                        icon: _isDark
                            ? CupertinoIcons.moon_stars_fill
                            : CupertinoIcons.sun_max_fill,
                        label: _isDark ? 'الوضع الليلي' : 'الوضع النهاري',
                        onTap: () => _toggleDarkMode(!_isDark),
                      ),
                      _overviewPill(
                        icon: CupertinoIcons.textformat_size,
                        label: 'الخط ${(_fontScale * 100).round()}%',
                        onTap: () {
                          const presets = [0.85, 1.0, 1.2, 1.4];
                          final idx = presets.indexOf(_closestPresetScale);
                          _changeFontScale(presets[(idx + 1) % presets.length]);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _overviewPill({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.goldLight.withValues(alpha: 0.42),
              width: 0.7,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: AppColors.goldLight),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTopSettingsSections({
    required BuildContext context,
    required bool isDarkTheme,
    required Color goldAccent,
    required RamadanContextInfo ctx,
    required AppSeasonMode selectedMode,
  }) {
    return [
      _buildOverviewBanner(
        isDarkTheme: isDarkTheme,
        goldAccent: goldAccent,
        ctx: ctx,
      ),
      const SizedBox(height: 20),

      /// ── 1. Unified App Season Mode ──
      const _SectionHeading(
        'وضع التطبيق والمواسم',
        icon: CupertinoIcons.sparkles,
      ),
      SanaaSegmentedControl<AppSeasonMode>(
        height: 44,
        groupValue: selectedMode,
        onChanged: (val) =>
            _updateSeasonal(_seasonSettings.copyWith(seasonMode: val)),
        options: const [
          SanaaSegmentOption(value: AppSeasonMode.auto, label: 'تلقائي'),
          SanaaSegmentOption(value: AppSeasonMode.ramadan, label: 'رمضان'),
          SanaaSegmentOption(value: AppSeasonMode.dhulHijjah, label: 'ذي الحجة'),
          SanaaSegmentOption(
            value: AppSeasonMode.yearRound,
            label: 'طوال السنة',
          ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDarkTheme ? 0.18 : 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: goldAccent.withValues(alpha: 0.4),
            width: 0.7,
          ),
        ),
        child: Row(
          children: [
            Icon(CupertinoIcons.info_circle_fill, size: 15, color: goldAccent),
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
      const _SectionHeading(
        'المدينة وحساب المواقيت محلياً',
        icon: CupertinoIcons.compass_fill,
      ),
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
                asrMadhhab: _seasonSettings.asrMadhhab == 1 ? 2 : 1,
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
          _buildStepperRow(
            icon: CupertinoIcons.moon_zzz_fill,
            iconColor: AppColors.evening,
            title: 'وقت الإمساك قبل الفجر',
            subtitle: 'إجراء احتياطي للسحور والصيام',
            valueLabel: '${_seasonSettings.imsakOffsetMinutes} د',
            isDarkTheme: isDarkTheme,
            goldAccent: goldAccent,
            onMinus: () => _updateSeasonal(
              _seasonSettings.copyWith(
                imsakOffsetMinutes:
                    (_seasonSettings.imsakOffsetMinutes - 5).clamp(0, 30),
              ),
            ),
            onPlus: () => _updateSeasonal(
              _seasonSettings.copyWith(
                imsakOffsetMinutes:
                    (_seasonSettings.imsakOffsetMinutes + 5).clamp(0, 30),
              ),
            ),
          ),
          _buildStepperRow(
            icon: CupertinoIcons.calendar_today,
            iconColor: AppColors.primary,
            title: 'تعديل التاريخ الهجري يدوياً',
            subtitle: 'لمراعاة ثبوت رؤية الهلال حسب البلد',
            valueLabel: _seasonSettings.hijriOffsetDays > 0
                ? '+${_seasonSettings.hijriOffsetDays}'
                : '${_seasonSettings.hijriOffsetDays}',
            isDarkTheme: isDarkTheme,
            goldAccent: goldAccent,
            onMinus: () => _updateSeasonal(
              _seasonSettings.copyWith(
                hijriOffsetDays:
                    (_seasonSettings.hijriOffsetDays - 1).clamp(-2, 2),
              ),
            ),
            onPlus: () => _updateSeasonal(
              _seasonSettings.copyWith(
                hijriOffsetDays:
                    (_seasonSettings.hijriOffsetDays + 1).clamp(-2, 2),
              ),
            ),
          ),
        ],
      ),

      const SizedBox(height: 22),

      /// ── 3. Appearance & Experience ──
      const _SectionHeading(
        'المظهر والتجربة',
        icon: CupertinoIcons.paintbrush_fill,
      ),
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

      const _SectionHeading(
        'حجم خط الأذكار',
        icon: CupertinoIcons.textformat_size,
      ),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDarkTheme ? AppColors.darkBorder : AppColors.border,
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
    ];
  }
}
