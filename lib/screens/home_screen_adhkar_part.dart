part of 'home_screen.dart';

extension _HomeScreenAdhkarPart on _HomeScreenState {
  Widget _buildSearchFieldSliver({
    required BuildContext context,
    required bool isDark,
    required Color goldAccent,
  }) {
    return SliverToBoxAdapter(
      key: _adhkarSectionKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _searchQuery.isNotEmpty
                      ? goldAccent
                      : (isDark ? AppColors.darkBorder : AppColors.border),
                  width: 0.8,
                ),
              ),
              child: TextField(
                controller: _searchController,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'ابحث عن ذكر أو دعاء أو قسم (بدون تشكيل)...',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                  prefixIcon: Icon(
                    CupertinoIcons.search,
                    size: 18,
                    color: _searchQuery.isNotEmpty
                        ? AppColors.primary
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary),
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            CupertinoIcons.clear_thick_circled,
                            size: 17,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            FocusScope.of(context).unfocus();
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabsSliver() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SanaaSegmentedControl<int>(
          groupValue: _selectedCategoryIndex,
          onChanged: (val) => _refresh(() => _selectedCategoryIndex = val),
          options: const [
            SanaaSegmentOption(
              value: 0,
              label: 'اليومية',
              icon: CupertinoIcons.sun_max_fill,
            ),
            SanaaSegmentOption(
              value: 1,
              label: 'الصلاة',
              icon: CupertinoIcons.clock_fill,
            ),
            SanaaSegmentOption(
              value: 2,
              label: 'الأدعية',
              icon: CupertinoIcons.book_fill,
            ),
            SanaaSegmentOption(
              value: 3,
              label: 'الفضائل',
              icon: CupertinoIcons.star_fill,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySliver() {
    final String categoryKey;
    switch (_selectedCategoryIndex) {
      case 0:
        categoryKey = 'daily';
        break;
      case 1:
        categoryKey = 'prayer';
        break;
      case 2:
        categoryKey = 'duas';
        break;
      case 3:
      default:
        categoryKey = 'virtues';
        break;
    }

    final cards = _allSectionCards
        .where((c) => c['category'] == categoryKey)
        .toList();

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      sliver: SliverList.builder(
        itemCount: cards.length,
        itemBuilder: (context, index) {
          final card = cards[index];
          final adhkarList = card['adhkarList'] as List<ZekrModel>?;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              title: card['title'] as String,
              subtitle: card['subtitle'] as String,
              icon: card['icon'] as IconData,
              iconColor: card['iconColor'] as Color,
              itemCount: (card['customCount'] as int?) ?? adhkarList?.length,
              onTap: () {
                if (card['openScreen'] != null) {
                  _openCustomScreen(card['openScreen'] as String?);
                } else if (card['isTasbeehScreen'] == true) {
                  _openTasbeeh();
                } else if (adhkarList != null) {
                  _openZekrList(adhkarList);
                }
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchSliver(List<Map<String, dynamic>> results, bool isDark) {
    if (results.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: Column(
            children: [
              YemeniStarBadge(
                size: 72,
                fillColor: (isDark ? AppColors.darkGold : AppColors.accent)
                    .withValues(alpha: 0.1),
                borderColor: (isDark ? AppColors.darkGold : AppColors.accent)
                    .withValues(alpha: 0.5),
                child: Icon(
                  CupertinoIcons.search,
                  size: 30,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'لا توجد نتائج بحث مطابقة',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'جرّب البحث بكلمة أقصر أو مختلفة من متن الذكر أو اسم القسم.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      sliver: SliverList.builder(
        itemCount: results.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10, right: 4),
              child: Text(
                'نتائج البحث (${results.length})',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkGold : AppColors.primary,
                ),
              ),
            );
          }

          final card = results[index - 1];
          final adhkarList = card['adhkarList'] as List<ZekrModel>?;
          final matchSnippet = card['matchSnippet'] as String?;
          final matchedIndex = (card['matchedIndex'] as int?) ?? 0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              title: card['title'] as String,
              subtitle: card['subtitle'] as String,
              icon: card['icon'] as IconData,
              iconColor: card['iconColor'] as Color,
              itemCount: (card['customCount'] as int?) ?? adhkarList?.length,
              matchSnippet: matchSnippet,
              onTap: () {
                if (card['openScreen'] != null) {
                  _openCustomScreen(card['openScreen'] as String?);
                } else if (card['isTasbeehScreen'] == true) {
                  _openTasbeeh();
                } else if (adhkarList != null) {
                  _openZekrList(adhkarList, initialIndex: matchedIndex);
                }
              },
            ),
          );
        },
      ),
    );
  }

  ({String label, Duration remaining, int activePrayerIndex}) _computeCountdown(
    DateTime now,
    PrayerTimesDay prayers,
  ) {
    final season = _ramadanCtx?.activeSeason ?? ActiveSeason.yearRound;
    final isFastingSeason =
        season == ActiveSeason.ramadan || season == ActiveSeason.dhulHijjah;
    final list = <({String label, DateTime time})>[
      (label: 'الفجر', time: prayers.fajr),
      (label: 'الشروق', time: prayers.sunrise),
      (label: 'الظهر', time: prayers.dhuhr),
      (label: 'العصر', time: prayers.asr),
      (label: 'المغرب', time: prayers.maghrib),
      (label: 'العشاء', time: prayers.isha),
    ];

    for (int i = 0; i < list.length; i++) {
      if (now.isBefore(list[i].time)) {
        final label = (isFastingSeason && i == 4)
            ? 'متبقي على الإفطار'
            : (isFastingSeason && i == 0)
                ? 'متبقي على الفجر'
                : 'متبقي على ${list[i].label}';
        return (
          label: label,
          remaining: list[i].time.difference(now),
          activePrayerIndex: i,
        );
      }
    }

    final tomorrowFajr = prayers.fajr.add(const Duration(days: 1));
    return (
      label: 'متبقي على الفجر',
      remaining: tomorrowFajr.difference(now),
      activePrayerIndex: 0,
    );
  }
}

class _HabitCheckLine extends StatelessWidget {
  final String label;
  final bool checked;
  final bool isDark;

  const _HabitCheckLine({
    required this.label,
    required this.checked,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          checked ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
          size: 14,
          color: checked
              ? (isDark ? AppColors.darkGold : AppColors.primary)
              : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _HeritageGridCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HeritageGridCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Material(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.border,
                width: 0.7,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
