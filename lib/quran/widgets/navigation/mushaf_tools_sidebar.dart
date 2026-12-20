import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../../../ramadan/models/ramadan_models.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../screens/nahhas_mushafs_library_screen.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_voice_recitation_service.dart';
import '../sheets/mushaf_sources_licenses_sheet.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_sidebar_widgets.dart';

/// RTL right-side tools drawer organizing secondary Mushaf tools into
/// 4 logical groups: Display, Navigation & Search, Reading & Progress, Extras.
class MushafToolsSidebar extends StatelessWidget {
  final QuranReaderSettings settings;
  final int currentPage;
  final int bookmarksCount;
  final KhatmaPlan? activeKhatma;
  final bool isAutoScrollActive;
  final ValueChanged<MushafPaperTheme> onSelectTheme;
  final ValueChanged<bool> onToggleTajweed;
  final VoidCallback onOpenSettings;
  final ValueChanged<int> onOpenQuickJumpTab;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenBookmarks;
  final VoidCallback? onOpenNotes;
  final VoidCallback? onOpenTafsirManager;
  final VoidCallback? onOpenQiraat;
  final VoidCallback? onOpenRiwayahPicker;
  final VoidCallback onSyncKhatma;
  final VoidCallback onOpenMasteryLog;
  final VoidCallback? onOpenMistakeHistory;
  final VoidCallback? onOpenSmartQuiz;
  final VoidCallback onToggleAutoScroll;
  final VoidCallback onOpenTajweedGuide;
  final VoidCallback onShowOnboardingTour;

  const MushafToolsSidebar({
    super.key,
    required this.settings,
    required this.currentPage,
    required this.bookmarksCount,
    required this.activeKhatma,
    required this.isAutoScrollActive,
    required this.onSelectTheme,
    required this.onToggleTajweed,
    required this.onOpenSettings,
    required this.onOpenQuickJumpTab,
    required this.onOpenSearch,
    required this.onOpenBookmarks,
    this.onOpenNotes,
    this.onOpenTafsirManager,
    this.onOpenQiraat,
    this.onOpenRiwayahPicker,
    required this.onSyncKhatma,
    required this.onOpenMasteryLog,
    this.onOpenMistakeHistory,
    this.onOpenSmartQuiz,
    required this.onToggleAutoScroll,
    required this.onOpenTajweedGuide,
    required this.onShowOnboardingTour,
  });

  void _closeAndRun(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) => action());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final drawerWidth =
        (MediaQuery.of(context).size.width * 0.78).clamp(270.0, 330.0);
    final bg = isDark ? AppColors.darkSurface : AppColors.background;
    final cardBg = isDark ? const Color(0xFF1F2B26) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Drawer(
        width: drawerWidth,
        backgroundColor: bg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadiusDirectional.horizontal(
            end: Radius.circular(24),
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 16, 10),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        CupertinoIcons.book_fill,
                        color: AppColors.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'أدوات المصحف',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(CupertinoIcons.xmark_circle_fill),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  children: [
                    MushafSidebarSectionHeader(title: 'المظهر والعرض'),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: MushafPaperTheme.values.map((theme) {
                              final selected = settings.paperTheme == theme;
                              return Tooltip(
                                message: theme.labelAr,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => onSelectTheme(theme),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    width: 44,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: theme.paperColor,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: selected
                                            ? AppColors.accent
                                            : theme.borderColor.withValues(
                                                alpha: 0.55,
                                              ),
                                        width: selected ? 2.4 : 1.0,
                                      ),
                                    ),
                                    child: selected
                                        ? const Icon(
                                            CupertinoIcons.checkmark_alt,
                                            size: 18,
                                            color: AppColors.accent,
                                          )
                                        : null,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile.adaptive(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'التجويد الملون',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            value: settings.isTajweed,
                            onChanged: onToggleTajweed,
                          ),
                          const Divider(height: 6),
                          MushafSidebarTile(
                            icon: CupertinoIcons.slider_horizontal_3,
                            title: 'إعدادات المصحف الكاملة',
                            onTap: () => _closeAndRun(context, onOpenSettings),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    MushafSidebarSectionHeader(title: 'التنقل والبحث'),
                    MushafSidebarSectionCard(
                      cardBg: cardBg,
                      children: [
                        MushafSidebarTile(
                          icon: CupertinoIcons.list_bullet,
                          title: 'فهرس السور (١١٤)',
                          onTap: () => _closeAndRun(
                            context,
                            () => onOpenQuickJumpTab(0),
                          ),
                        ),
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.square_grid_2x2,
                          title: 'الأجزاء والأحزاب (٣٠)',
                          onTap: () => _closeAndRun(
                            context,
                            () => onOpenQuickJumpTab(1),
                          ),
                        ),
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.compass,
                          title: 'الانتقال المباشر (سورة/آية/صفحة)',
                          onTap: () => _closeAndRun(
                            context,
                            () => onOpenQuickJumpTab(2),
                          ),
                        ),
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.search,
                          title: 'البحث النصي والصوتي',
                          onTap: () => _closeAndRun(context, onOpenSearch),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    MushafSidebarSectionHeader(title: 'القراءة والمتابعة'),
                    MushafSidebarSectionCard(
                      cardBg: cardBg,
                      children: [
                        MushafSidebarTile(
                          icon: bookmarksCount > 0
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.bookmark,
                          iconColor: bookmarksCount > 0
                              ? AppColors.accent
                              : AppColors.primary,
                          title: 'العلامات المرجعية',
                          trailingText: toArabicIndicDigits(bookmarksCount),
                          onTap: () => _closeAndRun(context, onOpenBookmarks),
                        ),
                        if (onOpenNotes != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.doc_text_fill,
                            title: 'ملاحظاتي القرآنية',
                            onTap: () => _closeAndRun(context, onOpenNotes!),
                          ),
                        ],
                        if (onOpenTafsirManager != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.book_solid,
                            title: 'مدير التفاسير',
                            onTap: () =>
                                _closeAndRun(context, onOpenTafsirManager!),
                          ),
                        ],
                        if (onOpenRiwayahPicker != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.book_circle_fill,
                            iconColor: const Color(0xFF7B2D8E),
                            title: 'رواية القراءة الكاملة',
                            trailingText: QuranRiwayahMushafStore
                                    .instance.activeMeta?.rawiNameAr ??
                                'حفص',
                            onTap: () =>
                                _closeAndRun(context, onOpenRiwayahPicker!),
                          ),
                        ],
                        if (onOpenQiraat != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.waveform_path,
                            iconColor: const Color(0xFF7B2D8E),
                            title: 'القراءات العشر التفاعلية',
                            onTap: () => _closeAndRun(context, onOpenQiraat!),
                          ),
                        ],
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.collections_solid,
                          iconColor: AppColors.primary,
                          title: 'مصاحف الشيخ علي النحاس',
                          trailingText: 'قالون',
                          onTap: () {
                            final nav = Navigator.of(context);
                            nav.pop();
                            nav.push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const NahhasMushafsLibraryScreen(),
                              ),
                            );
                          },
                        ),
                        if (activeKhatma != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.checkmark_seal_fill,
                            title: 'تحديث الختمة (ص ${toArabicIndicDigits(currentPage)})',
                            onTap: () => _closeAndRun(context, onSyncKhatma),
                          ),
                        ],
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.chart_bar_alt_fill,
                          title: 'لوحة الإتقان والمراجعة %',
                          onTap: () => _closeAndRun(context, onOpenMasteryLog),
                        ),
                        if (onOpenSmartQuiz != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.sparkles,
                            title: 'الاختبار الذكي للحفظ',
                            onTap: () => _closeAndRun(context, onOpenSmartQuiz!),
                          ),
                        ],
                        if (onOpenMistakeHistory != null) ...[
                          const Divider(height: 1),
                          MushafSidebarTile(
                            icon: CupertinoIcons.exclamationmark_triangle,
                            iconColor: Colors.redAccent,
                            title: 'سجل الأخطاء التاريخي',
                            onTap: () =>
                                _closeAndRun(context, onOpenMistakeHistory!),
                          ),
                        ],
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: isAutoScrollActive
                              ? CupertinoIcons.stop_circle_fill
                              : CupertinoIcons.arrow_down_circle,
                          iconColor: isAutoScrollActive
                              ? Colors.redAccent
                              : AppColors.primary,
                          title: isAutoScrollActive
                              ? 'إيقاف التحرك التلقائي'
                              : 'تشغيل التحرك التلقائي',
                          onTap: () =>
                              _closeAndRun(context, onToggleAutoScroll),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    MushafSidebarSectionHeader(title: 'أدوات إضافية'),
                    MushafSidebarSectionCard(
                      cardBg: cardBg,
                      children: [
                        MushafSidebarTile(
                          icon: CupertinoIcons.info_circle,
                          title: 'دليل ألوان وأحكام التجويد',
                          onTap: () =>
                              _closeAndRun(context, onOpenTajweedGuide),
                        ),
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.doc_text_search,
                          title: 'المصادر العلمية والتراخيص',
                          onTap: () => _closeAndRun(
                            context,
                            () => showMushafSourcesLicensesSheet(context),
                          ),
                        ),
                        const Divider(height: 1),
                        MushafSidebarTile(
                          icon: CupertinoIcons.question_circle,
                          title: 'جولة التعريف السريعة',
                          onTap: () =>
                              _closeAndRun(context, onShowOnboardingTour),
                        ),
                        if (kDebugMode) ...[
                          const Divider(height: 1),
                          ValueListenableBuilder<bool>(
                            valueListenable: QuranVoiceRecitationService
                                .instance
                                .trackingDiagnostics
                                .enabledNotifier,
                            builder: (ctx, diagOn, _) => SwitchListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              secondary: const Icon(
                                CupertinoIcons.ant,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              title: const Text(
                                'تشخيص التتبع (Debug)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              value: diagOn,
                              onChanged: (val) => QuranVoiceRecitationService
                                  .instance
                                  .trackingDiagnostics
                                  .setEnabled(val),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
