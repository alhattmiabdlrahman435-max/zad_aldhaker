part of 'reminders_screen.dart';

extension _RemindersSectionsPart on _RemindersScreenState {
  Widget _buildHeroBanner(bool isDark, Color goldAccent) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? [const Color(0xFF133329), const Color(0xFF0D201A)]
                : [AppColors.primary, AppColors.secondary],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: goldAccent.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
        child: Stack(
          children: [
            const YemeniQamariyaBackdrop(
              color: AppColors.goldLight,
              opacity: 0.10,
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  YemeniStarBadge(
                    size: 54,
                    fillColor: AppColors.accent.withValues(alpha: 0.22),
                    borderColor: AppColors.goldLight.withValues(alpha: 0.7),
                    child: const Icon(
                      CupertinoIcons.bell_fill,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'حافظ على وردك اليومي',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'عيّن منبهاً هادئاً يذكّرك بأذكار الصباح والمساء في أوقاتك المفضلة.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                            height: 1.5,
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

  Widget _buildEarlyPrayerSection(bool isDark, Color goldAccent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 10),
          child: Text(
            'منبّه التبكير للصلاة',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 16,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ),
        IosInsetGroup(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  YemeniStarBadge(
                    size: 44,
                    fillColor: AppColors.primary.withValues(
                      alpha: isDark ? 0.18 : 0.11,
                    ),
                    borderColor: goldAccent.withValues(alpha: 0.42),
                    child: const Icon(
                      CupertinoIcons.clock_fill,
                      color: AppColors.primary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'التنبيه قبل الأذان بـ ١٠ دقائق',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'يُذكّرك بالوضوء والتهيؤ للصلوات الخمس',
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
                  CupertinoSwitch(
                    value: _earlyPrayerEnabled,
                    onChanged: _toggleEarlyPrayerReminder,
                    activeTrackColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSeasonalRemindersSection(bool isDark, Color goldAccent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 10),
          child: Text(
            'تنبيهات المواقيت والمواسم',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 16,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ),
        IosInsetGroup(
          children: _seasonalReminders.map((r) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.title,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          r.description,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () => _editSeasonalTiming(r),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: goldAccent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _formatSeasonalTimingLabel(r),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppColors.darkGold
                                    : AppColors.heritageBrown,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  CupertinoSwitch(
                    value: r.enabled,
                    onChanged: (v) => _toggleSeasonalReminder(r, v),
                    activeTrackColor: AppColors.primary,
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _editSeasonalTiming(RamadanReminderConfig item) async {
    final db = await RamadanDatabase.getInstance();
    if (!mounted) return;
    if (item.isRelativeToPrayer) {
      final options = item.key == 'pre_iftar'
          ? [10, 15, 30]
          : (item.key == 'suhoor' ? [30, 45, 60, 90] : [0, 5, 10, 15]);
      final chosen = await showModalBottomSheet<int>(
        context: context,
        useRootNavigator: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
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
                Text(
                  'تخصيص وقت ${item.title}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ...options.map(
                  (mins) => ListTile(
                    title: Text(
                      mins == 0
                          ? 'عند دخول الوقت تماماً'
                          : 'قبل الوقت بـ $mins دقيقة',
                    ),
                    trailing: item.offsetMinutes == mins
                        ? const Icon(
                            CupertinoIcons.checkmark_alt,
                            color: AppColors.primary,
                          )
                        : null,
                    onTap: () => Navigator.pop(ctx, mins),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (chosen != null) {
        await db.saveReminder(
          RamadanReminderConfig(
            key: item.key,
            title: item.title,
            description: item.description,
            enabled: item.enabled,
            offsetMinutes: chosen,
            isRelativeToPrayer: item.isRelativeToPrayer,
            soundName: item.soundName,
          ),
        );
        await RamadanNotificationService.rescheduleAll();
        await _loadSettings();
      }
      return;
    }

    final initialHour = (item.offsetMinutes ~/ 60).clamp(0, 23);
    final initialMinute = (item.offsetMinutes % 60).clamp(0, 59);
    if (!mounted) return;
    final picked = await showPlatformTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );
    if (picked != null) {
      await db.saveReminder(
        RamadanReminderConfig(
          key: item.key,
          title: item.title,
          description: item.description,
          enabled: item.enabled,
          offsetMinutes: picked.hour * 60 + picked.minute,
          isRelativeToPrayer: false,
          soundName: item.soundName,
        ),
      );
      await RamadanNotificationService.rescheduleAll();
      await _loadSettings();
    }
  }

  Future<void> _testNotification(String type) async {
    final notificationService = await NotificationService.getInstance();

    int id = 0;
    String title = '';
    String body = '';

    if (type == 'morning') {
      id = 1;
      title = 'أذكار الصباح ☀️';
      body = 'حان الآن وقت قراءة أذكار الصباح والتسبيح.';
    } else if (type == 'evening') {
      id = 2;
      title = 'أذكار المساء 🌙';
      body = 'حان الآن وقت قراءة أذكار المساء والتسبيح.';
    } else if (type == 'custom') {
      id = 3;
      title = 'تذكير بالورد اليومي 📿';
      body = 'تذكير بقراءة أورادك وأذكارك اليومية.';
    }

    final granted = await notificationService.requestPermissions();
    if (!granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'الرجاء تفعيل إشعارات التطبيق من إعدادات النظام لتتمكن من التجربة.',
            ),
          ),
        );
      }
      return;
    }

    await notificationService.scheduleTestNotification(
      id: id,
      title: title,
      body: body,
      seconds: 3,
      payload: type,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('سيصلك تنبيه تجريبي بعد 3 ثوانٍ...'),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}
