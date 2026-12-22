import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../services/nahhas_reader_prefs.dart';
import 'nahhas_color_guide_sheet.dart';
import 'nahhas_khatm_dua_sheet.dart';
import 'nahhas_manhag_and_report_sheet.dart';
import 'nahhas_notes_sheet.dart';
import 'nahhas_reader_settings_tiles.dart';
import 'nahhas_reading_stats_sheet.dart';

/// Polished Section 3 Reader Settings Sheet — organized into:
/// 1) Display & visual comfort switches
/// 2) 2x2 quick-tools visual grid (bookmarks, notes, stats, khatm dua)
/// 3) Mushaf reference & offline management inset list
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
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFF7F4EC),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final cardBg = isDark ? const Color(0xFF1A221E) : Colors.white;
        final textColor =
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
        final mutedColor =
            isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
        final borderColor = (isDark ? Colors.white : Colors.black)
            .withValues(alpha: isDark ? 0.08 : 0.07);
        const emerald = Color(0xFF174C3C);
        const gold = Color(0xFFB4842E);

        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.88,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: mutedColor.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: emerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            CupertinoIcons.slider_horizontal_3,
                            color: emerald,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'إعدادات المصحف والقراءة',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              if (entry != null)
                                Text(
                                  entry.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: mutedColor,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            CupertinoIcons.xmark_circle_fill,
                            color: mutedColor,
                            size: 23,
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: borderColor),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          nahhasSettingsSectionLabel(
                            'العرض والراحة البصرية',
                            CupertinoIcons.eye_fill,
                            emerald,
                            textColor,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                if (showAutoZoom &&
                                    onAutoZoomChanged != null) ...[
                                  nahhasSettingsSwitchRow(
                                    tileKey:
                                        const Key('nahhas_toggle_auto_zoom'),
                                    icon: CupertinoIcons.zoom_in,
                                    iconColor: emerald,
                                    title: 'التكبير التلقائي على المتن',
                                    subtitle: 'يخفي الهامش مؤقتاً أو انقر مرتين',
                                    value: curZoom,
                                    textColor: textColor,
                                    mutedColor: mutedColor,
                                    onChanged: (v) {
                                      curZoom = v;
                                      onAutoZoomChanged(v);
                                      setModalState(() {});
                                    },
                                  ),
                                  Divider(
                                    height: 1,
                                    indent: 52,
                                    color: borderColor,
                                  ),
                                ],
                                nahhasSettingsSwitchRow(
                                  tileKey: const Key('nahhas_toggle_dark'),
                                  icon: CupertinoIcons.moon_stars_fill,
                                  iconColor: const Color(0xFF4F46E5),
                                  title: 'الوضع الليلي للمصحف',
                                  subtitle: 'مريح للقراءة في الإضاءة الخافتة',
                                  value: curDark,
                                  textColor: textColor,
                                  mutedColor: mutedColor,
                                  onChanged: (v) {
                                    curDark = v;
                                    onDarkChanged(v);
                                    setModalState(() {});
                                  },
                                ),
                                Divider(
                                  height: 1,
                                  indent: 52,
                                  color: borderColor,
                                ),
                                ListenableBuilder(
                                  listenable: NahhasReaderPrefs.instance,
                                  builder: (_, _) {
                                    final prefs = NahhasReaderPrefs.instance;
                                    return Column(
                                      children: [
                                        nahhasSettingsSwitchRow(
                                          tileKey: const Key(
                                            'nahhas_toggle_clarity_boost',
                                          ),
                                          icon: CupertinoIcons.sparkles,
                                          iconColor: gold,
                                          title: 'زيادة وضوح ألوان الصفحات',
                                          subtitle: 'تعزيز تباين ألوان القراءات',
                                          value: prefs.clarityBoost,
                                          textColor: textColor,
                                          mutedColor: mutedColor,
                                          onChanged: prefs.setClarityBoost,
                                        ),
                                        Divider(
                                          height: 1,
                                          indent: 52,
                                          color: borderColor,
                                        ),
                                        nahhasSettingsSwitchRow(
                                          tileKey: const Key(
                                            'nahhas_toggle_landscape_two_pages',
                                          ),
                                          icon: CupertinoIcons.book_fill,
                                          iconColor: const Color(0xFF0D9488),
                                          title: 'صفحتان متقابلتان بالوضع الأفقي',
                                          subtitle:
                                              'عرض مصحف مفتوح عند تدوير الشاشة',
                                          value: prefs.landscapeTwoPages,
                                          textColor: textColor,
                                          mutedColor: mutedColor,
                                          onChanged: prefs.setLandscapeTwoPages,
                                        ),
                                        Divider(
                                          height: 1,
                                          indent: 52,
                                          color: borderColor,
                                        ),
                                        nahhasSettingsSwitchRow(
                                          tileKey: const Key(
                                            'nahhas_toggle_keep_screen_on',
                                          ),
                                          icon: CupertinoIcons.sun_max_fill,
                                          iconColor: const Color(0xFFD97706),
                                          title: 'إبقاء الشاشة مضاءة',
                                          subtitle:
                                              'منع انطفاء الشاشة أثناء التلاوة',
                                          value: prefs.keepScreenOn,
                                          textColor: textColor,
                                          mutedColor: mutedColor,
                                          onChanged: prefs.setKeepScreenOn,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          nahhasSettingsSectionLabel(
                            'أدوات القارئ السريعة',
                            CupertinoIcons.square_grid_2x2_fill,
                            gold,
                            textColor,
                          ),
                          GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.35,
                            children: [
                              if (onOpenBookmarks != null)
                                nahhasSettingsQuickTile(
                                  tileKey:
                                      const Key('nahhas_open_bookmarks_btn'),
                                  icon: CupertinoIcons.bookmark_fill,
                                  color: const Color(0xFFDC2626),
                                  label: 'العلامات الملونة',
                                  cardBg: cardBg,
                                  textColor: textColor,
                                  borderColor: borderColor,
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    onOpenBookmarks();
                                  },
                                ),
                              if (onJumpToPage != null)
                                nahhasSettingsQuickTile(
                                  tileKey: const Key('nahhas_open_notes_btn'),
                                  icon: CupertinoIcons.doc_text_fill,
                                  color: const Color(0xFF2563EB),
                                  label: 'ملاحظاتي والوسوم',
                                  cardBg: cardBg,
                                  textColor: textColor,
                                  borderColor: borderColor,
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    showNahhasNotesListSheet(
                                      context: context,
                                      onJumpToPage: onJumpToPage,
                                    );
                                  },
                                ),
                              nahhasSettingsQuickTile(
                                tileKey: const Key('nahhas_open_stats_btn'),
                                icon: CupertinoIcons.chart_bar_alt_fill,
                                color: emerald,
                                label: 'إحصائيات القراءة',
                                cardBg: cardBg,
                                textColor: textColor,
                                borderColor: borderColor,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  showNahhasReadingStatsSheet(context);
                                },
                              ),
                              nahhasSettingsQuickTile(
                                tileKey: const Key('nahhas_open_khatm_dua_btn'),
                                icon: CupertinoIcons.sparkles,
                                color: gold,
                                label: 'دعاء ختم القرآن',
                                cardBg: cardBg,
                                textColor: textColor,
                                borderColor: borderColor,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  showNahhasKhatmDuaSheet(context);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          nahhasSettingsSectionLabel(
                            'المصحف والمرجع',
                            CupertinoIcons.book_circle_fill,
                            emerald,
                            textColor,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                nahhasSettingsActionRow(
                                  tileKey: const Key('nahhas_color_guide_btn'),
                                  icon: CupertinoIcons.paintbrush_fill,
                                  iconColor: gold,
                                  title: 'دليل ألوان المصحف',
                                  subtitle: 'دلالات الألوان والرموز القرائية',
                                  textColor: textColor,
                                  mutedColor: mutedColor,
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    showNahhasColorGuideSheet(context);
                                  },
                                ),
                                if (entry != null) ...[
                                  Divider(
                                    height: 1,
                                    indent: 52,
                                    color: borderColor,
                                  ),
                                  nahhasSettingsActionRow(
                                    tileKey:
                                        const Key('nahhas_open_manhag_btn'),
                                    icon: CupertinoIcons.info_circle_fill,
                                    iconColor: emerald,
                                    title: 'منهج هذا المصحف',
                                    subtitle: 'أصول القراءة والطريق المعتمد',
                                    textColor: textColor,
                                    mutedColor: mutedColor,
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      showNahhasManhagSheet(
                                        context: context,
                                        entry: entry,
                                      );
                                    },
                                  ),
                                ],
                                if (onOpenPackManager != null) ...[
                                  Divider(
                                    height: 1,
                                    indent: 52,
                                    color: borderColor,
                                  ),
                                  nahhasSettingsActionRow(
                                    icon: CupertinoIcons.cloud_download,
                                    iconColor: const Color(0xFF0D9488),
                                    title: 'إدارة تحميل المصحف أوفلاين',
                                    subtitle: 'تنزيل كامل الصفحات أو حذف الكاش',
                                    textColor: textColor,
                                    mutedColor: mutedColor,
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      onOpenPackManager();
                                    },
                                  ),
                                ],
                                if (entry != null) ...[
                                  Divider(
                                    height: 1,
                                    indent: 52,
                                    color: borderColor,
                                  ),
                                  nahhasSettingsActionRow(
                                    tileKey:
                                        const Key('nahhas_report_mistake_btn'),
                                    icon: CupertinoIcons
                                        .exclamationmark_bubble_fill,
                                    iconColor: const Color(0xFFB45309),
                                    title: 'الإبلاغ عن خطأ في هذه الصفحة',
                                    subtitle:
                                        'إرسال ملاحظة تصحيح لمراجعة الصفحة',
                                    textColor: textColor,
                                    mutedColor: mutedColor,
                                    onTap: () {
                                      Navigator.of(ctx).pop();
                                      showNahhasReportMistakeSheet(
                                        context: context,
                                        entry: entry,
                                        pageNumber: currentPage ?? 1,
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
