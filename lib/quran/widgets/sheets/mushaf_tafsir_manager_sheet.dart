import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../models/quran_tafsir_pack_models.dart';
import '../../services/quran_tafsir_manager_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_tafsir_pack_card.dart';

/// Opens the Wahy-inspired RTL Tafsir & I'rab Library sheet with 3 crisp tabs:
/// 0) الكتب المثبتة (Installed), 1) مكتبة التحميل (Available + batch download),
/// 2) بحث في التفاسير (Offline full-text search).
Future<void> showMushafTafsirManagerSheet({
  required BuildContext context,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafTafsirManagerBody(onJumpToAyah: onJumpToAyah),
  );
}

class _MushafTafsirManagerBody extends StatefulWidget {
  final void Function(int page, int surah, int ayah)? onJumpToAyah;

  const _MushafTafsirManagerBody({this.onJumpToAyah});

  @override
  State<_MushafTafsirManagerBody> createState() =>
      _MushafTafsirManagerBodyState();
}

class _MushafTafsirManagerBodyState extends State<_MushafTafsirManagerBody> {
  final _mgr = QuranTafsirManagerService.instance;
  final TextEditingController _catalogFilterCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  int _tab = 0; // 0: الكتب المثبتة, 1: مكتبة التحميل, 2: بحث
  String _selectedCategory = TafsirCategory.all;
  String _catalogQuery = '';
  final Set<String> _selectedForBatch = {};
  bool _batchDownloading = false;
  List<QuranTafsirPack> _packs = const [];
  List<TafsirSearchHit> _hits = const [];
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _mgr.packsChangedNotifier.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    _mgr.packsChangedNotifier.removeListener(_reload);
    _catalogFilterCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final list = await _mgr.getAllPacks();
    if (!mounted) return;
    setState(() {
      _packs = list;
      _selectedForBatch.removeWhere(
        (id) => list.any((p) => p.packId == id && p.isInstalled),
      );
    });
  }

  List<QuranTafsirPack> get _installedPacks =>
      _packs.where((p) => p.isInstalled).toList(growable: false);

  List<QuranTafsirPack> get _availablePacks {
    final q = _catalogQuery.trim();
    return _packs.where((p) {
      if (p.isInstalled) return false;
      if (_selectedCategory != TafsirCategory.all &&
          p.category != _selectedCategory) {
        return false;
      }
      if (q.isNotEmpty) {
        return p.nameAr.contains(q) ||
            p.authorAr.contains(q) ||
            p.descriptionAr.contains(q);
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _downloadSingle(QuranTafsirPack pack) async {
    final ok = await _mgr.downloadPack(pack.packId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'تم تنزيل «${pack.nameAr}» وتفعيله للعمل دون إنترنت.'
              : 'تعذر تنزيل «${pack.nameAr}». تحقق من الاتصال وحاول مجدداً.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _downloadBatch() async {
    if (_selectedForBatch.isEmpty || _batchDownloading) return;
    final ids = _selectedForBatch.toList(growable: false);
    setState(() => _batchDownloading = true);
    final res = await _mgr.downloadPacks(ids);
    if (!mounted) return;
    setState(() {
      _batchDownloading = false;
      _selectedForBatch.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'اكتمل التنزيل الجماعي: نجح ${toArabicIndicDigits(res.succeeded)} وتعذر ${toArabicIndicDigits(res.failed)}.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _runSearch(String q) async {
    if (q.trim().length < 2) {
      setState(() {
        _hits = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    final res = await _mgr.searchInstalledTafsirs(q);
    if (mounted) {
      setState(() {
        _hits = res;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final installedCount = _installedPacks.length;
    final availCount = _packs.length - installedCount;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.50,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkBorder : AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.book_solid, color: primary, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'مكتبة التفاسير والإعراب (${toArabicIndicDigits(_packs.length)})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(CupertinoIcons.xmark_circle_fill),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(
                              'المثبتة (${toArabicIndicDigits(installedCount)})',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          selected: _tab == 0,
                          onSelected: (_) => setState(() => _tab = 0),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(
                              'التحميل (${toArabicIndicDigits(availCount)})',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          selected: _tab == 1,
                          onSelected: (_) => setState(() => _tab = 1),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text('بحث', style: TextStyle(fontSize: 11.5)),
                          ),
                          selected: _tab == 2,
                          onSelected: (_) => setState(() => _tab = 2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: switch (_tab) {
                    0 => _buildInstalledTab(scrollCtrl, primary),
                    1 => _buildAvailableTab(scrollCtrl, primary),
                    _ => _buildSearchTab(scrollCtrl, primary, isDark),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInstalledTab(ScrollController scrollCtrl, Color primary) {
    final installed = _installedPacks;
    return ListView.builder(
      controller: scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: installed.length,
      itemBuilder: (ctx, idx) {
        final pack = installed[idx];
        return MushafTafsirPackCard(
          pack: pack,
          index: idx,
          totalCount: installed.length,
          downloadProgress: null,
          isSelectedForBatch: false,
          primary: primary,
          onToggleBatchSelect: (_) {},
          onMoveUp: () => _mgr.movePackOrder(pack.packId, -1),
          onMoveDown: () => _mgr.movePackOrder(pack.packId, 1),
          onToggleEnabled: (v) => _mgr.setPackEnabled(pack.packId, v),
          onDownload: () {},
          onCancelDownload: () {},
          onDelete: () => _mgr.deletePack(pack.packId),
        );
      },
    );
  }

  Widget _buildAvailableTab(ScrollController scrollCtrl, Color primary) {
    final visible = _availablePacks;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _catalogFilterCtrl,
            onChanged: (v) => setState(() => _catalogQuery = v),
            decoration: InputDecoration(
              hintText: 'ابحث باسم التفسير أو المؤلف...',
              prefixIcon: const Icon(CupertinoIcons.search, size: 17),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 34,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: TafsirCategory.allCategories
                .map(
                  (cat) => Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(cat, style: const TextStyle(fontSize: 11.5)),
                      selected: _selectedCategory == cat,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        if (_selectedForBatch.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _batchDownloading ? null : _downloadBatch,
                    icon: const Icon(CupertinoIcons.cloud_download, size: 16),
                    label: Text(
                      _batchDownloading
                          ? 'جاري تنزيل المحدد...'
                          : 'تنزيل المحدد (${toArabicIndicDigits(_selectedForBatch.length)})',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _batchDownloading
                      ? _mgr.cancelAllDownloads
                      : () => setState(() => _selectedForBatch.clear()),
                  child: Text(_batchDownloading ? 'إلغاء الكل' : 'مسح'),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Expanded(
          child: ValueListenableBuilder<Map<String, double>>(
            valueListenable: _mgr.downloadProgressNotifier,
            builder: (ctx, progressMap, _) {
              return ListView.builder(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                itemCount: visible.length,
                itemBuilder: (ctx, idx) {
                  final pack = visible[idx];
                  return MushafTafsirPackCard(
                    pack: pack,
                    index: idx,
                    totalCount: visible.length,
                    downloadProgress: progressMap[pack.packId],
                    isSelectedForBatch: _selectedForBatch.contains(pack.packId),
                    primary: primary,
                    onToggleBatchSelect: (checked) => setState(() {
                      if (checked) {
                        _selectedForBatch.add(pack.packId);
                      } else {
                        _selectedForBatch.remove(pack.packId);
                      }
                    }),
                    onMoveUp: () {},
                    onMoveDown: () {},
                    onToggleEnabled: (_) {},
                    onDownload: () => _downloadSingle(pack),
                    onCancelDownload: () => _mgr.cancelDownload(pack.packId),
                    onDelete: () {},
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchTab(
    ScrollController scrollCtrl,
    Color primary,
    bool isDark,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onSubmitted: _runSearch,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'ابحث في التفاسير المثبتة دون نت...',
              prefixIcon: const Icon(CupertinoIcons.search, size: 18),
              suffixIcon: IconButton(
                onPressed: () => _runSearch(_searchCtrl.text),
                icon: Icon(CupertinoIcons.arrow_left_circle_fill, color: primary),
              ),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _searching
              ? const Center(child: CupertinoActivityIndicator())
              : _hits.isEmpty
                  ? Center(
                      child: Text(
                        _searchCtrl.text.trim().length >= 2
                            ? 'لا توجد نتائج مطابقة في التفاسير المفعّلة.'
                            : 'اكتب كلمة أو جملة للبحث داخل التفاسير المثبتة.',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: _hits.length,
                      itemBuilder: (ctx, idx) {
                        final hit = _hits[idx];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            title: Text(
                              '${hit.packNameAr} • سورة ${QuranSurahMetadata.nameAr(hit.surah)} (${toArabicIndicDigits(hit.ayah)})',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: primary,
                              ),
                            ),
                            subtitle: Text(
                              hit.snippet,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(height: 1.45),
                            ),
                            onTap: widget.onJumpToAyah == null
                                ? null
                                : () {
                                    Navigator.of(ctx).pop();
                                    widget.onJumpToAyah!(
                                      hit.pageNumber,
                                      hit.surah,
                                      hit.ayah,
                                    );
                                  },
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
