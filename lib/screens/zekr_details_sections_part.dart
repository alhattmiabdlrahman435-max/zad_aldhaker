part of 'zekr_details_screen.dart';

/// ── Mapping helpers ──────────────────────────────────────────────
class _AdhkarMeta {
  final String typeKey;
  final String displayTitle;
  final String completionMsg;
  const _AdhkarMeta(this.typeKey, this.displayTitle, this.completionMsg);
}

final Map<List<ZekrModel>, _AdhkarMeta> _adhkarMetaMap = {
  morningAdhkar: const _AdhkarMeta('morning', 'أذكار الصباح', 'أتممت أذكار الصباح كاملة'),
  eveningAdhkar: const _AdhkarMeta('evening', 'أذكار المساء', 'أتممت أذكار المساء كاملة'),
  sleepAdhkar: const _AdhkarMeta('sleep', 'أذكار النوم', 'أتممت أذكار النوم كاملة'),
  wakeupAdhkar: const _AdhkarMeta('wakeup', 'أذكار الاستيقاظ', 'أتممت أذكار الاستيقاظ كاملة'),
  prayerAdhkar: const _AdhkarMeta('prayer', 'أذكار الصلاة', 'أتممت أذكار الصلاة كاملة'),
  postPrayerAdhkar: const _AdhkarMeta('post_prayer', 'أذكار بعد الصلاة', 'أتممت أذكار ما بعد الصلاة كاملة'),
  prophetAdhkar: const _AdhkarMeta('prophet', 'أدعية النبي ﷺ', 'أتممت أدعية النبي ﷺ كاملة'),
  jawameAdhkar: const _AdhkarMeta('jawame', 'جوامع الدعاء', 'أتممت جوامع الدعاء كاملة'),
  quranAdhkar: const _AdhkarMeta('quran', 'الأدعية القرآنية', 'أتممت الأدعية القرآنية كاملة'),
  prophetsQuranAdhkar: const _AdhkarMeta('prophets_quran', 'أدعية الأنبياء', 'أتممت أدعية الأنبياء كاملة'),
  miscAdhkar: const _AdhkarMeta('misc', 'أذكار متفرقة', 'أتممت الأذكار المتفرقة كاملة'),
  athanAdhkar: const _AdhkarMeta('athan', 'أذكار سماع الأذان', 'أتممت أذكار سماع الأذان كاملة'),
  mosqueAdhkar: const _AdhkarMeta('mosque', 'أذكار المسجد', 'أتممت أذكار المسجد كاملة'),
  wuduAdhkar: const _AdhkarMeta('wudu', 'أذكار الوضوء', 'أتممت أذكار الوضوء كاملة'),
  houseAdhkar: const _AdhkarMeta('house', 'أذكار دخول وخروج المنزل', 'أتممت أذكار دخول وخروج المنزل كاملة'),
  toiletAdhkar: const _AdhkarMeta('toilet', 'الذكر عند الخلاء', 'أتممت الذكر عند الخلاء كاملاً'),
  foodDrinkAdhkar: const _AdhkarMeta('food_drink', 'الذكر عند الطعام والشراب', 'أتممت الذكر عند الطعام والشراب كاملاً'),
  hajjUmrahAdhkar: const _AdhkarMeta('hajj_umrah', 'أذكار الحج والعمرة', 'أتممت أذكار الحج والعمرة كاملة'),
  quranCompletionAdhkar: const _AdhkarMeta('quran_completion', 'دعاء ختم القرآن الكريم', 'أتممت دعاء ختم القرآن الكريم كاملاً'),
  prayerVirtuesAdhkar: const _AdhkarMeta('virtues', 'فضل الدعاء', 'أتممت قراءة فضل الدعاء كاملاً'),
  dhikrVirtuesAdhkar: const _AdhkarMeta('dhikr_virtues', 'فضل الذكر', 'أتممت قراءة فضل الذكر كاملاً'),
  surahVirtuesAdhkar: const _AdhkarMeta('surah_virtues', 'فضائل السور', 'أتممت قراءة فضائل السور كاملاً'),
  quranVirtuesAdhkar: const _AdhkarMeta('quran_virtues', 'فضائل القرآن', 'أتممت قراءة فضائل القرآن كاملاً'),
  deceasedAdhkar: const _AdhkarMeta('deceased', 'أدعية للميّت', 'أتممت أدعية الميّت كاملةً'),
  ruqyahAdhkar: const _AdhkarMeta('ruqyah', 'الرّقية الشرعية', 'أتممت الرّقية الشرعية كاملةً'),
  tasbeehAdhkar: const _AdhkarMeta('tasbeeh', 'تسابيح وأذكار عظيمة', 'أتممت الأذكار والتسابيح كاملة'),
};

const _defaultMeta = _AdhkarMeta(
  'tasbeeh',
  'تسابيح وأذكار عظيمة',
  'أتممت الأذكار والتسابيح كاملة',
);

List<String> _extractSections(List<ZekrModel> list) {
  final seen = <String>{};
  final sections = <String>[];
  for (final z in list) {
    if (seen.add(z.section)) sections.add(z.section);
  }
  return sections;
}

extension _ZekrDetailsSectionsPart on _ZekrDetailsScreenState {
  void _showSectionsSheet() {
    final currentSection = widget.fullAdhkarList[currentIndex].section;
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final goldAccent = isDark ? AppColors.darkGold : AppColors.gold;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.58,
          ),
          decoration: BoxDecoration(
            color: Theme.of(ctx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: goldAccent.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Icon(Icons.list_alt_rounded, color: goldAccent, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'أقسام ${_meta.displayTitle}',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
              Flexible(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  itemCount: _sections.length,
                  itemBuilder: (_, i) {
                    final section = _sections[i];
                    final isActive = section == currentSection;
                    final count = widget.fullAdhkarList
                        .where((z) => z.section == section)
                        .length;
                    final completed = widget.fullAdhkarList
                        .asMap()
                        .entries
                        .where((e) =>
                            e.value.section == section &&
                            _repeats[e.key] >= e.value.repeat)
                        .length;

                    return InkWell(
                      onTap: () => _jumpToSection(section),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.primary
                                  .withValues(alpha: isDark ? 0.18 : 0.07)
                              : null,
                          border: Border(
                            bottom: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border.withValues(alpha: 0.6),
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            YemeniStarBadge(
                              size: 34,
                              fillColor: isActive
                                  ? AppColors.primary
                                  : (isDark
                                      ? AppColors.darkSurfaceVariant
                                      : AppColors.surfaceVariant),
                              borderColor: goldAccent.withValues(alpha: 0.5),
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isActive
                                      ? Colors.white
                                      : (isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                section,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isActive
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isActive
                                      ? (isDark
                                          ? AppColors.darkGold
                                          : AppColors.primary)
                                      : (isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.textPrimary),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$completed/$count',
                              style: TextStyle(
                                fontSize: 12,
                                color: completed == count
                                    ? AppColors.success
                                    : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 4),
                            completed == count
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: AppColors.success,
                                  )
                                : Icon(
                                    Icons.chevron_left_rounded,
                                    size: 18,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionDots(bool isDark) {
    final goldAccent = isDark ? AppColors.darkGold : AppColors.gold;
    return GestureDetector(
      onTap: _showSectionsSheet,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(_sections.length, (i) {
            final isActive = i == _currentSectionIndex;
            final section = _sections[i];
            final allDone = widget.fullAdhkarList
                .asMap()
                .entries
                .where((e) => e.value.section == section)
                .every((e) => _repeats[e.key] >= e.value.repeat);

            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: isActive ? 20 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: allDone
                    ? AppColors.success
                    : isActive
                        ? goldAccent
                        : (isDark
                            ? AppColors.darkBorder
                            : AppColors.surfaceVariant),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ),
    );
  }

  List<Widget> _buildSegmentedProgressBar(bool isDark) {
    final total = widget.fullAdhkarList.length;
    if (total == 0) return [const Spacer()];
    final List<Widget> segments = [];
    final goldAccent = isDark ? AppColors.darkGold : AppColors.gold;

    for (int i = 0; i < _sections.length; i++) {
      final section = _sections[i];
      final sectionZekrs =
          widget.fullAdhkarList.where((z) => z.section == section).toList();
      final count = sectionZekrs.length;
      if (count == 0) continue;
      final weight = count / total;

      final firstIndex =
          widget.fullAdhkarList.indexWhere((z) => z.section == section);
      final lastIndex = firstIndex + count - 1;

      double progress = 0.0;
      if (currentIndex > lastIndex) {
        progress = 1.0;
      } else if (currentIndex < firstIndex) {
        progress = 0.0;
      } else {
        progress = (currentIndex - firstIndex + 1) / count;
      }

      segments.add(
        Expanded(
          flex: (weight * 1000).round().clamp(1, 1000),
          child: GestureDetector(
            onTap: () => _jumpToSection(section),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: TweenAnimationBuilder<double>(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  tween: Tween<double>(begin: 0.0, end: progress),
                  builder: (context, val, _) {
                    final activeColor =
                        val == 1.0 ? goldAccent : AppColors.primary;
                    return LinearProgressIndicator(
                      value: val,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(3),
                      color: activeColor,
                      backgroundColor: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceVariant,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }
    return segments;
  }

  Widget _buildSectionToast(Color goldAccent) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: _sectionToastText != null
          ? Padding(
              key: ValueKey(_sectionToastText),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: goldAccent.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.goldLight,
                      size: 15,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _sectionToastText!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : const SizedBox(height: 8),
    );
  }
}
