part of 'zekr_details_screen.dart';

extension _ZekrDetailsCardPart on _ZekrDetailsScreenState {
  Widget _buildZekrPageCard({
    required BuildContext context,
    required ZekrModel pageZekr,
    required int zekrRepeat,
    required bool zekrDone,
    required bool isDark,
    required Color goldAccent,
  }) {
    return GestureDetector(
      onTap: _incrementCount,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: zekrDone
                    ? goldAccent.withValues(alpha: 0.75)
                    : (isDark ? AppColors.darkBorder : AppColors.border),
                width: zekrDone ? 1.6 : 1.1,
              ),
              boxShadow: isDark
                  ? []
                  : [
                      BoxShadow(
                        color: AppColors.primaryDark.withValues(alpha: 0.05),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Stack(
              children: [
                YemeniQamariyaBackdrop(
                  color: goldAccent,
                  opacity: isDark ? 0.05 : 0.06,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Column(
                    children: [
                      /// ── Top Toolbar: Font size, Counter, Copy & Reset ──
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              _CardToolButton(
                                icon: Icons.text_decrease_rounded,
                                tooltip: 'تصغير الخط',
                                onTap: () => _adjustFontScale(-0.1),
                              ),
                              const SizedBox(width: 6),
                              _CardToolButton(
                                icon: Icons.text_increase_rounded,
                                tooltip: 'تكبير الخط',
                                onTap: () => _adjustFontScale(0.1),
                              ),
                            ],
                          ),
                          ScaleTransition(
                            scale: _pulseAnimation,
                            child: SizedBox(
                              width: 92,
                              height: 92,
                              child: CustomPaint(
                                painter: TasbeehBezelPainter(
                                  progress: pageZekr.repeat > 0
                                      ? (zekrRepeat / pageZekr.repeat)
                                      : 0,
                                  primaryColor: AppColors.primary,
                                  goldColor: goldAccent,
                                  trackColor: isDark
                                      ? AppColors.darkBorder
                                      : AppColors.accent
                                          .withValues(alpha: 0.16),
                                  beadCount: pageZekr.repeat.clamp(4, 33),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$zekrRepeat',
                                        style: TextStyle(
                                          fontSize: 23,
                                          fontWeight: FontWeight.w900,
                                          height: 1.0,
                                          color: zekrDone
                                              ? goldAccent
                                              : (isDark
                                                  ? AppColors.darkGold
                                                  : AppColors.primary),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'من ${pageZekr.repeat}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          height: 1.0,
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                                  .withValues(alpha: 0.85)
                                              : AppColors.textPrimary
                                                  .withValues(alpha: 0.72),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              _CardToolButton(
                                icon: CupertinoIcons.refresh,
                                tooltip: 'إعادة العداد',
                                onTap: _resetCurrentCount,
                              ),
                              const SizedBox(width: 6),
                              _CardToolButton(
                                icon: CupertinoIcons.doc_on_doc,
                                tooltip: 'نسخ الذكر',
                                onTap: _copyCurrentZekr,
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      const SanaaniFriezeDivider(horizontalPadding: 12),
                      const SizedBox(height: 12),

                      /// ── Zekr Manuscript Text ──
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: ValueListenableBuilder<double>(
                              valueListenable: appFontSizeScaleNotifier,
                              builder: (context, fontScale, _) {
                                return Text(
                                  pageZekr.text,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.zekrText.copyWith(
                                    fontSize: 22 * fontScale,
                                    height: 1.85,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      /// ── Tap Hint / Completed Pill ──
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: zekrDone
                            ? Container(
                                key: const ValueKey('done'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: AppColors.success
                                        .withValues(alpha: 0.55),
                                    width: 1.1,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: AppColors.success,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'تم إكمال هذا الذكر',
                                      style: TextStyle(
                                        color: AppColors.success,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Container(
                                key: const ValueKey('hint'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isDark
                                        ? [
                                            AppColors.primary
                                                .withValues(alpha: 0.34),
                                            goldAccent.withValues(alpha: 0.18),
                                          ]
                                        : [
                                            AppColors.primary
                                                .withValues(alpha: 0.12),
                                            goldAccent.withValues(alpha: 0.14),
                                          ],
                                  ),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: isDark
                                        ? goldAccent.withValues(alpha: 0.55)
                                        : AppColors.primary
                                            .withValues(alpha: 0.42),
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: isDark ? 0.18 : 0.08,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.touch_app_rounded,
                                        size: 18,
                                        color: isDark
                                            ? goldAccent
                                            : AppColors.primary,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        'انقر على البطاقة للعد',
                                        style: TextStyle(
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.primaryDark,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? goldAccent
                                              : AppColors.primary,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Text(
                                          'المتبقي ${pageZekr.repeat - zekrRepeat}',
                                          style: TextStyle(
                                            color: isDark
                                                ? Colors.black87
                                                : Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavBar({
    required bool currentDone,
    required bool isDark,
    required Color goldAccent,
  }) {
    final isLast = currentIndex == widget.fullAdhkarList.length - 1;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(
          children: [
            _NavButton(
              icon: CupertinoIcons.chevron_forward,
              enabled: currentIndex > 0,
              onTap: _goPrevious,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: currentDone
                    ? AppColors.primary
                    : (isDark ? AppColors.darkCard : AppColors.surfaceVariant),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: isLast && currentDone ? _finishAll : _goNext,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: currentDone
                            ? goldAccent.withValues(alpha: 0.5)
                            : (isDark
                                ? AppColors.darkBorder
                                : AppColors.border),
                      ),
                      boxShadow: currentDone
                          ? [
                              BoxShadow(
                                color:
                                    AppColors.primary.withValues(alpha: 0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        isLast
                            ? (currentDone ? 'إنهاء الورد ✓' : 'تخطي وإنهاء')
                            : (currentDone ? 'الذكر التالي' : 'تخطي'),
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: currentDone
                              ? Colors.white
                              : (isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _NavButton(
              icon: CupertinoIcons.chevron_back,
              enabled: !isLast,
              onTap: _goNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _CardToolButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CardToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark ? AppColors.darkSurfaceVariant : AppColors.background,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
            ),
            child: Icon(
              icon,
              size: 17,
              color: isDark ? AppColors.darkTextPrimary : AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: enabled
              ? (isDark ? AppColors.darkCard : AppColors.card)
              : (isDark
                  ? AppColors.darkBackground
                  : AppColors.surfaceVariant.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: enabled
                ? AppColors.primary.withValues(alpha: 0.4)
                : (isDark ? AppColors.darkBorder : AppColors.border),
            width: 1.3,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled
              ? (isDark ? AppColors.darkGold : AppColors.primary)
              : (isDark ? Colors.grey[700] : Colors.grey[400]),
        ),
      ),
    );
  }
}
