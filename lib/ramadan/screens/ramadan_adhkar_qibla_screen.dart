import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../screens/qibla_compass_screen.dart';
import '../../theme/app_colors.dart';
import '../../utils/arabic_utils.dart';
import '../../widgets/ios_components.dart';
import '../data/ramadan_content_data.dart';
import '../services/ramadan_database.dart';
import '../services/ramadan_share_service.dart';

class RamadanAdhkarQiblaScreen extends StatefulWidget {
  final int initialTab;
  const RamadanAdhkarQiblaScreen({super.key, this.initialTab = 0});

  @override
  State<RamadanAdhkarQiblaScreen> createState() => _RamadanAdhkarQiblaScreenState();
}

class _RamadanAdhkarQiblaScreenState extends State<RamadanAdhkarQiblaScreen> {
  String _selectedCat = 'all';
  String _query = '';
  Set<String> _favIds = {};
  final Map<String, int> _counters = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await RamadanDatabase.getInstance();
    final favRaw = await db.getSettingValue('ramadan_dua_favs');
    if (!mounted) return;
    setState(() {
      _favIds = (favRaw == null || favRaw.isEmpty) ? {} : favRaw.split(',').toSet();
    });
  }

  Future<void> _toggleFav(String id) async {
    setState(() {
      if (_favIds.contains(id)) {
        _favIds.remove(id);
      } else {
        _favIds.add(id);
      }
    });
    final db = await RamadanDatabase.getInstance();
    await db.setSettingValue('ramadan_dua_favs', _favIds.join(','));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'أدعية رمضان المأثورة',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 22,
              ),
            ),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () {
                Navigator.of(context, rootNavigator: true).push(
                  CupertinoPageRoute(builder: (_) => const QiblaCompassScreen()),
                );
              },
              child: Icon(
                CupertinoIcons.compass_fill,
                color: isDark ? AppColors.darkGold : AppColors.primary,
                size: 20,
              ),
            ),
          ),
          _buildDuasTab(isDark, goldAccent),
        ],
      ),
    );
  }

  Widget _buildDuasTab(bool isDark, Color goldAccent) {
    const cats = {
      'all': 'الكل',
      'iftar': 'الإفطار',
      'suhoor': 'السحور',
      'qiyam': 'القيام والوتر',
      'laylat_qadr': 'ليلة القدر',
      'last_ten': 'العشر الأواخر',
      'general': 'جوامع الدعاء',
      'fav': 'المفضلة',
    };

    final normQ = normalizeArabic(_query);
    final list = RamadanContentData.ramadanDuas.where((d) {
      if (_selectedCat == 'fav' && !_favIds.contains(d.id)) return false;
      if (_selectedCat == 'last_ten') {
        if (d.category != 'last_ten' && d.category != 'laylat_qadr') return false;
      } else if (_selectedCat != 'all' &&
          _selectedCat != 'fav' &&
          d.category != _selectedCat) {
        return false;
      }
      if (normQ.isNotEmpty) {
        return normalizeArabic(d.title).contains(normQ) ||
            normalizeArabic(d.text).contains(normQ);
      }
      return true;
    }).toList();

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.paddingOf(context).bottom + 92),
      sliver: SliverList(
        delegate: SliverChildListDelegate([
          TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'ابحث في أدعية رمضان...',
            prefixIcon: const Icon(CupertinoIcons.search, size: 18),
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.border,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: cats.entries.map((e) {
              final sel = _selectedCat == e.key;
              return GestureDetector(
                onTap: () => setState(() => _selectedCat = e.key),
                child: Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                  decoration: BoxDecoration(
                    color: sel ? AppColors.primary : Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: sel ? goldAccent : (isDark ? AppColors.darkBorder : AppColors.border),
                    ),
                  ),
                  child: Text(
                    e.value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: sel ? FontWeight.bold : FontWeight.w500,
                      color: sel
                          ? Colors.white
                          : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        ...list.map((d) {
          final isFav = _favIds.contains(d.id);
          final count = _counters[d.id] ?? 0;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.border,
                width: 0.7,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        d.title,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkGold : AppColors.primary,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _toggleFav(d.id),
                      icon: Icon(
                        isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                        size: 19,
                        color: isFav ? AppColors.heritageBrown : Colors.grey,
                      ),
                    ),
                    Builder(
                      builder: (btnCtx) => IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          RamadanShareService.shareText(
                            '${d.title}\n\n${d.text}\n\n[${d.source} — ${d.grade}]',
                            context: btnCtx,
                          );
                        },
                        icon: const Icon(CupertinoIcons.share, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  d.text,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.75),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${d.source} • ${d.grade}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: goldAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _counters[d.id] = count + 1);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'التكرار: $count',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkGold : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (d.note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    d.note!,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
        ],
      ),
      ),
    );
  }
}
