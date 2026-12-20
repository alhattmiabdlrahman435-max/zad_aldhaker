import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show MushafEdition;
import '../../../ramadan/models/ramadan_models.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../sanaa_mushaf_chrome.dart'
    show showTajweedGuideSheet, toArabicIndicDigits;
import 'mushaf_sources_licenses_sheet.dart';

/// Full-width Modal Bottom Sheet for Mushaf appearance, reading mode,
/// edition, font size, and auto-scroll settings without text clipping.
Future<void> showMushafSettingsBottomSheet({
  required BuildContext context,
  required QuranReaderSettings initialSettings,
  required int currentPage,
  required KhatmaPlan? activeKhatma,
  required ValueChanged<QuranReaderSettings> onSettingsChanged,
  required ValueChanged<int> onSyncKhatma,
  bool isAutoScrollActive = false,
  VoidCallback? onToggleAutoScroll,
  VoidCallback? onOpenMasteryLog,
  VoidCallback? onShowOnboardingTour,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    barrierColor: Colors.black26,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafSettingsSheetBody(
      initialSettings: initialSettings,
      currentPage: currentPage,
      activeKhatma: activeKhatma,
      onSettingsChanged: onSettingsChanged,
      onSyncKhatma: onSyncKhatma,
      isAutoScrollActive: isAutoScrollActive,
      onToggleAutoScroll: onToggleAutoScroll,
      onOpenMasteryLog: onOpenMasteryLog,
      onShowOnboardingTour: onShowOnboardingTour,
    ),
  );
}

class _MushafSettingsSheetBody extends StatefulWidget {
  final QuranReaderSettings initialSettings;
  final int currentPage;
  final KhatmaPlan? activeKhatma;
  final ValueChanged<QuranReaderSettings> onSettingsChanged;
  final ValueChanged<int> onSyncKhatma;
  final bool isAutoScrollActive;
  final VoidCallback? onToggleAutoScroll;
  final VoidCallback? onOpenMasteryLog;
  final VoidCallback? onShowOnboardingTour;

  const _MushafSettingsSheetBody({
    required this.initialSettings,
    required this.currentPage,
    required this.activeKhatma,
    required this.onSettingsChanged,
    required this.onSyncKhatma,
    this.isAutoScrollActive = false,
    this.onToggleAutoScroll,
    this.onOpenMasteryLog,
    this.onShowOnboardingTour,
  });

  @override
  State<_MushafSettingsSheetBody> createState() =>
      _MushafSettingsSheetBodyState();
}

class _MushafSettingsSheetBodyState extends State<_MushafSettingsSheetBody> {
  late QuranReaderSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
  }

  void _apply(QuranReaderSettings next) {
    setState(() => _settings = next);
    widget.onSettingsChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF212E29) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.80,
        ),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'مظهر المصحف وإعدادات القراءة',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(CupertinoIcons.xmark_circle_fill),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'لون ورق المصحف',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 54,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: MushafPaperTheme.values.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final theme = MushafPaperTheme.values[idx];
                            final selected = _settings.paperTheme == theme;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _apply(
                                _settings.copyWith(paperTheme: theme),
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.paperColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.accent
                                        : theme.borderColor.withValues(
                                            alpha: 0.5,
                                          ),
                                    width: selected ? 2.2 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      selected
                                          ? CupertinoIcons.checkmark_circle_fill
                                          : CupertinoIcons.circle,
                                      size: 17,
                                      color: selected
                                          ? AppColors.accent
                                          : theme.accentColor,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      theme.labelAr,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: theme.inkColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'نمط العرض',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<QuranReadingMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: QuranReadingMode.mushafPage,
                            icon: Icon(CupertinoIcons.book_fill, size: 16),
                            label: Text(
                              'صفحات المصحف (٦٠٤)',
                              maxLines: 1,
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                          ButtonSegment(
                            value: QuranReadingMode.surahList,
                            icon: Icon(CupertinoIcons.list_bullet, size: 16),
                            label: Text(
                              'قائمة السور',
                              maxLines: 1,
                              style: TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ],
                        selected: {_settings.readingMode},
                        onSelectionChanged: (sel) => _apply(
                          _settings.copyWith(readingMode: sel.first),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          children: [
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'مصحف التجويد الملون',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              value: _settings.isTajweed,
                              onChanged: (val) =>
                                  _apply(_settings.copyWith(isTajweed: val)),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () => showTajweedGuideSheet(context),
                                icon: const Icon(
                                  CupertinoIcons.info_circle,
                                  size: 16,
                                ),
                                label: const Text('دليل ألوان وأحكام التجويد'),
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: () =>
                                    showMushafSourcesLicensesSheet(context),
                                icon: const Icon(
                                  CupertinoIcons.doc_text_search,
                                  size: 16,
                                ),
                                label: const Text('المصادر العلمية والتراخيص'),
                              ),
                            ),
                            const Divider(height: 6),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'الترجمة الإنجليزية مع التفسير',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              value: _settings.showTranslationInSheet,
                              onChanged: (val) => _apply(
                                _settings.copyWith(
                                  showTranslationInSheet: val,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'طبعة مصحف المدينة النبوية',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<MushafEdition>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: MushafEdition.edition2003,
                            label: Text('طبعة ١٤٢٣هـ (٢٠٠٣)'),
                          ),
                          ButtonSegment(
                            value: MushafEdition.edition1985,
                            label: Text('طبعة ١٤٠٥هـ (١٩٨٥)'),
                          ),
                        ],
                        selected: {_settings.edition},
                        onSelectionChanged: (sel) =>
                            _apply(_settings.copyWith(edition: sel.first)),
                      ),
                      if (_settings.readingMode ==
                          QuranReadingMode.surahList) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'حجم خط قائمة السور',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              toArabicIndicDigits(_settings.listFontSize.round()),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: _settings.listFontSize,
                          min: 18,
                          max: 38,
                          divisions: 20,
                          onChanged: (val) =>
                              _apply(_settings.copyWith(listFontSize: val)),
                        ),
                      ],
                      if (widget.activeKhatma != null) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            widget.onSyncKhatma(widget.currentPage);
                          },
                          icon: const Icon(
                            CupertinoIcons.checkmark_seal_fill,
                            size: 18,
                          ),
                          label: Text(
                            'تحديث الختمة إلى صفحة ${toArabicIndicDigits(widget.currentPage)}',
                          ),
                        ),
                      ],
                      if (widget.onToggleAutoScroll != null) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            widget.onToggleAutoScroll!();
                          },
                          icon: Icon(
                            widget.isAutoScrollActive
                                ? CupertinoIcons.stop_circle
                                : CupertinoIcons.play_circle,
                            size: 18,
                          ),
                          label: Text(
                            widget.isAutoScrollActive
                                ? 'إيقاف التحرك التلقائي'
                                : 'تشغيل التحرك التلقائي وحساب الوقت',
                          ),
                        ),
                      ],
                    ],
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
