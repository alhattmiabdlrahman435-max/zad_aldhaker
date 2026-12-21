import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../services/nahhas_reader_prefs.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import '../sheets/nahhas_color_guide_sheet.dart';
import '../sheets/nahhas_manhag_and_report_sheet.dart';
import '../sheets/nahhas_notes_sheet.dart';
import '../sheets/nahhas_reading_stats_sheet.dart';

/// AppBar title pill for Section 3 Nahhas reader (opens Quick Mushaf Switcher).
class NahhasReaderTitlePill extends StatelessWidget {
  const NahhasReaderTitlePill({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.bg,
    required this.textColor,
    required this.mutedColor,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final bool isDark;
  final Color bg;
  final Color textColor;
  final Color mutedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('nahhas_nav_pill'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? Colors.white10 : bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: textColor),
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  CupertinoIcons.chevron_down,
                  size: 12,
                  color: isDark ? Colors.white70 : AppColors.primary,
                ),
              ],
            ),
            if (subtitle != null)
              Text(subtitle!, style: TextStyle(fontSize: 10, color: mutedColor)),
          ],
        ),
      ),
    );
  }
}

/// Bottom navigation bar strictly for Section 3 Nahhas reader.
/// Includes Auto-Zoom (`🔍+`) button for with-margin Mushafs (matching `com.khair.zad`).
class NahhasReaderBottomBar extends StatelessWidget {
  const NahhasReaderBottomBar({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.jozz,
    required this.isIllustratedMode,
    required this.barBg,
    required this.textColor,
    required this.mutedColor,
    required this.onPrevPage,
    required this.onNextPage,
    required this.onOpenNav,
    this.showAutoZoom = false,
    this.autoZoomActive = false,
    this.onToggleAutoZoom,
    this.onOpenPackManager,
    this.onOpenSearch,
    this.onFontMinus,
    this.onFontPlus,
  });

  final int currentPage;
  final int totalPages;
  final int jozz;
  final bool isIllustratedMode;
  final Color barBg;
  final Color textColor;
  final Color mutedColor;
  final VoidCallback? onPrevPage;
  final VoidCallback? onNextPage;
  final VoidCallback onOpenNav;
  final bool showAutoZoom;
  final bool autoZoomActive;
  final VoidCallback? onToggleAutoZoom;
  final VoidCallback? onOpenPackManager;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onFontMinus;
  final VoidCallback? onFontPlus;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(color: mutedColor.withValues(alpha: 0.18)),
          ),
        ),
        child: Row(
          children: [
            IconButton(
              key: const Key('nahhas_prev_page_btn'),
              color: textColor,
              onPressed: onPrevPage,
              icon: const Icon(CupertinoIcons.chevron_right, size: 20),
            ),
            if (isIllustratedMode && showAutoZoom)
              IconButton(
                key: const Key('nahhas_auto_zoom_btn'),
                tooltip: autoZoomActive
                    ? 'عرض الصفحة كاملة مع الهامش'
                    : 'التكبير التلقائي على المتن (إخفاء الهامش)',
                color: autoZoomActive ? const Color(0xFFB8860B) : textColor,
                onPressed: onToggleAutoZoom,
                icon: Icon(
                  autoZoomActive
                      ? CupertinoIcons.zoom_out
                      : CupertinoIcons.zoom_in,
                  size: 20,
                ),
              ),
            if (!isIllustratedMode)
              IconButton(
                key: const Key('nahhas_font_minus_btn'),
                color: textColor,
                onPressed: onFontMinus,
                icon: Text(
                  'أ-',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: textColor,
                  ),
                ),
              ),
            if (onOpenSearch != null)
              IconButton(
                key: const Key('nahhas_search_btn'),
                tooltip: 'البحث السريع في الآيات',
                color: textColor,
                onPressed: onOpenSearch,
                icon: const Icon(CupertinoIcons.search, size: 19),
              ),
            Expanded(
              child: InkWell(
                onTap: onOpenNav,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${toArabicIndicDigits(currentPage)} / ${toArabicIndicDigits(totalPages)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    Text(
                      '${autoZoomActive ? "تكبير المتن" : "مصحف مصوّر"} • الجزء ${toArabicIndicDigits(jozz)}',
                      style: TextStyle(fontSize: 10.5, color: mutedColor),
                    ),
                  ],
                ),
              ),
            ),
            if (isIllustratedMode && onOpenPackManager != null)
              IconButton(
                key: const Key('nahhas_bottom_pack_btn'),
                tooltip: 'تحميل المصحف للعمل بدون إنترنت',
                color: textColor,
                onPressed: onOpenPackManager,
                icon: const Icon(CupertinoIcons.cloud_download, size: 19),
              ),
            if (!isIllustratedMode)
              IconButton(
                key: const Key('nahhas_font_plus_btn'),
                color: textColor,
                onPressed: onFontPlus,
                icon: Text(
                  'أ+',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: textColor,
                  ),
                ),
              ),
            IconButton(
              key: const Key('nahhas_next_page_btn'),
              color: textColor,
              onPressed: onNextPage,
              icon: const Icon(CupertinoIcons.chevron_left, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quick Mushaf Switcher modal sheet (matches `com.khair.zad`'s floating pill).
Future<NahhasMushafCatalogEntry?> showNahhasQuickSwitcherSheet({
  required BuildContext context,
  required String currentMushafId,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final all = NahhasMushafCatalogEntry.availableMushafs;
  return showModalBottomSheet<NahhasMushafCatalogEntry>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.72,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                child: Row(
                  children: [
                    Icon(CupertinoIcons.book_fill,
                        color: AppColors.primary, size: 19),
                    SizedBox(width: 8),
                    Text(
                      'التبديل السريع بين مصاحف الشيخ علي النحاس',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  itemCount: all.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final e = all[i];
                    final selected = e.id == currentMushafId;
                    return ListTile(
                      dense: true,
                      selected: selected,
                      selectedTileColor: AppColors.primary.withValues(alpha: 0.1),
                      title: Text(
                        e.title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        e.rawi,
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: selected
                          ? const Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              color: AppColors.primary,
                              size: 19,
                            )
                          : null,
                      onTap: () => Navigator.of(ctx).pop(e),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Settings modal sheet strictly for Section 3 Nahhas reader.
Future<void> showNahhasReaderSettingsSheet({
  required BuildContext context,
  required bool isDark,
  required bool isIllustratedMode,
  required ValueChanged<bool> onIllustratedModeChanged,
  required ValueChanged<bool> onDarkChanged,
  bool showAutoZoom = false,
  bool autoZoomActive = false,
  ValueChanged<bool>? onAutoZoomChanged,
  VoidCallback? onOpenPackManager,
  VoidCallback? onOpenBookmarks,
  ValueChanged<int>? onJumpToPage,
  NahhasMushafCatalogEntry? entry,
  int? currentPage,
}) {
  bool curDark = isDark;
  bool curZoom = autoZoomActive;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'إعدادات مصحف الشيخ علي النحاس',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (showAutoZoom && onAutoZoomChanged != null)
                  SwitchListTile(
                    key: const Key('nahhas_toggle_auto_zoom'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('التكبير التلقائي على المتن (إخفاء الهامش)'),
                    subtitle: const Text(
                      'يكبّر آيات الصفحة ويخفي الهامش مؤقتاً، أو انقر مرتين على الصفحة.',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: curZoom,
                    onChanged: (v) {
                      curZoom = v;
                      onAutoZoomChanged(v);
                      setModalState(() {});
                    },
                  ),
                SwitchListTile(
                  key: const Key('nahhas_toggle_dark'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('الوضع الليلي للمصحف'),
                  value: curDark,
                  onChanged: (v) {
                    curDark = v;
                    onDarkChanged(v);
                    setModalState(() {});
                  },
                ),
                ListenableBuilder(
                  listenable: NahhasReaderPrefs.instance,
                  builder: (_, _) {
                    final prefs = NahhasReaderPrefs.instance;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SwitchListTile(
                          key: const Key('nahhas_toggle_clarity_boost'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('زيادة وضوح ألوان الصفحات (Clarity Boost)'),
                          value: prefs.clarityBoost,
                          onChanged: prefs.setClarityBoost,
                        ),
                        SwitchListTile(
                          key: const Key('nahhas_toggle_landscape_two_pages'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('عرض صفحتين متقابلتين بالوضع الأفقي'),
                          value: prefs.landscapeTwoPages,
                          onChanged: prefs.setLandscapeTwoPages,
                        ),
                        SwitchListTile(
                          key: const Key('nahhas_toggle_keep_screen_on'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('إبقاء الشاشة مضاءة أثناء القراءة'),
                          value: prefs.keepScreenOn,
                          onChanged: prefs.setKeepScreenOn,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  key: const Key('nahhas_color_guide_btn'),
                  onPressed: () { Navigator.of(ctx).pop(); showNahhasColorGuideSheet(context); },
                  icon: const Icon(CupertinoIcons.paintbrush_fill, size: 17),
                  label: const Text('دليل ألوان المصحف (تمييز الألوان)'),
                ),
                if (onOpenBookmarks != null) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('nahhas_open_bookmarks_btn'),
                    onPressed: () { Navigator.of(ctx).pop(); onOpenBookmarks(); },
                    icon: const Icon(CupertinoIcons.bookmark_fill, size: 17),
                    label: const Text('العلامات المرجعية الملونة'),
                  ),
                ],
                if (onJumpToPage != null) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('nahhas_open_notes_btn'),
                    onPressed: () { Navigator.of(ctx).pop(); showNahhasNotesListSheet(context: context, onJumpToPage: onJumpToPage); },
                    icon: const Icon(CupertinoIcons.doc_text_fill, size: 17),
                    label: const Text('ملاحظاتي والوسوم'),
                  ),
                ],
                if (onOpenPackManager != null) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () { Navigator.of(ctx).pop(); onOpenPackManager(); },
                    icon: const Icon(CupertinoIcons.cloud_download, size: 17),
                    label: const Text('إدارة تحميل المصحف للعمل بدون إنترنت'),
                  ),
                ],
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  key: const Key('nahhas_open_stats_btn'),
                  onPressed: () { Navigator.of(ctx).pop(); showNahhasReadingStatsSheet(context); },
                  icon: const Icon(CupertinoIcons.chart_bar_alt_fill, size: 17),
                  label: const Text('إحصائيات القراءة والورد اليومي'),
                ),
                if (entry != null) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('nahhas_open_manhag_btn'),
                    onPressed: () { Navigator.of(ctx).pop(); showNahhasManhagSheet(context: context, entry: entry); },
                    icon: const Icon(CupertinoIcons.info_circle, size: 17),
                    label: const Text('منهج هذا المصحف'),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('nahhas_report_mistake_btn'),
                    onPressed: () { Navigator.of(ctx).pop(); showNahhasReportMistakeSheet(context: context, entry: entry, pageNumber: currentPage ?? 1); },
                    icon: const Icon(CupertinoIcons.exclamationmark_bubble, size: 17),
                    label: const Text('الإبلاغ عن خطأ في هذه الصفحة'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
    ),
  );
}
