import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_bookmarks_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Quick category picker to add/change/remove a colored bookmark on an ayah.
Future<void> showNahhasBookmarkCategoryPicker({
  required BuildContext context,
  required int surah,
  required int ayahKufi,
  required int ayahMadani,
  required int pageNumber,
  required String mushafId,
  required String verseText,
}) async {
  final store = NahhasBookmarksStore.instance;
  await store.ensureLoaded();
  if (!context.mounted) return;
  final existing = store.findBookmark(
    surah: surah,
    ayahKufi: ayahKufi,
    mushafId: mushafId,
  );
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'اختر فئة العلامة المرجعية الملونة',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: textColor),
              ),
              const SizedBox(height: 10),
              for (final cat in store.categories)
                ListTile(
                  key: Key('nahhas_bm_cat_${cat.id}'),
                  dense: true,
                  leading: CircleAvatar(radius: 10, backgroundColor: cat.color),
                  title: Text(
                    cat.nameAr,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textColor),
                  ),
                  trailing: existing?.categoryId == cat.id
                      ? Icon(CupertinoIcons.checkmark_circle_fill, color: cat.color, size: 20)
                      : null,
                  onTap: () {
                    unawaited(store.setBookmark(NahhasColoredBookmark(
                      surah: surah,
                      ayahKufi: ayahKufi,
                      ayahMadani: ayahMadani,
                      pageNumber: pageNumber,
                      categoryId: cat.id,
                      mushafId: mushafId,
                      verseText: verseText,
                      createdAtMs: DateTime.now().millisecondsSinceEpoch,
                    )));
                    Navigator.of(ctx).pop();
                  },
                ),
              if (existing != null) ...[
                const Divider(),
                TextButton.icon(
                  onPressed: () {
                    unawaited(store.removeBookmark(
                      surah: surah,
                      ayahKufi: ayahKufi,
                      mushafId: mushafId,
                    ));
                    Navigator.of(ctx).pop();
                  },
                  icon: const Icon(CupertinoIcons.trash, size: 16, color: Colors.redAccent),
                  label: Text('إزالة العلامة من هذه الآية', style: TextStyle(color: muted)),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Full Colored Bookmarks manager sheet for Section 3 (`[2.1]`).
Future<void> showNahhasBookmarksSheet({
  required BuildContext context,
  required String mushafId,
  required String mushafTitle,
  required ValueChanged<int> onJumpToPage,
}) async {
  await NahhasBookmarksStore.instance.ensureLoaded();
  if (!context.mounted) return;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasBookmarksBody(
      mushafId: mushafId,
      mushafTitle: mushafTitle,
      onJumpToPage: onJumpToPage,
    ),
  );
}

class _NahhasBookmarksBody extends StatefulWidget {
  const _NahhasBookmarksBody({
    required this.mushafId,
    required this.mushafTitle,
    required this.onJumpToPage,
  });

  final String mushafId;
  final String mushafTitle;
  final ValueChanged<int> onJumpToPage;

  @override
  State<_NahhasBookmarksBody> createState() => _NahhasBookmarksBodyState();
}

class _NahhasBookmarksBodyState extends State<_NahhasBookmarksBody> {
  String? _selectedCatId;

  Future<void> _renameCategoryDialog(NahhasBookmarkCategory cat) async {
    final ctrl = TextEditingController(text: cat.nameAr);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إعادة تسمية الفئة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'اسم الفئة'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (res != null && res.trim().isNotEmpty) {
      await NahhasBookmarksStore.instance.renameCategory(cat.id, res);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = NahhasBookmarksStore.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (_, _) {
            final items = store.itemsForMushaf(widget.mushafId, categoryId: _selectedCatId);
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.bookmark_fill, color: AppColors.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'العلامات المرجعية الملونة (${toArabicIndicDigits(items.length)})',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: textColor),
                          ),
                        ),
                        IconButton(
                          icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    key: const Key('nahhas_bm_separate_switch'),
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(
                      store.separatePerMushaf
                          ? 'فصل العلامات حسب المصحف (${widget.mushafTitle})'
                          : 'علامات مشتركة بين جميع المصاحف',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    value: store.separatePerMushaf,
                    onChanged: (v) => unawaited(store.setSeparatePerMushaf(v)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('الكل', style: TextStyle(fontSize: 11.5)),
                            selected: _selectedCatId == null,
                            onSelected: (_) => setState(() => _selectedCatId = null),
                          ),
                          const SizedBox(width: 6),
                          for (final cat in store.categories) ...[
                            GestureDetector(
                              onLongPress: () => unawaited(_renameCategoryDialog(cat)),
                              child: ChoiceChip(
                                avatar: CircleAvatar(radius: 6, backgroundColor: cat.color),
                                label: Text(cat.nameAr, style: const TextStyle(fontSize: 11.5)),
                                selected: _selectedCatId == cat.id,
                                onSelected: (_) => setState(() => _selectedCatId = cat.id),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                    child: Text(
                      'اضغط مطولاً على أي فئة لإعادة تسميتها',
                      style: TextStyle(fontSize: 10.5, color: muted),
                    ),
                  ),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        child: Text(
                          'لا توجد علامات مرجعية ملونة بعد — انقر على أي آية لإضافتها',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: items.length,
                        itemBuilder: (_, idx) {
                          final b = items[idx];
                          final cat = store.categoryById(b.categoryId);
                          final sName = QuranSurahMetadata.nameAr(b.surah);
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onJumpToPage(b.pageNumber);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: cat.color.withValues(alpha: 0.45)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(radius: 6, backgroundColor: cat.color),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'سورة $sName • آية ${toArabicIndicDigits(b.ayahMadani)} • ص ${toArabicIndicDigits(b.pageNumber)}',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: textColor),
                                        ),
                                      ),
                                      Text(cat.nameAr, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cat.color)),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: Icon(CupertinoIcons.trash, size: 16, color: muted),
                                        onPressed: () => unawaited(store.removeBookmark(
                                          surah: b.surah,
                                          ayahKufi: b.ayahKufi,
                                          mushafId: b.mushafId,
                                        )),
                                      ),
                                    ],
                                  ),
                                  if (b.verseText.isNotEmpty)
                                    Text(
                                      b.verseText,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'UthmanicHafs',
                                        fontSize: 16.5,
                                        height: 1.7,
                                        color: textColor,
                                      ),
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
        ),
      ),
    );
  }
}
