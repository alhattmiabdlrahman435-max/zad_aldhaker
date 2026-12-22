part of 'settings_screen.dart';

extension _SettingsDialogsPart on _SettingsScreenState {
  Future<void> _pickCity() async {
    final selected = await SettingsScreen.showSearchableCityPicker(
      context,
      currentCityId: _seasonSettings.cityId,
    );
    if (selected != null) {
      await _updateSeasonal(
        _seasonSettings.copyWith(
          cityId: selected.id,
          cityName: selected.nameAr,
          latitude: selected.latitude,
          longitude: selected.longitude,
          timezoneOffset: selected.timezoneOffset,
          calculationMethod: selected.defaultMethod,
        ),
      );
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
                      ? const Icon(
                          CupertinoIcons.checkmark_alt,
                          color: AppColors.primary,
                        )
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
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    ...labels.entries.map((entry) {
                      final val = current[entry.key] ?? 0;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            entry.value,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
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
                                    fontWeight: FontWeight.bold,
                                  ),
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
                          _seasonSettings.copyWith(prayerAdjustments: current),
                        );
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
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة'),
          ),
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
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
}
