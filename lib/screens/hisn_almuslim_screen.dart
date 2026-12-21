import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/duas_virtues_models.dart';
import '../ramadan/services/ramadan_share_service.dart';
import '../services/duas_virtues_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';

/// حصن المسلم — ١٣٣ باباً و٣٠٢ ذكراً ودعاءً بالتكرار والتخريج (offline, MIT).
class HisnAlmuslimScreen extends StatefulWidget {
  const HisnAlmuslimScreen({super.key});

  @override
  State<HisnAlmuslimScreen> createState() => _HisnAlmuslimScreenState();
}

class _HisnAlmuslimScreenState extends State<HisnAlmuslimScreen> {
  HisnData? _data;
  String _query = '';
  String _category = 'all';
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
        DuasVirtuesService.loadHisn(),
        DuasVirtuesService.loadFavorites(DuasVirtuesService.hisnFavPrefKey),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as HisnData;
        _favs = results[1] as Set<String>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggleFav(String key) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      DuasVirtuesService.hisnFavPrefKey,
      _favs,
      key,
    );
    if (mounted) setState(() => _favs = next);
  }

  Future<void> _openChapter(HisnData data, HisnChapter chapter) async {
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => HisnChapterDetailScreen(
          data: data,
          chapter: chapter,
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
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final data = _data;

    final showSearchItems = _query.trim().isNotEmpty || _category == 'fav';
    final matchedItems = data == null || !showSearchItems
        ? const <({HisnChapter chapter, HisnDuaItem item})>[]
        : DuasVirtuesService.searchHisnItems(
            data.chapters,
            _query,
            category: _category,
            favKeys: _favs,
          );
    final chapters = data == null
        ? const <HisnChapter>[]
        : data.chapters
            .where((c) => _category == 'all' || c.category == _category)
            .toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'حصن المسلم',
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
              onPressed: () => setState(
                () => _category = _category == 'fav' ? 'all' : 'fav',
              ),
              child: Icon(
                _category == 'fav'
                    ? CupertinoIcons.heart_fill
                    : CupertinoIcons.heart,
                color: _category == 'fav' ? AppColors.heritageBrown : primary,
                size: 21,
              ),
            ),
          ),
          if (_error != null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('تعذر تحميل بيانات حصن المسلم')),
            )
          else if (data == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CupertinoActivityIndicator()),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث في الأبواب أو نص الدعاء أو التخريج...',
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
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: DuasVirtuesService.hisnCategoryLabels.entries
                            .map((e) {
                          final sel = _category == e.key;
                          final label = e.key == 'fav'
                              ? '${e.value} (${_favs.length})'
                              : e.value;
                          return GestureDetector(
                            onTap: () => setState(() => _category = e.key),
                            child: Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: sel
                                    ? AppColors.primary
                                    : Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: sel
                                      ? gold
                                      : (isDark
                                          ? AppColors.darkBorder
                                          : AppColors.border),
                                ),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight:
                                      sel ? FontWeight.bold : FontWeight.w500,
                                  color: sel
                                      ? Colors.white
                                      : (isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.textPrimary),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${data.chapters.length} باباً • ${data.totalItems} ذكراً ودعاءً — المصدر: ${data.source}',
                      style: TextStyle(
                        fontSize: 11,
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
                2,
                16,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              sliver: showSearchItems
                  ? (matchedItems.isEmpty
                      ? SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(36),
                            child: Center(
                              child: Text(
                                _category == 'fav'
                                    ? 'لم تضف أي دعاء إلى المفضلة بعد'
                                    : 'لا توجد نتائج مطابقة',
                              ),
                            ),
                          ),
                        )
                      : SliverList.builder(
                          itemCount: matchedItems.length,
                          itemBuilder: (_, i) {
                            final pair = matchedItems[i];
                            final key = pair.item.favKey(pair.chapter.id);
                            return _HisnItemCard(
                              chapterTitle: pair.chapter.title,
                              item: pair.item,
                              sourceLabel: data.source,
                              isFav: _favs.contains(key),
                              onFav: () => _toggleFav(key),
                            );
                          },
                        ))
                  : SliverList.builder(
                      itemCount: chapters.length,
                      itemBuilder: (_, i) {
                        final ch = chapters[i];
                        return _ChapterTile(
                          chapter: ch,
                          onTap: () => _openChapter(data, ch),
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChapterTile extends StatelessWidget {
  final HisnChapter chapter;
  final VoidCallback onTap;

  const _ChapterTile({required this.chapter, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
          width: 0.75,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${chapter.id}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: gold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  chapter.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${chapter.items.length}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkGold : AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                CupertinoIcons.chevron_back,
                size: 16,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HisnChapterDetailScreen extends StatefulWidget {
  final HisnData data;
  final HisnChapter chapter;
  final Set<String> initialFavs;
  final ValueChanged<Set<String>>? onFavsChanged;

  const HisnChapterDetailScreen({
    super.key,
    required this.data,
    required this.chapter,
    this.initialFavs = const {},
    this.onFavsChanged,
  });

  @override
  State<HisnChapterDetailScreen> createState() =>
      _HisnChapterDetailScreenState();
}

class _HisnChapterDetailScreenState extends State<HisnChapterDetailScreen> {
  late Set<String> _favs = Set<String>.from(widget.initialFavs);

  Future<void> _toggleFav(String key) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      DuasVirtuesService.hisnFavPrefKey,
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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          widget.chapter.title,
          maxLines: 2,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
      ),
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        itemCount: widget.chapter.items.length,
        itemBuilder: (_, i) {
          final item = widget.chapter.items[i];
          final key = item.favKey(widget.chapter.id);
          return _HisnItemCard(
            chapterTitle: null,
            item: item,
            sourceLabel: widget.data.source,
            isFav: _favs.contains(key),
            onFav: () => _toggleFav(key),
          );
        },
      ),
    );
  }
}

class _HisnItemCard extends StatefulWidget {
  final String? chapterTitle;
  final HisnDuaItem item;
  final String sourceLabel;
  final bool isFav;
  final VoidCallback onFav;

  const _HisnItemCard({
    required this.chapterTitle,
    required this.item,
    required this.sourceLabel,
    required this.isFav,
    required this.onFav,
  });

  @override
  State<_HisnItemCard> createState() => _HisnItemCardState();
}

class _HisnItemCardState extends State<_HisnItemCard> {
  int _done = 0;

  void _increment() {
    if (_done >= widget.item.count) {
      HapticFeedback.selectionClick();
      setState(() => _done = 0);
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _done += 1);
  }

  String _shareText() {
    final b = StringBuffer();
    if (widget.chapterTitle != null) {
      b
        ..writeln(widget.chapterTitle)
        ..writeln();
    }
    b.writeln(widget.item.text);
    if (widget.item.reference.isNotEmpty) {
      b
        ..writeln()
        ..writeln('[${widget.item.reference}]');
    }
    b.write('المصدر: ${widget.sourceLabel}');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final completed = _done >= widget.item.count;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: completed
              ? AppColors.success.withValues(alpha: 0.7)
              : (isDark ? AppColors.darkBorder : AppColors.border),
          width: completed ? 1.2 : 0.75,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: widget.chapterTitle != null
                    ? Text(
                        widget.chapterTitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      )
                    : Text(
                        'ذكر ${widget.item.index}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: gold,
                        ),
                      ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: widget.onFav,
                icon: Icon(
                  widget.isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                  size: 19,
                  color: widget.isFav ? AppColors.heritageBrown : Colors.grey,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _shareText()));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ الذكر')),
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
          const SizedBox(height: 6),
          SelectableText(
            widget.item.text,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              height: 1.9,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (widget.item.reference.isNotEmpty)
                Expanded(
                  child: Text(
                    widget.item.reference,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _increment,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: completed
                        ? AppColors.success
                        : AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: completed
                          ? AppColors.success
                          : AppColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (completed)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(
                            CupertinoIcons.checkmark_alt,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      Text(
                        completed
                            ? 'اكتمل (${widget.item.count})'
                            : 'التكرار: $_done / ${widget.item.count}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: completed ? Colors.white : primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
