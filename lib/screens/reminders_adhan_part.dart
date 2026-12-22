part of 'reminders_screen.dart';

extension _RemindersAdhanPart on _RemindersScreenState {
  Widget _buildAdhanSection(bool isDark, Color goldAccent) {
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return IosInsetGroup(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              YemeniStarBadge(
                size: 44,
                fillColor: AppColors.primary.withValues(
                  alpha: isDark ? 0.22 : 0.12,
                ),
                borderColor: goldAccent.withValues(alpha: 0.55),
                child: Icon(
                  CupertinoIcons.speaker_3_fill,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تشغيل الأذان عند دخول الوقت',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      'يصدح الأذان تلقائياً في أوقات الصلوات الخمس ($_cityName)',
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: _adhanConfig.enabled,
                onChanged: (val) =>
                    _updateAdhanConfig(_adhanConfig.copyWith(enabled: val)),
                activeTrackColor: AppColors.primary,
              ),
            ],
          ),
        ),
        if (_adhanConfig.enabled) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(CupertinoIcons.volume_up, size: 19, color: goldAccent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'صوت أذان عالٍ (قناة المنبّه)',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        'يرفع الصوت عبر قناة التنبيه ليُسمع بوضوح تام',
                        style: TextStyle(fontSize: 11, color: textSecondary),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _adhanConfig.loudMode,
                  onChanged: (val) =>
                      _updateAdhanConfig(_adhanConfig.copyWith(loudMode: val)),
                  activeTrackColor: AppColors.primary,
                ),
              ],
            ),
          ),
          if (!kIsWeb &&
              defaultTargetPlatform == TargetPlatform.android &&
              !_canExactAlarms)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: goldAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: goldAccent.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.exclamationmark_triangle_fill,
                    size: 18,
                    color: goldAccent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'فعّل إذن المنبّه الدقيق ليشتغل الأذان في الثانية المحددة حتى والشاشة مغلقة.',
                      style: TextStyle(fontSize: 11.5, color: textPrimary),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await AdhanService.requestExactAlarmsPermission();
                      final ok = await AdhanService.canScheduleExactAlarms();
                      _refresh(() => _canExactAlarms = ok);
                    },
                    child: const Text('تفعيل'),
                  ),
                ],
              ),
            ),
          for (final prayer in PrayerId.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'أذان ${prayer.nameAr}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    _formatPrayerClock(_timeForPrayer(prayer)),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: goldAccent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  CupertinoSwitch(
                    value: _adhanConfig.prayers[prayer] ?? true,
                    onChanged: (val) {
                      final nextPrayers =
                          Map<PrayerId, bool>.from(_adhanConfig.prayers)
                            ..[prayer] = val;
                      _updateAdhanConfig(
                        _adhanConfig.copyWith(prayers: nextPrayers),
                      );
                    },
                    activeTrackColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: ValueListenableBuilder<AdhanPlaybackState>(
              valueListenable: AdhanService.playbackNotifier,
              builder: (context, playback, _) {
                return Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: playback.isPlaying
                              ? AppColors.heritageBrown
                              : AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          if (playback.isPlaying) {
                            await AdhanService.stopAdhanNow();
                          } else {
                            await AdhanService.playAdhanNow(
                              prayerName: 'تجريبي',
                              cityName: _cityName,
                            );
                          }
                        },
                        icon: Icon(
                          playback.isPlaying
                              ? CupertinoIcons.stop_circle_fill
                              : CupertinoIcons.play_circle_fill,
                          size: 18,
                        ),
                        label: Text(
                          playback.isPlaying
                              ? 'إيقاف الأذان'
                              : 'تجربة الأذان الآن',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            isDark ? AppColors.darkGold : AppColors.primary,
                        side: BorderSide(
                          color: goldAccent.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        await AdhanService.scheduleTestAdhan(seconds: 5);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'سيصدح الأذان تلقائياً بعد 5 ثوانٍ (يمكنك إغلاق الشاشة للتجربة).',
                            ),
                            backgroundColor: AppColors.primary,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(CupertinoIcons.timer, size: 17),
                      label: const Text(
                        'بعد ٥ ث',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReminderRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String time,
    required bool enabled,
    required ValueChanged<bool> onToggle,
    required VoidCallback onTimeTap,
    required VoidCallback onTestTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        children: [
          Row(
            children: [
              YemeniStarBadge(
                size: 44,
                fillColor: iconColor.withValues(alpha: isDark ? 0.18 : 0.11),
                borderColor: goldAccent.withValues(alpha: 0.42),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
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
                value: enabled,
                onChanged: onToggle,
                activeTrackColor: AppColors.primary,
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
            child: enabled
                ? Padding(
                    padding: const EdgeInsets.only(top: 12, right: 56),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              onTap: onTimeTap,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: goldAccent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: goldAccent.withValues(alpha: 0.4),
                                    width: 0.7,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      CupertinoIcons.clock,
                                      size: 15,
                                      color: isDark
                                          ? AppColors.darkGold
                                          : AppColors.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      formatArabicTime(time),
                                      style: TextStyle(
                                        color: isDark
                                            ? AppColors.darkGold
                                            : AppColors.primaryDark,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              onPressed: onTestTap,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.bell_circle,
                                    size: 16,
                                    color: isDark
                                        ? AppColors.darkGold
                                        : AppColors.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'تجربة',
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? AppColors.darkGold
                                          : AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
