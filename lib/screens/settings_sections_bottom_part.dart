part of 'settings_screen.dart';

extension _SettingsSectionsBottomPart on _SettingsScreenState {
  List<Widget> _buildBottomSettingsSections({
    required BuildContext context,
    required bool isDarkTheme,
    required Color goldAccent,
    required RamadanContextInfo ctx,
  }) {
    return [
      /// ── 4. Customize Ramadan Portal Cards (collapsible outside Ramadan) ──
      if (ctx.activeSeason == ActiveSeason.ramadan) ...[
        const _SectionHeading(
          'تخصيص بطاقات بوابة رمضان',
          icon: CupertinoIcons.square_grid_2x2_fill,
        ),
        IosInsetGroup(children: _buildPortalCardSwitches()),
        const SizedBox(height: 22),
      ] else ...[
        IosInsetGroup(
          children: [
            ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 14),
              leading: Icon(
                CupertinoIcons.square_grid_2x2_fill,
                size: 18,
                color: goldAccent,
              ),
              title: const Text(
                'تخصيص بطاقات بوابة رمضان',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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
      const _SectionHeading(
        'الأدوات والمناسبات',
        icon: CupertinoIcons.app_badge_fill,
      ),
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
            subtitle: 'تذكير الأذكار، التبكير للصلاة، وتنبيهات المواقيت والمواسم',
            onTap: () {
              Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(builder: (_) => const RemindersScreen()),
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
                CupertinoPageRoute(builder: (_) => const OnboardingScreen()),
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

      /// ── 6. Backup & Local Data ──
      const _SectionHeading(
        'النسخ الاحتياطي والبيانات المحلية',
        icon: CupertinoIcons.tray_arrow_up_fill,
      ),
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
            subtitle: 'إعادة ضبط عداد الأوراد والتسبيحات وسلسلة الأيام',
            onTap: _confirmResetStats,
          ),
          _buildRow(
            icon: CupertinoIcons.trash,
            iconColor: AppColors.destructive,
            title: 'حذف جميع بيانات المواسم المحلية',
            subtitle: 'حذف سجلات الصيام والختمات والعبادات',
            onTap: _deleteAllLocalData,
          ),
        ],
      ),

      const SizedBox(height: 22),

      /// ── 7. Privacy & About ──
      const _SectionHeading(
        'الخصوصية وحول التطبيق',
        icon: CupertinoIcons.shield_lefthalf_fill,
      ),
      IosInsetGroup(
        children: [
          _buildRow(
            icon: CupertinoIcons.shield_lefthalf_fill,
            iconColor: AppColors.secondary,
            title: 'سياسة الخصوصية',
            subtitle: 'بيان الخصوصية والرابط الرسمي المعتمد',
            onTap: () {
              Navigator.of(context, rootNavigator: true).push(
                CupertinoPageRoute(builder: (_) => const PrivacyPolicyScreen()),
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
            subtitle: 'تفاصيل التطبيق والإصدار الحالي ١.٠.٠',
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
    ];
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

  Widget _buildStepperRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String valueLabel,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    required bool isDarkTheme,
    required Color goldAccent,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          YemeniStarBadge(
            size: 40,
            fillColor: iconColor.withValues(alpha: isDarkTheme ? 0.18 : 0.11),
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
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDarkTheme
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.2,
                    color: isDarkTheme
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: (isDarkTheme
                      ? AppColors.darkBackground
                      : AppColors.background)
                  .withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: goldAccent.withValues(alpha: 0.35),
                width: 0.7,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  onPressed: onMinus,
                  icon: Icon(
                    CupertinoIcons.minus,
                    size: 15,
                    color: isDarkTheme ? AppColors.darkGold : AppColors.primary,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    valueLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: isDarkTheme
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  onPressed: onPlus,
                  icon: Icon(
                    CupertinoIcons.plus,
                    size: 15,
                    color: isDarkTheme ? AppColors.darkGold : AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
