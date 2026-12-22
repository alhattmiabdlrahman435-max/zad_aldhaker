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

part 'zekr_details_sections_part.dart';
part 'zekr_details_card_part.dart';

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
                      await _storageService!.toggleFavorite(
                        _meta.typeKey,
                        zekr.id,
                      );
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
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      if (_sections.length > 1)
                        Expanded(child: _buildSectionDots(isDark))
                      else
                        const Spacer(),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary
                              .withValues(alpha: isDark ? 0.22 : 0.10),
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
                            color: isDark
                                ? AppColors.darkGold
                                : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '${currentIndex + 1}/${widget.fullAdhkarList.length}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(children: _buildSegmentedProgressBar(isDark)),
                ),
                _buildSectionToast(goldAccent),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: widget.fullAdhkarList.length,
                    physics: const BouncingScrollPhysics(),
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, pageIndex) {
                      final pageZekr = widget.fullAdhkarList[pageIndex];
                      final zekrRepeat = _repeats[pageIndex];
                      return _buildZekrPageCard(
                        context: context,
                        pageZekr: pageZekr,
                        zekrRepeat: zekrRepeat,
                        zekrDone: zekrRepeat >= pageZekr.repeat,
                        isDark: isDark,
                        goldAccent: goldAccent,
                      );
                    },
                  ),
                ),
                _buildBottomNavBar(
                  currentDone: currentDone,
                  isDark: isDark,
                  goldAccent: goldAccent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
