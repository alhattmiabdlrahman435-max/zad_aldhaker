part of 'home_screen.dart';

extension _HomeScreenHeroPart on _HomeScreenState {
  Widget _buildHeroSliver({
    required bool isDark,
    required Color goldAccent,
    required double topPad,
    required String heroTitle,
    required String heroSubtitle,
    required PrayerTimesDay prayers,
  }) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 254 + topPad,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 18,
              child: ClipPath(
                clipper: const SanaaHeroArchClipper(archRise: 24),
                child: CustomPaint(
                  painter: SanaaHomeSkylinePainter(isDark: isDark),
                  child: const SizedBox.expand(),
                ),
              ),
            ),

            /// Top Controls (Unified Notifications Bell + Centered Yemeni City Pill)
            Positioned(
              top: topPad + 6,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => _pushRoot(const RemindersScreen()),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.goldLight.withValues(alpha: 0.35),
                              width: 0.7,
                            ),
                          ),
                          child: const Icon(
                            CupertinoIcons.bell,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        if (_enabledRemindersCount > 0)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.terracotta,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white, width: 1),
                              ),
                              child: Text(
                                '$_enabledRemindersCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _quickPickCity,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.goldLight.withValues(alpha: 0.40),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            CupertinoIcons.location_solid,
                            color: AppColors.goldLight,
                            size: 13,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _ramadanSettings.cityName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 36),
                ],
              ),
            ),

            /// Hero Title & Greeting (aligned over right sky above countdown)
            Positioned(
              top: topPad + 36,
              right: 22,
              width: 214,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    heroTitle,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFF5DA95),
                      height: 1.15,
                      shadows: [
                        Shadow(
                          color: Color(0x66000000),
                          blurRadius: 10,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    heroSubtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.90),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 1,
                        color: AppColors.goldLight.withValues(alpha: 0.55),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Icon(
                          CupertinoIcons.rhombus_fill,
                          size: 6,
                          color: AppColors.goldLight.withValues(alpha: 0.8),
                        ),
                      ),
                      Container(
                        width: 22,
                        height: 1,
                        color: AppColors.goldLight.withValues(alpha: 0.55),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            /// Floating Parchment Countdown Box on the right under title
            Positioned(
              right: 16,
              bottom: 0,
              child: ValueListenableBuilder<DateTime>(
                valueListenable: _clockNotifier,
                builder: (context, currentNow, _) {
                  final info = _computeCountdown(currentNow, prayers);
                  final formatted = PrayerCalculator.formatCountdown(
                    info.remaining,
                  );
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 214,
                        padding: const EdgeInsets.fromLTRB(26, 10, 16, 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFFBF7EF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: goldAccent.withValues(alpha: 0.55),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.35 : 0.14,
                              ),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              info.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.darkGold
                                    : AppColors.heritageBrown,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                formatted,
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                  height: 1.15,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: ['ساعة', 'دقيقة', 'ثانية'].map((u) {
                                  return Text(
                                    u,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: -4,
                        top: -18,
                        child: SizedBox(
                          width: 30,
                          height: 66,
                          child: CustomPaint(
                            painter: SanaaMiniLanternPainter(
                              metalColor: goldAccent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateBarSliver({
    required bool isDark,
    required String weekdayName,
    required HijriDate hijri,
    required String dateOnlyGreg,
  }) {
    return SliverToBoxAdapter(
      child: GestureDetector(
        onTap: _openCalendar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Row(
            children: [
              Icon(
                CupertinoIcons.calendar,
                size: 16,
                color: isDark ? AppColors.darkGold : AppColors.primary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '$weekdayName ${hijri.formatted}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                width: 1,
                height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
              Text(
                dateOnlyGreg,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrayerStripSliver({
    required BuildContext context,
    required bool isDark,
    required PrayerTimesDay prayers,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: ValueListenableBuilder<DateTime>(
          valueListenable: _clockNotifier,
          builder: (context, currentNow, _) {
            final info = _computeCountdown(currentNow, prayers);
            final entries = [
              ('الفجر', prayers.fajr, CupertinoIcons.sunrise),
              ('الشروق', prayers.sunrise, CupertinoIcons.sun_haze),
              ('الظهر', prayers.dhuhr, CupertinoIcons.sun_max),
              ('العصر', prayers.asr, CupertinoIcons.sun_dust),
              ('المغرب', prayers.maghrib, CupertinoIcons.sunset),
              ('العشاء', prayers.isha, CupertinoIcons.moon_stars),
            ];

            return GestureDetector(
              onTap: () => _pushRoot(
                const RamadanImsakiyahScreen(initialCurrentMonth: true),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.border,
                    width: 0.7,
                  ),
                ),
                child: Row(
                  children: List.generate(entries.length, (i) {
                    final item = entries[i];
                    final isActive = i == info.activePrayerIndex;
                    return Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? (isDark
                                  ? AppColors.darkGold.withValues(alpha: 0.22)
                                  : const Color(0xFFEBD8B8))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              item.$3,
                              size: 14,
                              color: isActive
                                  ? (isDark
                                      ? AppColors.darkGold
                                      : AppColors.primaryDark)
                                  : (isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.primary),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.$1,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: isActive
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                                color: isActive
                                    ? (isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.primaryDark)
                                    : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              _HomeScreenState._shortPrayerTime(item.$2),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
