import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import '../sheets/nahhas_color_guide_sheet.dart';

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
}) {
  bool curDark = isDark;
  bool curZoom = autoZoomActive;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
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
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  key: const Key('nahhas_color_guide_btn'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showNahhasColorGuideSheet(context);
                  },
                  icon: const Icon(CupertinoIcons.paintbrush_fill, size: 17),
                  label: const Text('دليل ألوان المصحف (تمييز الألوان)'),
                ),
                if (onOpenPackManager != null) ...[
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onOpenPackManager();
                    },
                    icon: const Icon(CupertinoIcons.cloud_download, size: 17),
                    label: const Text('إدارة تحميل المصحف للعمل بدون إنترنت'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
