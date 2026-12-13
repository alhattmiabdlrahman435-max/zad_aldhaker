import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/zekr_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/ios_components.dart';
import '../widgets/yemeni_ornaments.dart';
import '../main.dart';
import 'completed_screen.dart';
import '../data/morning_adhkar.dart';
import '../data/evening_adhkar.dart';
import '../data/sleep_adhkar.dart';
import '../data/wakeup_adhkar.dart';
import '../data/prayer_adhkar.dart';
import '../data/post_prayer_adhkar.dart';
import '../data/prophet_adhkar.dart';
import '../data/jawame_adhkar.dart';
import '../data/quran_adhkar.dart';
import '../data/prophets_quran_adhkar.dart';
import '../data/misc_adhkar.dart';
import '../data/athan_adhkar.dart';
import '../data/mosque_adhkar.dart';
import '../data/wudu_adhkar.dart';
import '../data/house_adhkar.dart';
import '../data/toilet_adhkar.dart';
import '../data/food_drink_adhkar.dart';
import '../data/hajj_umrah_adhkar.dart';
import '../data/quran_completion_adhkar.dart';
import '../data/prayer_virtues_adhkar.dart';
import '../data/dhikr_virtues_adhkar.dart';
import '../data/surah_virtues_adhkar.dart';
import '../data/quran_virtues_adhkar.dart';
import '../data/deceased_adhkar.dart';
import '../data/ruqyah_adhkar.dart';
import '../data/tasbeeh_adhkar.dart';
import '../services/storage_service.dart';

/// ── Mapping helpers ──────────────────────────────────────────────
class _AdhkarMeta {
  final String typeKey;
  final String displayTitle;
  final String completionMsg;
  const _AdhkarMeta(this.typeKey, this.displayTitle, this.completionMsg);
}

final Map<List<ZekrModel>, _AdhkarMeta> _adhkarMetaMap = {
  morningAdhkar:          const _AdhkarMeta('morning',          'أذكار الصباح',              'أتممت أذكار الصباح كاملة'),
  eveningAdhkar:          const _AdhkarMeta('evening',          'أذكار المساء',              'أتممت أذكار المساء كاملة'),
  sleepAdhkar:            const _AdhkarMeta('sleep',            'أذكار النوم',               'أتممت أذكار النوم كاملة'),
  wakeupAdhkar:           const _AdhkarMeta('wakeup',           'أذكار الاستيقاظ',           'أتممت أذكار الاستيقاظ كاملة'),
  prayerAdhkar:           const _AdhkarMeta('prayer',           'أذكار الصلاة',              'أتممت أذكار الصلاة كاملة'),
  postPrayerAdhkar:       const _AdhkarMeta('post_prayer',      'أذكار بعد الصلاة',          'أتممت أذكار ما بعد الصلاة كاملة'),
  prophetAdhkar:          const _AdhkarMeta('prophet',          'أدعية النبي ﷺ',            'أتممت أدعية النبي ﷺ كاملة'),
  jawameAdhkar:           const _AdhkarMeta('jawame',           'جوامع الدعاء',              'أتممت جوامع الدعاء كاملة'),
  quranAdhkar:            const _AdhkarMeta('quran',            'الأدعية القرآنية',           'أتممت الأدعية القرآنية كاملة'),
  prophetsQuranAdhkar:    const _AdhkarMeta('prophets_quran',   'أدعية الأنبياء',            'أتممت أدعية الأنبياء كاملة'),
  miscAdhkar:             const _AdhkarMeta('misc',             'أذكار متفرقة',              'أتممت الأذكار المتفرقة كاملة'),
  athanAdhkar:            const _AdhkarMeta('athan',            'أذكار سماع الأذان',         'أتممت أذكار سماع الأذان كاملة'),
  mosqueAdhkar:           const _AdhkarMeta('mosque',           'أذكار المسجد',              'أتممت أذكار المسجد كاملة'),
  wuduAdhkar:             const _AdhkarMeta('wudu',             'أذكار الوضوء',              'أتممت أذكار الوضوء كاملة'),
  houseAdhkar:            const _AdhkarMeta('house',            'أذكار دخول وخروج المنزل',   'أتممت أذكار دخول وخروج المنزل كاملة'),
  toiletAdhkar:           const _AdhkarMeta('toilet',           'الذكر عند الخلاء',          'أتممت الذكر عند الخلاء كاملاً'),
  foodDrinkAdhkar:        const _AdhkarMeta('food_drink',       'الذكر عند الطعام والشراب',  'أتممت الذكر عند الطعام والشراب كاملاً'),
  hajjUmrahAdhkar:        const _AdhkarMeta('hajj_umrah',       'أذكار الحج والعمرة',        'أتممت أذكار الحج والعمرة كاملة'),
  quranCompletionAdhkar:  const _AdhkarMeta('quran_completion', 'دعاء ختم القرآن الكريم',    'أتممت دعاء ختم القرآن الكريم كاملاً'),
  prayerVirtuesAdhkar:    const _AdhkarMeta('virtues',          'فضل الدعاء',               'أتممت قراءة فضل الدعاء كاملاً'),
  dhikrVirtuesAdhkar:     const _AdhkarMeta('dhikr_virtues',    'فضل الذكر',                'أتممت قراءة فضل الذكر كاملاً'),
  surahVirtuesAdhkar:     const _AdhkarMeta('surah_virtues',    'فضائل السور',              'أتممت قراءة فضائل السور كاملاً'),
  quranVirtuesAdhkar:     const _AdhkarMeta('quran_virtues',    'فضائل القرآن',             'أتممت قراءة فضائل القرآن كاملاً'),
  deceasedAdhkar:         const _AdhkarMeta('deceased',         'أدعية للميّت',              'أتممت أدعية الميّت كاملةً'),
  ruqyahAdhkar:           const _AdhkarMeta('ruqyah',           'الرّقية الشرعية',           'أتممت الرّقية الشرعية كاملةً'),
  tasbeehAdhkar:          const _AdhkarMeta('tasbeeh',           'تسابيح وأذكار عظيمة',      'أتممت الأذكار والتسابيح كاملة'),
};

const _defaultMeta = _AdhkarMeta('tasbeeh', 'تسابيح وأذكار عظيمة', 'أتممت الأذكار والتسابيح كاملة');

List<String> _extractSections(List<ZekrModel> list) {
  final seen = <String>{};
  final sections = <String>[];
  for (final z in list) {
    if (seen.add(z.section)) sections.add(z.section);
  }
  return sections;
}

class ZekrDetailsScreen extends StatefulWidget {
  final List<ZekrModel> fullAdhkarList;
  final int initialIndex;

  const ZekrDetailsScreen({
    super.key,
    required this.fullAdhkarList,
    required this.initialIndex,
  });

  @override
  State<ZekrDetailsScreen> createState() => _ZekrDetailsScreenState();
}

class _ZekrDetailsScreenState extends State<ZekrDetailsScreen>
    with SingleTickerProviderStateMixin {
  late int currentIndex;
  late PageController _pageController;
  late List<int> _repeats;
  StorageService? _storageService;
  bool _isFav = false;

  late final _AdhkarMeta _meta;
  late final List<String> _sections;
  String? _sectionToastText;

  int get currentRepeat => _repeats[currentIndex];
  bool get isDone => currentRepeat >= widget.fullAdhkarList[currentIndex].repeat;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    final safeInitial = widget.fullAdhkarList.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.fullAdhkarList.length - 1);
    currentIndex = safeInitial;
    _pageController = PageController(initialPage: safeInitial);
    _repeats = List<int>.filled(widget.fullAdhkarList.length, 0);
    _meta = _adhkarMetaMap[widget.fullAdhkarList] ?? _defaultMeta;
    _sections = _extractSections(widget.fullAdhkarList);
    _initStorage();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOutBack),
    );
    _pulseController.addStatusListener((status) {
      if (status == AnimationStatus.completed) _pulseController.reverse();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _initStorage() async {
    _storageService = await StorageService.getInstance();
    _updateFavoriteStatus();
  }

  void _updateFavoriteStatus() {
    if (_storageService == null || widget.fullAdhkarList.isEmpty) return;
    final zekr = widget.fullAdhkarList[currentIndex];
    setState(() {
      _isFav = _storageService!.isFavorite(_meta.typeKey, zekr.id);
    });
  }

  void _incrementCount() {
    final completedPageIndex = currentIndex;
    final zekr = widget.fullAdhkarList[completedPageIndex];
    if (_repeats[completedPageIndex] < zekr.repeat) {
      setState(() {
        _repeats[completedPageIndex]++;
      });
      _pulseController.forward(from: 0);
      if (appHapticsNotifier.value) {
        HapticFeedback.lightImpact();
      }

      if (_repeats[completedPageIndex] == zekr.repeat) {
        if (appHapticsNotifier.value) {
          HapticFeedback.mediumImpact();
        }
        Future.delayed(const Duration(milliseconds: 480), () {
          if (mounted &&
              currentIndex == completedPageIndex &&
              _repeats[completedPageIndex] == zekr.repeat) {
            _goNext();
          }
        });
      }
    }
  }

  void _resetCurrentCount() {
    if (_repeats[currentIndex] == 0) return;
    setState(() {
      _repeats[currentIndex] = 0;
    });
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
  }

  void _copyCurrentZekr() {
    final zekr = widget.fullAdhkarList[currentIndex];
    Clipboard.setData(ClipboardData(text: zekr.text));
    if (appHapticsNotifier.value) {
      HapticFeedback.selectionClick();
    }
    _showTopNotice('تم نسخ الذكر بنجاح');
  }

  Future<void> _adjustFontScale(double delta) async {
    final next = (appFontSizeScaleNotifier.value + delta).clamp(0.8, 1.5);
    appFontSizeScaleNotifier.value = double.parse(next.toStringAsFixed(2));
    await _storageService?.setFontSizeScale(appFontSizeScaleNotifier.value);
  }

  void _goNext() {
    final isLast = currentIndex == widget.fullAdhkarList.length - 1;
    if (isLast) {
      _finishAll();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _goPrevious() {
    if (currentIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finishAll() async {
    if (_storageService != null) {
      await _storageService!.recordCompletion();
      appDataRefreshNotifier.value++;
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      CupertinoPageRoute(
        builder: (_) => CompletedScreen(
          title: _meta.completionMsg,
          sectionTitle: _meta.displayTitle,
          totalCount: widget.fullAdhkarList.length,
          completedCount: widget.fullAdhkarList.length,
          adhkarList: widget.fullAdhkarList,
        ),
      ),
    );
  }

  void _onPageChanged(int index) {
    final oldSection = widget.fullAdhkarList[currentIndex].section;
    setState(() {
      currentIndex = index;
    });
    _updateFavoriteStatus();

    final newSection = widget.fullAdhkarList[index].section;
    if (newSection != oldSection) {
      _showTopNotice(newSection);
    }
  }

  void _showTopNotice(String message) {
    setState(() {
      _sectionToastText = message;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _sectionToastText == message) {
        setState(() {
          _sectionToastText = null;
        });
      }
    });
  }

  void _jumpToSection(String section) {
    final idx = widget.fullAdhkarList.indexWhere((z) => z.section == section);
    if (idx >= 0) {
      Navigator.pop(context);
      _pageController.animateToPage(
        idx,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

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
              top: BorderSide(color: goldAccent.withValues(alpha: 0.45), width: 1.2),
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
                          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.border),
              Flexible(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  itemCount: _sections.length,
                  itemBuilder: (_, i) {
                    final section = _sections[i];
                    final isActive = section == currentSection;
                    final count = widget.fullAdhkarList.where((z) => z.section == section).length;
                    final completed = widget.fullAdhkarList
                        .asMap()
                        .entries
                        .where((e) => e.value.section == section && _repeats[e.key] >= e.value.repeat)
                        .length;

                    return InkWell(
                      onTap: () => _jumpToSection(section),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.07)
                              : null,
                          border: Border(
                            bottom: BorderSide(
                              color: isDark ? AppColors.darkBorder : AppColors.border.withValues(alpha: 0.6),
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
                                  : (isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant),
                              borderColor: goldAccent.withValues(alpha: 0.5),
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isActive
                                      ? Colors.white
                                      : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                section,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                                  color: isActive
                                      ? (isDark ? AppColors.darkGold : AppColors.primary)
                                      : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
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
                                    : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 4),
                            completed == count
                                ? const Icon(Icons.check_circle_rounded, size: 16, color: AppColors.success)
                                : Icon(
                                    Icons.chevron_left_rounded,
                                    size: 18,
                                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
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

  int get _currentSectionIndex {
    final section = widget.fullAdhkarList[currentIndex].section;
    return _sections.indexOf(section);
  }

  int get _posInSection {
    final section = widget.fullAdhkarList[currentIndex].section;
    int pos = 0;
    for (int i = 0; i <= currentIndex; i++) {
      if (widget.fullAdhkarList[i].section == section) pos++;
    }
    return pos;
  }

  int get _sectionTotal {
    final section = widget.fullAdhkarList[currentIndex].section;
    return widget.fullAdhkarList.where((z) => z.section == section).length;
  }

  @override
  Widget build(BuildContext context) {
    final zekr = widget.fullAdhkarList[currentIndex];
    final currentDone = currentRepeat >= zekr.repeat;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.gold;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: _meta.displayTitle,
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.xmark,
                size: 20,
                color: isDark ? AppColors.darkGold : AppColors.primary,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_sections.length > 1)
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: _showSectionsSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: goldAccent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            zekr.section,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            CupertinoIcons.chevron_down,
                            size: 12,
                            color: goldAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_storageService != null)
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      await _storageService!.toggleFavorite(_meta.typeKey, zekr.id);
                      appDataRefreshNotifier.value++;
                      _updateFavoriteStatus();
                    },
                    child: Icon(
                      _isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                      color: _isFav
                          ? AppColors.terracotta
                          : (isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary),
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: true,
            child: Column(
              children: [
          /// ── Compact info bar ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                if (_sections.length > 1)
                  Expanded(child: _buildSectionDots(isDark))
                else
                  const Spacer(),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    '$_posInSection / $_sectionTotal',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkGold : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${currentIndex + 1}/${widget.fullAdhkarList.length}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          /// ── Segmented Progress bar ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: _buildSegmentedProgressBar(isDark),
            ),
          ),

          /// ── Non-blocking top notice pill ──
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _sectionToastText != null
                ? Padding(
                    key: ValueKey(_sectionToastText),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: goldAccent.withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, color: AppColors.goldLight, size: 15),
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
          ),

          /// ── Free-swiping PageView Manuscript Card ──
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.fullAdhkarList.length,
              physics: const BouncingScrollPhysics(),
              onPageChanged: _onPageChanged,
              itemBuilder: (context, pageIndex) {
                final pageZekr = widget.fullAdhkarList[pageIndex];
                final zekrRepeat = _repeats[pageIndex];
                final zekrDone = zekrRepeat >= pageZekr.repeat;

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
                                      /// Font size -/+ controls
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

                                      /// Yemeni Circular Counter Medallion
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
                                                  : AppColors.accent.withValues(alpha: 0.16),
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

                                      /// Copy & Reset controls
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
                                                horizontal: 18, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: AppColors.success.withValues(alpha: 0.16),
                                              borderRadius: BorderRadius.circular(24),
                                              border: Border.all(
                                                color: AppColors.success.withValues(alpha: 0.55),
                                                width: 1.1,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.check_circle_rounded,
                                                    size: 18, color: AppColors.success),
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
                                                horizontal: 16, vertical: 8),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: isDark
                                                    ? [
                                                        AppColors.primary.withValues(alpha: 0.34),
                                                        goldAccent.withValues(alpha: 0.18),
                                                      ]
                                                    : [
                                                        AppColors.primary.withValues(alpha: 0.12),
                                                        goldAccent.withValues(alpha: 0.14),
                                                      ],
                                              ),
                                              borderRadius: BorderRadius.circular(24),
                                              border: Border.all(
                                                color: isDark
                                                    ? goldAccent.withValues(alpha: 0.55)
                                                    : AppColors.primary.withValues(alpha: 0.42),
                                                width: 1.2,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppColors.primary.withValues(
                                                      alpha: isDark ? 0.18 : 0.08),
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
                                                    color: isDark ? goldAccent : AppColors.primary,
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
                                                        horizontal: 10, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: isDark
                                                          ? goldAccent
                                                          : AppColors.primary,
                                                      borderRadius: BorderRadius.circular(14),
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
              },
            ),
          ),

          /// ── Bottom Navigation Bar ──
          SafeArea(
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
                        onTap: currentIndex == widget.fullAdhkarList.length - 1 && currentDone
                            ? _finishAll
                            : _goNext,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: currentDone
                                  ? goldAccent.withValues(alpha: 0.5)
                                  : (isDark ? AppColors.darkBorder : AppColors.border),
                            ),
                            boxShadow: currentDone
                                ? [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(alpha: 0.25),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              currentIndex == widget.fullAdhkarList.length - 1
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
                    enabled: currentIndex < widget.fullAdhkarList.length - 1,
                    onTap: _goNext,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
          ),
        ],
      ),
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
                        : (isDark ? AppColors.darkBorder : AppColors.surfaceVariant),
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
      final sectionZekrs = widget.fullAdhkarList.where((z) => z.section == section).toList();
      final count = sectionZekrs.length;
      if (count == 0) continue;
      final weight = count / total;

      final firstIndex = widget.fullAdhkarList.indexWhere((z) => z.section == section);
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
                    final activeColor = val == 1.0 ? goldAccent : AppColors.primary;
                    return LinearProgressIndicator(
                      value: val,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(3),
                      color: activeColor,
                      backgroundColor: isDark ? AppColors.darkBorder : AppColors.surfaceVariant,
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
              : (isDark ? AppColors.darkBackground : AppColors.surfaceVariant.withValues(alpha: 0.5)),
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
