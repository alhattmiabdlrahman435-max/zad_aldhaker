import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/asma_husna_models.dart';
import '../ramadan/services/ramadan_share_service.dart';
import '../services/asma_husna_service.dart';
import '../services/duas_virtues_service.dart';
import '../theme/app_colors.dart';
import '../widgets/ios_components.dart';

/// أسماء الله الحسنى — الأسماء التسعة والتسعون بمعانيها وأدلتها وشرحها (offline).
class AsmaHusnaScreen extends StatefulWidget {
  const AsmaHusnaScreen({super.key});

  @override
  State<AsmaHusnaScreen> createState() => _AsmaHusnaScreenState();
}

class _AsmaHusnaScreenState extends State<AsmaHusnaScreen> {
  AsmaHusnaData? _data;
  String _query = '';
  bool _onlyFavs = false;
  Set<String> _favIds = {};
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        AsmaHusnaService.load(),
        DuasVirtuesService.loadFavorites(DuasVirtuesService.asmaFavPrefKey),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as AsmaHusnaData;
        _favIds = results[1] as Set<String>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggleFav(int number) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      DuasVirtuesService.asmaFavPrefKey,
      _favIds,
      '$number',
    );
    if (mounted) setState(() => _favIds = next);
  }

  Future<void> _open(AsmaHusnaData data, AsmaHusnaName n) async {
    await Navigator.of(context, rootNavigator: true).push(
      CupertinoPageRoute(
        builder: (_) => AsmaHusnaDetailScreen(
          data: data,
          initial: n,
          initialFavs: _favIds,
          onFavsChanged: (next) {
            if (mounted) setState(() => _favIds = next);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final data = _data;
    final filtered = data == null
        ? const <AsmaHusnaName>[]
        : AsmaHusnaService.search(data.names, _query)
            .where((n) => !_onlyFavs || _favIds.contains('${n.number}'))
            .toList();
    final today = data == null
        ? null
        : AsmaHusnaService.nameOfDay(data.names, DateTime.now());

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SanaaCupertinoSliverNavBar(
            title: 'أسماء الله الحسنى',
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
              onPressed: () => setState(() => _onlyFavs = !_onlyFavs),
              child: Icon(
                _onlyFavs ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                color: _onlyFavs
                    ? AppColors.heritageBrown
                    : (isDark ? AppColors.darkGold : AppColors.primary),
                size: 21,
              ),
            ),
          ),
          if (_error != null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('تعذر تحميل بيانات الأسماء الحسنى')),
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
                  children: [
                    TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث بالاسم أو المعنى أو الرقم (١ - ٩٩)...',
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
                    Row(
                      children: [
                        _FilterChip(
                          label: 'الأسماء (٩٩)',
                          selected: !_onlyFavs,
                          gold: gold,
                          isDark: isDark,
                          onTap: () => setState(() => _onlyFavs = false),
                        ),
                        const SizedBox(width: 8),
                        _FilterChip(
                          label: 'المفضلة (${_favIds.length})',
                          selected: _onlyFavs,
                          gold: gold,
                          isDark: isDark,
                          onTap: () => setState(() => _onlyFavs = true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_query.isEmpty && !_onlyFavs && today != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: _TodayCard(
                    name: today,
                    onTap: () => _open(data, today),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.paddingOf(context).bottom + 28,
              ),
              sliver: filtered.isEmpty
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(36),
                        child: Center(
                          child: Text(
                            _onlyFavs
                                ? 'لم تضف أي اسم إلى المفضلة بعد'
                                : 'لا توجد نتائج مطابقة',
                          ),
                        ),
                      ),
                    )
                  : SliverGrid.builder(
                      itemCount: filtered.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.18,
                      ),
                      itemBuilder: (_, i) {
                        final item = filtered[i];
                        return _NameTile(
                          name: item,
                          isFav: _favIds.contains('${item.number}'),
                          onFav: () => _toggleFav(item.number),
                          onTap: () => _open(data, item),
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

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color gold;
  final bool isDark;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.gold,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? gold
                : (isDark ? AppColors.darkBorder : AppColors.border),
          ),
        ),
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
    );
  }
}

class _TodayCard extends StatelessWidget {
  final AsmaHusnaName name;
  final VoidCallback onTap;
  const _TodayCard({required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.09),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: gold.withValues(alpha: 0.6), width: 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'اسم اليوم للتدبر • #${name.number}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: gold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name.meaning,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              name.name,
              style: TextStyle(
                fontFamily: 'UthmanicHafs',
                fontSize: 30,
                color: isDark ? AppColors.darkGold : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NameTile extends StatelessWidget {
  final AsmaHusnaName name;
  final bool isFav;
  final VoidCallback onFav;
  final VoidCallback onTap;

  const _NameTile({
    required this.name,
    required this.isFav,
    required this.onFav,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 0.8,
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${name.number}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkGold : AppColors.accent,
                  ),
                ),
                GestureDetector(
                  onTap: onFav,
                  child: Icon(
                    isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                    size: 16,
                    color: isFav ? AppColors.heritageBrown : Colors.grey,
                  ),
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name.name,
                    style: TextStyle(
                      fontFamily: 'UthmanicHafs',
                      fontSize: 28,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              name.meaning,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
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
}

/// Detail screen with swipe between the 99 Names, Copy, Share, and Favorite.
class AsmaHusnaDetailScreen extends StatefulWidget {
  final AsmaHusnaData data;
  final AsmaHusnaName initial;
  final Set<String> initialFavs;
  final ValueChanged<Set<String>>? onFavsChanged;

  const AsmaHusnaDetailScreen({
    super.key,
    required this.data,
    required this.initial,
    this.initialFavs = const {},
    this.onFavsChanged,
  });

  @override
  State<AsmaHusnaDetailScreen> createState() => _AsmaHusnaDetailScreenState();
}

class _AsmaHusnaDetailScreenState extends State<AsmaHusnaDetailScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initial.number - 1,
  );
  late int _index = widget.initial.number - 1;
  late Set<String> _favs = Set<String>.from(widget.initialFavs);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatShare(AsmaHusnaName n) {
    final b = StringBuffer()
      ..writeln('﴿ ${n.name} ﴾ — أسماء الله الحسنى (${n.number}/99)')
      ..writeln()
      ..writeln('• المعنى: ${n.meaning}');
    if (n.quran.isNotEmpty) {
      b
        ..writeln()
        ..writeln('• من القرآن الكريم: ﴿ ${n.quran.first.text} ﴾ [${n.quran.first.source}]');
    }
    b
      ..writeln()
      ..write('المصدر: ${widget.data.source}');
    return b.toString();
  }

  Future<void> _toggleFav(AsmaHusnaName n) async {
    HapticFeedback.selectionClick();
    final next = await DuasVirtuesService.toggleFavorite(
      DuasVirtuesService.asmaFavPrefKey,
      _favs,
      '${n.number}',
    );
    if (!mounted) return;
    setState(() => _favs = next);
    widget.onFavsChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final total = widget.data.names.length;
    final current = widget.data.names[_index];
    final isFav = _favs.contains('${current.number}');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          '${_index + 1} / $total',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkGold : AppColors.primary,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _toggleFav(current),
            icon: Icon(
              isFav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
              color: isFav ? AppColors.heritageBrown : null,
            ),
          ),
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _formatShare(current)));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم نسخ الاسم ومعناه')),
              );
            },
            icon: const Icon(CupertinoIcons.doc_on_doc, size: 19),
          ),
          Builder(
            builder: (btnCtx) => IconButton(
              onPressed: () => RamadanShareService.shareText(
                _formatShare(current),
                context: btnCtx,
              ),
              icon: const Icon(CupertinoIcons.share, size: 19),
            ),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: total,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => _NameDetail(
          name: widget.data.names[i],
          data: widget.data,
        ),
      ),
    );
  }
}

class _NameDetail extends StatelessWidget {
  final AsmaHusnaName name;
  final AsmaHusnaData data;
  const _NameDetail({required this.name, required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final sub = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    Widget header(String t) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(
            t,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
        );

    Widget evidence(AsmaEvidence e, {required bool quran}) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.border,
              width: 0.7,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quran ? '﴿ ${e.text} ﴾' : e.text,
                style: TextStyle(
                  fontFamily: quran ? 'UthmanicHafs' : null,
                  fontSize: quran ? 20 : 14.5,
                  height: 1.9,
                ),
              ),
              if (e.source.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    e.source,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        MediaQuery.paddingOf(context).bottom + 32,
      ),
      children: [
        Center(
          child: Text(
            name.name,
            style: TextStyle(
              fontFamily: 'UthmanicHafs',
              fontSize: 52,
              color: primary,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gold.withValues(alpha: 0.5), width: 0.9),
          ),
          child: Text(
            name.meaning,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.6,
            ),
          ),
        ),
        if (name.quran.isNotEmpty) ...[
          header('من القرآن الكريم'),
          for (final q in name.quran) evidence(q, quran: true),
        ],
        if (name.hadith.isNotEmpty) ...[
          header('من السنة النبوية'),
          for (final h in name.hadith) evidence(h, quran: false),
        ],
        if (name.explanation.isNotEmpty) ...[
          header('الشرح والتدبر'),
          Text(
            name.explanation,
            style: const TextStyle(fontSize: 14.5, height: 1.9),
          ),
          if (name.explanationTruncated)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '(الشرح مقتطف من الكتاب)',
                style: TextStyle(fontSize: 11.5, color: sub),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'المصدر: ${data.source}${name.bookPage != null ? ' — ص ${name.bookPage}' : ''}',
          style: TextStyle(fontSize: 11.5, height: 1.5, color: sub),
        ),
      ],
    );
  }
}
