import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/zekr_model.dart';
import '../data/morning_adhkar.dart';
import '../data/evening_adhkar.dart';
import '../data/sleep_adhkar.dart';
import '../data/wakeup_adhkar.dart';
import '../data/prayer_adhkar.dart';
import '../data/post_prayer_adhkar.dart';
import '../data/tasbeeh_adhkar.dart';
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
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/ios_components.dart';
import '../widgets/ios_glass_tab_bar.dart';
import '../widgets/yemeni_ornaments.dart';
import '../main.dart';
import 'zekr_details_screen.dart';

final Map<String, List<ZekrModel>> _typeToList = {
  'morning':          morningAdhkar,
  'evening':          eveningAdhkar,
  'sleep':            sleepAdhkar,
  'wakeup':           wakeupAdhkar,
  'prayer':           prayerAdhkar,
  'post_prayer':      postPrayerAdhkar,
  'tasbeeh':          tasbeehAdhkar,
  'prophet':          prophetAdhkar,
  'jawame':           jawameAdhkar,
  'quran':            quranAdhkar,
  'prophets_quran':   prophetsQuranAdhkar,
  'misc':             miscAdhkar,
  'athan':            athanAdhkar,
  'mosque':           mosqueAdhkar,
  'wudu':             wuduAdhkar,
  'house':            houseAdhkar,
  'toilet':           toiletAdhkar,
  'food_drink':       foodDrinkAdhkar,
  'hajj_umrah':       hajjUmrahAdhkar,
  'quran_completion': quranCompletionAdhkar,
  'virtues':          prayerVirtuesAdhkar,
  'dhikr_virtues':    dhikrVirtuesAdhkar,
  'surah_virtues':    surahVirtuesAdhkar,
  'quran_virtues':    quranVirtuesAdhkar,
  'deceased':         deceasedAdhkar,
  'ruqyah':           ruqyahAdhkar,
};

const Map<String, String> _typeToLabel = {
  'morning':          'أذكار الصباح',
  'evening':          'أذكار المساء',
  'sleep':            'أذكار النوم',
  'wakeup':           'أذكار الاستيقاظ',
  'prayer':           'أذكار الصلاة',
  'post_prayer':      'أذكار بعد الصلاة',
  'tasbeeh':          'أذكار وتسابيح',
  'prophet':          'أدعية النبي ﷺ',
  'jawame':           'جوامع الدعاء',
  'quran':            'الأدعية القرآنية',
  'prophets_quran':   'أدعية الأنبياء',
  'misc':             'أذكار متفرقة',
  'athan':            'أذكار سماع الأذان',
  'mosque':           'أذكار المسجد',
  'wudu':             'أذكار الوضوء',
  'house':            'أذكار دخول وخروج المنزل',
  'toilet':           'الذكر عند الخلاء',
  'food_drink':       'الذكر عند الطعام والشراب',
  'hajj_umrah':       'أذكار الحج والعمرة',
  'quran_completion': 'دعاء ختم القرآن الكريم',
  'virtues':          'فضل الدعاء',
  'dhikr_virtues':    'فضل الذكر',
  'surah_virtues':    'فضائل السور',
  'quran_virtues':    'فضائل القرآن',
  'deceased':         'أدعية للميّت',
  'ruqyah':           'الرّقية الشرعية',
};

final Map<String, Color> _typeToColor = {
  'morning':          AppColors.accent,
  'evening':          AppColors.evening,
  'sleep':            const Color(0xFF5A4E8C),
  'wakeup':           AppColors.heritageBrown,
  'prayer':           AppColors.primary,
  'post_prayer':      AppColors.secondary,
  'tasbeeh':          AppColors.secondary,
  'prophet':          AppColors.heritageBrown,
  'jawame':           AppColors.primary,
  'quran':            AppColors.secondary,
  'prophets_quran':   AppColors.evening,
  'misc':             const Color(0xFF5A4E8C),
  'athan':            AppColors.accent,
  'mosque':           AppColors.primary,
  'wudu':             const Color(0xFF286B8C),
  'house':            AppColors.secondary,
  'toilet':           const Color(0xFF286B8C),
  'food_drink':       AppColors.heritageBrown,
  'hajj_umrah':       AppColors.primary,
  'quran_completion': AppColors.secondary,
  'virtues':          AppColors.heritageBrown,
  'dhikr_virtues':    AppColors.accent,
  'surah_virtues':    AppColors.secondary,
  'quran_virtues':    AppColors.primary,
  'deceased':         AppColors.heritageBrown,
  'ruqyah':           AppColors.primary,
};

class FavoritesScreen extends StatefulWidget {
  final VoidCallback? onBrowseHome;

  const FavoritesScreen({super.key, this.onBrowseHome});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  StorageService? _storageService;
  List<ZekrModel> _favoriteAdhkar = [];
  List<String> _favoriteTypes = [];
  String _selectedFilter = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    appDataRefreshNotifier.addListener(_onRefreshSignal);
    _loadFavorites();
  }

  @override
  void dispose() {
    appDataRefreshNotifier.removeListener(_onRefreshSignal);
    super.dispose();
  }

  void _onRefreshSignal() {
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    _storageService ??= await StorageService.getInstance();
    final keys = _storageService!.getFavoritesKeys();
    final List<ZekrModel> list = [];
    final List<String> types = [];

    for (final key in keys) {
      final lastUnderscore = key.lastIndexOf('_');
      if (lastUnderscore != -1) {
        final type = key.substring(0, lastUnderscore);
        final idStr = key.substring(lastUnderscore + 1);
        final id = int.tryParse(idStr);
        if (id != null) {
          final adhkarList = _typeToList[type];
          if (adhkarList != null) {
            final zekr = adhkarList.firstWhere(
              (element) => element.id == id,
              orElse: () => const ZekrModel(id: 0, text: '', repeat: 0, section: ''),
            );
            if (zekr.id != 0) {
              list.add(zekr);
              types.add(type);
            }
          }
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _favoriteAdhkar = list;
      _favoriteTypes = types;
      if (_selectedFilter != 'all' && !types.contains(_selectedFilter)) {
        _selectedFilter = 'all';
      }
      _isLoading = false;
    });
  }

  Future<void> _removeFavorite(String type, int id) async {
    await _storageService?.toggleFavorite(type, id);
    await _loadFavorites();
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('تمت إزالة الذكر من المفضلة'),
        backgroundColor: AppColors.primaryDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        action: SnackBarAction(
          label: 'تراجع',
          textColor: AppColors.goldLight,
          onPressed: () async {
            await _storageService?.toggleFavorite(type, id);
            await _loadFavorites();
          },
        ),
      ),
    );
  }

  void _copyZekr(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('تم نسخ الذكر بنجاح'),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _openFavorite(String type, ZekrModel zekr) {
    final listToPass = _typeToList[type] ?? tasbeehAdhkar;
    final foundIdx = listToPass.indexWhere((el) => el.id == zekr.id);
    final safeIdx = foundIdx < 0 ? 0 : foundIdx;
    Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => ZekrDetailsScreen(
          fullAdhkarList: listToPass,
          initialIndex: safeIdx,
        ),
      ),
    ).then((_) => _loadFavorites());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final distinctTypes = _favoriteTypes.toSet().toList();

    final filteredIndices = <int>[];
    for (int i = 0; i < _favoriteAdhkar.length; i++) {
      if (_selectedFilter == 'all' || _favoriteTypes[i] == _selectedFilter) {
        filteredIndices.add(i);
      }
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'الأذكار المفضلة',
            leading: Navigator.canPop(context)
                ? CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.pop(context),
                    child: Icon(
                      CupertinoIcons.chevron_forward,
                      color: isDark ? AppColors.darkGold : AppColors.primary,
                      size: 22,
                    ),
                  )
                : null,
          ),
          if (_isLoading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_favoriteAdhkar.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(isDark, goldAccent),
            )
          else ...[
            if (distinctTypes.length > 1)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      children: [
                        _FilterChipPill(
                          label: 'الكل (${_favoriteAdhkar.length})',
                          selected: _selectedFilter == 'all',
                          onTap: () => setState(() => _selectedFilter = 'all'),
                        ),
                        ...distinctTypes.map((type) => _FilterChipPill(
                              label: _typeToLabel[type] ?? type,
                              selected: _selectedFilter == type,
                              onTap: () => setState(() => _selectedFilter = type),
                            )),
                      ],
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                18,
                10,
                18,
                iosTabBarBottomInset(context),
              ),
              sliver: SliverList.builder(
                itemCount: filteredIndices.length,
                itemBuilder: (context, idx) {
                  final realIndex = filteredIndices[idx];
                  final zekr = _favoriteAdhkar[realIndex];
                  final type = _favoriteTypes[realIndex];
                  final badgeColor = _typeToColor[type] ?? AppColors.primary;
                  final badgeText = _typeToLabel[type] ?? 'أذكار وتسابيح';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                        width: 0.7,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        onTap: () => _openFavorite(type, zekr),
                        borderRadius: BorderRadius.circular(18),
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      badgeText,
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _copyZekr(zekr.text),
                                    icon: Icon(
                                      CupertinoIcons.doc_on_doc,
                                      size: 17,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                    ),
                                    tooltip: 'نسخ',
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _removeFavorite(type, zekr.id),
                                    icon: const Icon(
                                      CupertinoIcons.heart_fill,
                                      color: AppColors.heritageBrown,
                                      size: 20,
                                    ),
                                    tooltip: 'إزالة من المفضلة',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                zekr.text,
                                style: AppTextStyles.bodyMedium.copyWith(
                                  fontSize: 15,
                                  height: 1.75,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: goldAccent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'التكرار: ${zekr.repeat}',
                                      style: TextStyle(
                                        color: isDark
                                            ? AppColors.darkGold
                                            : AppColors.heritageBrown,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Text(
                                        'قراءة الذكر',
                                        style: TextStyle(
                                          color: isDark
                                              ? AppColors.darkGold
                                              : AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        CupertinoIcons.chevron_back,
                                        size: 13,
                                        color: isDark
                                            ? AppColors.darkGold
                                            : AppColors.primary,
                                      ),
                                    ],
                                  ),
                                ],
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
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, Color goldAccent) {
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(36, 20, 36, iosTabBarBottomInset(context)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            YemeniStarBadge(
              size: 92,
              fillColor: goldAccent.withValues(alpha: 0.12),
              borderColor: goldAccent.withValues(alpha: 0.55),
              child: Icon(
                CupertinoIcons.heart,
                size: 38,
                color: goldAccent,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'لا توجد أذكار مفضلة حالياً',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'أضف أذكارك القريبة إلى قلبك بالنقر على أيقونة القلب أثناء القراءة للوصول السريع إليها.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                fontSize: 13.5,
                height: 1.6,
              ),
            ),
            if (widget.onBrowseHome != null) ...[
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: widget.onBrowseHome,
                icon: const Icon(CupertinoIcons.book_fill, size: 18),
                label: const Text('تصفح الأذكار'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(190, 48),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? goldAccent.withValues(alpha: 0.6)
                : (isDark ? AppColors.darkBorder : AppColors.border),
            width: 0.7,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              color: selected
                  ? Colors.white
                  : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
