import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/duas_virtues_models.dart';
import '../ramadan/services/ramadan_share_service.dart';
import '../services/duas_virtues_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';

/// موسوعة الفضائل والأحاديث النبوية — ٩٧٢ حديثاً من الصحيحين والأربعين النووية والقدسية (offline, Unlicense).
class VirtuesHadithsScreen extends StatefulWidget {
  const VirtuesHadithsScreen({super.key});

  @override
  State<VirtuesHadithsScreen> createState() => _VirtuesHadithsScreenState();
}

class _VirtuesHadithsScreenState extends State<VirtuesHadithsScreen> {
  VirtuesData? _data;
  String _query = '';
  bool _onlyFavs = false;
  Set<String> _favs = {};
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        DuasVirtuesService.loadVirtues(),
        DuasVirtuesService.loadFavorites(DuasVirtuesService.virtuesFavPrefKey),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as VirtuesData;
        _favs = results[1] as Set<String>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggleFav(String key) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      DuasVirtuesService.virtuesFavPrefKey,
      _favs,
      key,
    );
    if (mounted) setState(() => _favs = next);
  }

  Future<void> _openCollection(VirtueCollection col) async {
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => VirtueCollectionScreen(
          collection: col,
          initialFavs: _favs,
          onFavsChanged: (next) {
            if (mounted) setState(() => _favs = next);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final data = _data;
    final showItems = _query.trim().isNotEmpty || _onlyFavs;
    final matched = data == null || !showItems
        ? const <({VirtueCollection collection, VirtueHadithItem item})>[]
        : DuasVirtuesService.searchVirtues(
            data.collections,
            _query,
            onlyFavorites: _onlyFavs,
            favKeys: _favs,
          );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'الفضائل والأحاديث',
            leading: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.pop(context),
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: primary,
                size: 22,
              ),
            ),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => setState(() => _onlyFavs = !_onlyFavs),
              child: Icon(
                _onlyFavs ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                color: _onlyFavs ? AppColors.heritageBrown : primary,
                size: 21,
              ),
            ),
          ),
          if (_error != null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('تعذر تحميل موسوعة الأحاديث')),
            )
          else if (data == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CupertinoActivityIndicator()),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث في نص الحديث أو المصدر أو الرقم...',
                        prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.border,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${data.collections.length} كتب وأبواب موثّقة • ${data.totalHadiths} حديثاً (تعمل بدون إنترنت)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              sliver: showItems
                  ? (matched.isEmpty
                      ? SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(36),
                            child: Center(
                              child: Text(
                                _onlyFavs
                                    ? 'لم تضف أي حديث إلى المفضلة بعد'
                                    : 'لا توجد أحاديث مطابقة',
                              ),
                            ),
                          ),
                        )
                      : SliverList.builder(
                          itemCount: matched.length,
                          itemBuilder: (_, i) {
                            final pair = matched[i];
                            final key = pair.item.favKey(pair.collection.id);
                            return _HadithCard(
                              collectionTitle: pair.collection.title,
                              item: pair.item,
                              isFav: _favs.contains(key),
                              onFav: () => _toggleFav(key),
                            );
                          },
                        ))
                  : SliverList.builder(
                      itemCount: data.collections.length,
                      itemBuilder: (_, i) => _CollectionCard(
                        collection: data.collections[i],
                        index: i,
                        onTap: () => _openCollection(data.collections[i]),
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  final VirtueCollection collection;
  final int index;
  final VoidCallback onTap;

  const _CollectionCard({
    required this.collection,
    required this.index,
    required this.onTap,
  });

  static const _icons = [
    CupertinoIcons.book_solid,
    CupertinoIcons.sparkles,
    CupertinoIcons.hand_raised_fill,
    CupertinoIcons.heart_circle_fill,
    CupertinoIcons.book_circle_fill,
    CupertinoIcons.moon_stars_fill,
    CupertinoIcons.leaf_arrow_circlepath,
    CupertinoIcons.person_2_fill,
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final icon = _icons[index % _icons.length];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.8,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      collection.title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      collection.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${collection.items.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VirtueCollectionScreen extends StatefulWidget {
  final VirtueCollection collection;
  final Set<String> initialFavs;
  final ValueChanged<Set<String>>? onFavsChanged;

  const VirtueCollectionScreen({
    super.key,
    required this.collection,
    this.initialFavs = const {},
    this.onFavsChanged,
  });

  @override
  State<VirtueCollectionScreen> createState() => _VirtueCollectionScreenState();
}

class _VirtueCollectionScreenState extends State<VirtueCollectionScreen> {
  String _query = '';
  late Set<String> _favs = Set<String>.from(widget.initialFavs);

  Future<void> _toggleFav(String key) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      DuasVirtuesService.virtuesFavPrefKey,
      _favs,
      key,
    );
    if (!mounted) return;
    setState(() => _favs = next);
    widget.onFavsChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final filtered = DuasVirtuesService.searchVirtues(
      [widget.collection],
      _query,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          widget.collection.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث داخل هذا الكتاب أو برقم الحديث...',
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
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final item = filtered[i].item;
                final key = item.favKey(widget.collection.id);
                return _HadithCard(
                  collectionTitle: null,
                  item: item,
                  isFav: _favs.contains(key),
                  onFav: () => _toggleFav(key),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HadithCard extends StatelessWidget {
  final String? collectionTitle;
  final VirtueHadithItem item;
  final bool isFav;
  final VoidCallback onFav;

  const _HadithCard({
    required this.collectionTitle,
    required this.item,
    required this.isFav,
    required this.onFav,
  });

  String _shareText() =>
      '${collectionTitle != null ? '$collectionTitle\n\n' : ''}${item.text}\n\n[${item.source}${item.grade.isNotEmpty ? ' • ${item.grade}' : ''}]';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final isSahih = item.grade.contains('صحيح');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'حديث ${item.number}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                    ),
                    if (item.grade.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (isSahih ? AppColors.success : gold)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.grade,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: isSahih ? AppColors.success : gold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onFav,
                icon: Icon(
                  isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  size: 19,
                  color: isFav ? AppColors.heritageBrown : Colors.grey,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _shareText()));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ الحديث')),
                  );
                },
                icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
              ),
              Builder(
                builder: (btnCtx) => IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => RamadanShareService.shareText(
                    _shareText(),
                    context: btnCtx,
                  ),
                  icon: const Icon(CupertinoIcons.share, size: 17),
                ),
              ),
            ],
          ),
          if (collectionTitle != null) ...[
            const SizedBox(height: 6),
            Text(
              collectionTitle!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: gold,
              ),
            ),
          ],
          const SizedBox(height: 8),
          SelectableText(
            item.text,
            style: const TextStyle(
              fontSize: 15.5,
              height: 1.9,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.source,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: gold,
            ),
          ),
        ],
      ),
    );
  }
}
