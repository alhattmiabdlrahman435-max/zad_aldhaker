import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber;
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_notes_store.dart';
import '../../services/quran_similarity_service.dart';
import '../../services/quran_tafsir_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import '../sheets/mushaf_note_editor_sheet.dart';

/// Compact floating contextual menu displayed when an Ayah is selected,
/// offering 6 primary actions in a balanced 2x3 RTL grid:
/// `تشغيل`, `التفسير`, `التجويد`, `علامة`, `غريب ومتشابهات`, `نسخ` (+ `+ إلحاق`).
class AyahContextMenu extends StatelessWidget {
  final MushafPaperTheme paper;
  final int surah;
  final int ayah;
  final bool isBookmarked;
  final VoidCallback onPlayAyah;
  final VoidCallback onOpenTafsir;
  final VoidCallback onOpenTajweed;
  final VoidCallback onOpenGharib;
  final VoidCallback? onOpenWordCard;
  final ValueChanged<QuranBookmark> onToggleBookmark;
  final VoidCallback onClose;

  const AyahContextMenu({
    super.key,
    required this.paper,
    required this.surah,
    required this.ayah,
    required this.isBookmarked,
    required this.onPlayAyah,
    required this.onOpenTafsir,
    required this.onOpenTajweed,
    required this.onOpenGharib,
    this.onOpenWordCard,
    required this.onToggleBookmark,
    required this.onClose,
  });

  Future<void> _copySingle(BuildContext context) async {
    await QuranCopyAccumulator.instance.copySingleAyah(surah, ayah);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم نسخ الآية ${toArabicIndicDigits(ayah)} من سورة ${QuranSurahMetadata.nameAr(surah)}',
        ),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _appendCopy(BuildContext context) async {
    final acc = QuranCopyAccumulator.instance;
    acc.appendAyah(surah, ayah);
    await acc.copyAllToClipboard();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'أُلحقت الآية للنسخ التراكمي (${toArabicIndicDigits(acc.count)} آيات)',
        ),
        backgroundColor: AppColors.accent,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasSajda = QuranTafsirService.isSajda(surah, ayah);
    final cardColor = paper.isDark
        ? paper.bannerBgColor.withValues(alpha: 0.98)
        : Colors.white.withValues(alpha: 0.98);
    final tileBg = paper.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : paper.paperColor.withValues(alpha: 0.9);
    final fg = paper.isDark ? paper.accentColor : AppColors.primary;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: cardColor,
        elevation: 10,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: paper.borderColor.withValues(alpha: 0.65),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: fg.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      CupertinoIcons.book_fill,
                      size: 14,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'سورة ${QuranSurahMetadata.nameAr(surah)} • آية ${toArabicIndicDigits(ayah)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: paper.inkColor,
                            ),
                          ),
                        ),
                        if (hasSajda) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'سجدة ۩',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onOpenWordCard != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          onClose();
                          onOpenWordCard!();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: fg.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'بطاقة الكلمة',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                        ),
                      ),
                    ),
                  _AyahNoteBadgeButton(
                    surah: surah,
                    ayah: ayah,
                    color: fg,
                    onPressed: () {
                      onClose();
                      showMushafNoteEditorSheet(
                        context: context,
                        surah: surah,
                        ayah: ayah,
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: onClose,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: paper.inkColor.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ContextActionTile(
                      bg: tileBg,
                      border: paper.borderColor,
                      icon: CupertinoIcons.play_circle_fill,
                      iconColor: fg,
                      textColor: paper.inkColor,
                      label: 'تشغيل',
                      onTap: onPlayAyah,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ContextActionTile(
                      bg: tileBg,
                      border: paper.borderColor,
                      icon: CupertinoIcons.book_fill,
                      iconColor: fg,
                      textColor: paper.inkColor,
                      label: 'التفسير',
                      onTap: onOpenTafsir,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ContextActionTile(
                      bg: tileBg,
                      border: paper.borderColor,
                      icon: CupertinoIcons.color_filter,
                      iconColor: fg,
                      textColor: paper.inkColor,
                      label: 'التجويد',
                      onTap: onOpenTajweed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _ContextActionTile(
                      bg: tileBg,
                      border: paper.borderColor,
                      icon: isBookmarked
                          ? CupertinoIcons.bookmark_fill
                          : CupertinoIcons.bookmark,
                      iconColor: isBookmarked ? AppColors.accent : fg,
                      textColor: paper.inkColor,
                      label: isBookmarked ? 'محفوظة' : 'علامة',
                      onTap: () {
                        final excerpt =
                            QuranTafsirService.getArabicAyahText(surah, ayah) ??
                            '';
                        onToggleBookmark(
                          QuranBookmark(
                            surahNumber: surah,
                            ayahNumber: ayah,
                            pageNumber: getPageNumber(surah, ayah),
                            surahNameAr: QuranSurahMetadata.nameAr(surah),
                            excerpt: excerpt,
                            createdAt: DateTime.now(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ContextActionTile(
                      bg: tileBg,
                      border: paper.borderColor,
                      icon: CupertinoIcons.sparkles,
                      iconColor: AppColors.accent,
                      textColor: paper.inkColor,
                      label: 'غريب ومتشابهات',
                      onTap: onOpenGharib,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ContextActionTile(
                      bg: tileBg,
                      border: paper.borderColor,
                      icon: CupertinoIcons.doc_on_doc,
                      iconColor: fg,
                      textColor: paper.inkColor,
                      label: 'نسخ',
                      onTap: () => _copySingle(context),
                      onLongPress: () => _appendCopy(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AyahNoteBadgeButton extends StatelessWidget {
  final int surah;
  final int ayah;
  final Color color;
  final VoidCallback onPressed;

  const _AyahNoteBadgeButton({
    required this.surah,
    required this.ayah,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: QuranNotesStore.instance.notesChangedNotifier,
      builder: (ctx, _, _) {
        final count = QuranNotesStore.instance.cachedNoteCountForAyah(
          surah,
          ayah,
        );
        return IconButton(
          tooltip: count > 0
              ? 'ملاحظات الآية (${toArabicIndicDigits(count)})'
              : 'إضافة ملاحظة',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          onPressed: onPressed,
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                CupertinoIcons.pencil_ellipsis_rectangle,
                size: 18,
                color: color,
              ),
              if (count > 0)
                Positioned(
                  top: -4,
                  right: -5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      toArabicIndicDigits(count),
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ContextActionTile extends StatelessWidget {
  final Color bg;
  final Color border;
  final IconData icon;
  final Color iconColor;
  final Color textColor;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ContextActionTile({
    required this.bg,
    required this.border,
    required this.icon,
    required this.iconColor,
    required this.textColor,
    required this.label,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border.withValues(alpha: 0.28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
