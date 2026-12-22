part of 'home_screen.dart';

extension _HomeScreenSectionsPart on _HomeScreenState {
  Widget _buildAchievementSliver({
    required bool isDark,
    required Color goldAccent,
    required String progressCardTitle,
    required double achievementPct,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: GestureDetector(
          onTap: () => widget.onNavigateToTab?.call(3),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : const Color(0xFFFBF7EF),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: goldAccent.withValues(alpha: 0.40),
                  width: 0.8,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 112,
                    child: Opacity(
                      opacity: isDark ? 0.45 : 0.72,
                      child: CustomPaint(
                        painter: SanaaCardSilhouettePainter(
                          wallColor: isDark
                              ? AppColors.darkGold
                              : const Color(0xFFA77A57),
                          trimColor: isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFFDFBF6),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    CupertinoIcons.rosette,
                                    size: 18,
                                    color: goldAccent,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      progressCardTitle,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: isDark
                                            ? AppColors.darkTextPrimary
                                            : AppColors.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _HabitCheckLine(
                                label: 'قراءة القرآن والختمة',
                                checked: _khatmaPct > 0,
                                isDark: isDark,
                              ),
                              const SizedBox(height: 4),
                              _HabitCheckLine(
                                label: _totalCompletions > 0
                                    ? 'الأذكار اليومية ($_totalCompletions مكتمل)'
                                    : 'الأذكار اليومية',
                                checked: _completedToday,
                                isDark: isDark,
                              ),
                              const SizedBox(height: 4),
                              _HabitCheckLine(
                                label: 'الصلاة في وقتها ($_todayOnTimePrayers/٥)',
                                checked: _todayOnTimePrayers >= 5,
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 74,
                          height: 74,
                          child: CustomPaint(
                            painter: SanaaProgressRingPainter(
                              progress: achievementPct,
                              activeColor: isDark
                                  ? AppColors.secondary
                                  : AppColors.primary,
                              trackColor: isDark
                                  ? AppColors.darkBorder
                                  : const Color(0xFFE5DAC7),
                              strokeWidth: 8.0,
                            ),
                            child: Center(
                              child: Text(
                                '${(achievementPct * 100).round()}%',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 72),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeritageGridSliver({
    required BuildContext context,
    required bool inRamadan,
    required bool inDhulHijjah,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          children: [
            Row(
              children: [
                _HeritageGridCard(
                  label: 'القرآن الكريم',
                  icon: CupertinoIcons.book_fill,
                  color: AppColors.accent,
                  onTap: () => _pushRoot(const QuranHubScreen()),
                ),
                const SizedBox(width: 8),
                _HeritageGridCard(
                  label: inRamadan
                      ? 'الختمة الرمضانية'
                      : (inDhulHijjah ? 'ختمة العشر' : 'ختمة القرآن'),
                  icon: CupertinoIcons.bookmark_fill,
                  color: AppColors.primary,
                  onTap: () => _pushRoot(const RamadanKhatmaScreen()),
                ),
                const SizedBox(width: 8),
                if (inRamadan)
                  _HeritageGridCard(
                    label: 'متابعة الصيام',
                    icon: CupertinoIcons.calendar_today,
                    color: AppColors.secondary,
                    onTap: () => _pushRoot(const RamadanFastingScreen()),
                  )
                else if (inDhulHijjah)
                  _HeritageGridCard(
                    label: 'عشر ذي الحجة',
                    icon: CupertinoIcons.sparkles,
                    color: AppColors.secondary,
                    onTap: () => widget.onNavigateToTab?.call(1),
                  )
                else
                  _HeritageGridCard(
                    label: 'المواقيت والقبلة',
                    icon: CupertinoIcons.compass_fill,
                    color: AppColors.secondary,
                    onTap: () => _pushRoot(const QiblaCompassScreen()),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _HeritageGridCard(
                  label: 'الأذكار المفضلة',
                  icon: CupertinoIcons.heart_fill,
                  color: AppColors.primary,
                  onTap: () => _pushRoot(
                    FavoritesScreen(
                      onBrowseHome: () {
                        Navigator.pop(context);
                        _scrollToAdhkar();
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (inRamadan)
                  _HeritageGridCard(
                    label: 'التراويح والقيام',
                    icon: CupertinoIcons.moon_stars_fill,
                    color: AppColors.evening,
                    onTap: () => _pushRoot(
                      const RamadanWorshipScreen(initialTab: 1),
                    ),
                  )
                else
                  _HeritageGridCard(
                    label: 'التقويم الهجري',
                    icon: CupertinoIcons.calendar,
                    color: AppColors.evening,
                    onTap: _openCalendar,
                  ),
                const SizedBox(width: 8),
                _HeritageGridCard(
                  label: inDhulHijjah ? 'الأضحية والصدقة' : 'الصدقة والزكاة',
                  icon: CupertinoIcons.gift_fill,
                  color: AppColors.heritageBrown,
                  onTap: () => _pushRoot(const RamadanCharityScreen()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyQuoteSliver({
    required BuildContext context,
    required bool isDark,
    required Color goldAccent,
    required bool inRamadan,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                if (inRamadan) {
                  _pushRoot(const RamadanAdhkarQiblaScreen());
                } else {
                  _openZekrList(jawameAdhkar);
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF103026), Color(0xFF0A2019)]
                        : const [Color(0xFF103A2E), Color(0xFF1D5846)],
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: goldAccent.withValues(alpha: 0.45),
                    width: 0.85,
                  ),
                ),
                child: Stack(
                  children: [
                    YemeniQamariyaBackdrop(
                      color: AppColors.goldLight,
                      opacity: isDark ? 0.08 : 0.11,
                    ),
                    Positioned(
                      right: 8,
                      top: 2,
                      bottom: 2,
                      child: SizedBox(
                        width: 34,
                        child: CustomPaint(
                          painter: SanaaMiniLanternPainter(
                            metalColor: AppColors.goldLight,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 13, 48, 13),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'دعاء اليوم',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.goldLight,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: _nextQuote,
                                      child: Icon(
                                        CupertinoIcons.refresh,
                                        size: 13,
                                        color: Colors.white.withValues(alpha: 0.78),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: _copyQuote,
                                      child: Icon(
                                        CupertinoIcons.doc_on_doc,
                                        size: 13,
                                        color: Colors.white.withValues(alpha: 0.78),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () {
                                        showShareCardPreviewSheet(
                                          context: context,
                                          title: 'مشاركة نفحة إيمانية',
                                          fileName: 'daily_ayah_dua',
                                          shareMessage:
                                              '«${_dailyQuote['text']!}» — ${_dailyQuote['source']!}',
                                          cardContent: SanaaShareCardFrame(
                                            badge:
                                                'نفحة اليوم • ${_ramadanSettings.cityName}',
                                            headline: _dailyQuote['source']!,
                                            body: '« ${_dailyQuote['text']!} »',
                                            footer: 'زاد الذاكر — أذكار المسلم',
                                          ),
                                        );
                                      },
                                      child: Icon(
                                        CupertinoIcons.share,
                                        size: 13,
                                        color: Colors.white.withValues(alpha: 0.78),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '« ${_dailyQuote['text']!} »',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    height: 1.5,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.55),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              CupertinoIcons.chevron_back,
                              size: 14,
                              color: Colors.white,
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
        ),
      ),
    );
  }
}
