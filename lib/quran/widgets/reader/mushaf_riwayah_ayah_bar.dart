import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Top compact status banner shown inside the standalone Riwayah reader
/// identifying the active Riwayah, verse-counting school, exact layout tier,
/// and 1-tap controls for Tasmee, switching Riwayah, or returning to Hafs.
class RiwayahStatusBanner extends StatelessWidget {
  final RiwayahMushafMeta meta;
  final MushafPaperTheme paper;
  final bool isTasmeeActive;
  final VoidCallback onToggleTasmee;
  final VoidCallback onChangeRiwayah;
  final VoidCallback onReturnToHafs;

  const RiwayahStatusBanner({
    super.key,
    required this.meta,
    required this.paper,
    required this.isTasmeeActive,
    required this.onToggleTasmee,
    required this.onChangeRiwayah,
    required this.onReturnToHafs,
  });

  @override
  Widget build(BuildContext context) {
    final accent = paper.accentColor;
    final warningBg = meta.isPrintedPageMatched
        ? accent.withValues(alpha: paper.isDark ? 0.14 : 0.08)
        : Colors.amber.withValues(alpha: paper.isDark ? 0.16 : 0.13);
    final borderColor = meta.isPrintedPageMatched
        ? accent.withValues(alpha: 0.30)
        : Colors.amber.withValues(alpha: 0.45);

    return Container(
      margin: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            meta.isPrintedPageMatched
                ? CupertinoIcons.book_circle_fill
                : CupertinoIcons.info_circle_fill,
            size: 16,
            color: meta.isPrintedPageMatched
                ? accent
                : (paper.isDark ? Colors.amber.shade300 : Colors.amber.shade800),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'مصحف ${meta.titleAr}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: paper.inkColor,
                  ),
                ),
                Text(
                  meta.layoutNoteAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: meta.isPrintedPageMatched
                        ? paper.inkColor.withValues(alpha: 0.72)
                        : (paper.isDark
                            ? Colors.amber.shade200
                            : Colors.amber.shade900),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isTasmeeActive ? 'إغلاق التسميع' : 'تسميع ومراجعة',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
            onPressed: onToggleTasmee,
            icon: Icon(
              isTasmeeActive
                  ? CupertinoIcons.mic_circle_fill
                  : CupertinoIcons.mic_circle,
              size: 20,
              color: isTasmeeActive ? AppColors.primary : accent,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              minimumSize: const Size(0, 26),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: accent,
            ),
            onPressed: onChangeRiwayah,
            child: const Text(
              'الروايات',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 2),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              minimumSize: const Size(0, 26),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: accent.withValues(alpha: 0.16),
              foregroundColor: accent,
            ),
            onPressed: onReturnToHafs,
            child: const Text(
              'حفص',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Decorative Surah banner using the active Riwayah's exact ayah count.
class RiwayahSurahHeaderBanner extends StatelessWidget {
  final int surahNumber;
  final int riwayahAyahCount;
  final MushafPaperTheme paperTheme;
  final VoidCallback? onInfoTap;

  const RiwayahSurahHeaderBanner({
    super.key,
    required this.surahNumber,
    required this.riwayahAyahCount,
    required this.paperTheme,
    this.onInfoTap,
  });

  @override
  Widget build(BuildContext context) {
    final placeLabel = QuranSurahMetadata.isMakkah(surahNumber) ? 'مكية' : 'مدنية';
    final countLabel =
        '${toArabicIndicDigits(riwayahAyahCount)} ${QuranSurahMetadata.ayahUnit(riwayahAyahCount)}';

    return InkWell(
      onTap: onInfoTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(top: 2, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: paperTheme.bannerBgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: paperTheme.borderColor.withValues(alpha: 0.78),
            width: 1.1,
          ),
        ),
        child: Row(
          children: [
            _HeaderChip(label: placeLabel, paper: paperTheme),
            Expanded(
              child: Text(
                'سورة ${QuranSurahMetadata.nameAr(surahNumber)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: paperTheme.inkColor,
                ),
              ),
            ),
            _HeaderChip(label: countLabel, paper: paperTheme),
          ],
        ),
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  final String label;
  final MushafPaperTheme paper;
  const _HeaderChip({required this.label, required this.paper});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: paper.accentColor.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: paper.inkColor.withValues(alpha: 0.85),
          ),
        ),
      );
}

/// Bottom action bar displayed when an ayah is tapped inside the Riwayah canvas.
class RiwayahAyahActionBar extends StatelessWidget {
  final RiwayahMushafMeta meta;
  final RiwayahAyah ayah;
  final MushafPaperTheme paper;
  final bool isPlaying;
  final bool isLoadingAudio;
  final bool isBookmarked;
  final String repeatLabel;
  final double playbackSpeed;
  final double? surahDownloadProgress;
  final String? audioError;
  final VoidCallback onToggleAudio;
  final VoidCallback onCycleRepeat;
  final VoidCallback onCycleSpeed;
  final VoidCallback onDownloadSurahAudio;
  final VoidCallback onToggleBookmark;
  final VoidCallback onAddNote;
  final VoidCallback onOpenTafsir;
  final VoidCallback onOpenIrab;
  final VoidCallback onOpenGharib;
  final VoidCallback onOpenQiraat;
  final VoidCallback onClose;

  const RiwayahAyahActionBar({
    super.key,
    required this.meta,
    required this.ayah,
    required this.paper,
    required this.isPlaying,
    required this.isLoadingAudio,
    required this.isBookmarked,
    required this.repeatLabel,
    required this.playbackSpeed,
    required this.surahDownloadProgress,
    required this.audioError,
    required this.onToggleAudio,
    required this.onCycleRepeat,
    required this.onCycleSpeed,
    required this.onDownloadSurahAudio,
    required this.onToggleBookmark,
    required this.onAddNote,
    required this.onOpenTafsir,
    required this.onOpenIrab,
    required this.onOpenGharib,
    required this.onOpenQiraat,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final bg = paper.isDark ? const Color(0xFF1F2B26) : Colors.white;
    final hafsDiffers = ayah.hafsAyahNumbers.length != 1 ||
        ayah.hafsAyahNumbers.first != ayah.number;
    final hafsLabel = ayah.hafsAyahNumbers.map(toArabicIndicDigits).join('، ');

    return Material(
      elevation: 8,
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: paper.accentColor.withValues(alpha: 0.28),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'سورة ${QuranSurahMetadata.nameAr(ayah.surah)} • آية ${toArabicIndicDigits(ayah.number)} (${meta.rawiNameAr})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: paper.inkColor,
                        ),
                      ),
                      if (hafsDiffers)
                        Text(
                          'عدّ ${meta.countingSchoolAr} • تقابل في حفص: آية $hafsLabel',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: paper.accentColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isBookmarked ? 'إزالة العلامة' : 'علامة مرجعية',
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggleBookmark,
                  icon: Icon(
                    isBookmarked
                        ? CupertinoIcons.bookmark_fill
                        : CupertinoIcons.bookmark,
                    size: 18,
                    color: isBookmarked ? AppColors.accent : paper.accentColor,
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClose,
                  icon: const Icon(CupertinoIcons.xmark_circle_fill, size: 20),
                ),
              ],
            ),
            if (audioError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  audioError!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (surahDownloadProgress != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: LinearProgressIndicator(value: surahDownloadProgress),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onToggleAudio,
                    icon: isLoadingAudio
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            isPlaying
                                ? CupertinoIcons.stop_fill
                                : CupertinoIcons.play_fill,
                            size: 14,
                          ),
                    label: Text(
                      isPlaying
                          ? 'إيقاف (${meta.rawiNameAr})'
                          : 'استماع (${meta.rawiNameAr})',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.book,
                    label: 'التفسير',
                    onTap: onOpenTafsir,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.textformat_abc,
                    label: 'الإعراب',
                    onTap: onOpenIrab,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.sparkles,
                    label: 'غريب ومتشابهات',
                    onTap: onOpenGharib,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.waveform_path_ecg,
                    label: 'القراءات',
                    onTap: onOpenQiraat,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.repeat,
                    label: repeatLabel,
                    onTap: onCycleRepeat,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.speedometer,
                    label: '${playbackSpeed.toStringAsFixed(playbackSpeed == 1.0 ? 0 : 2)}×',
                    onTap: onCycleSpeed,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.cloud_download,
                    label: 'حفظ السورة',
                    onTap: onDownloadSurahAudio,
                  ),
                  const SizedBox(width: 5),
                  _ActionChipButton(
                    icon: CupertinoIcons.pencil_ellipsis_rectangle,
                    label: 'ملاحظة',
                    onTap: onAddNote,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 13.5),
      label: Text(label, style: const TextStyle(fontSize: 11)),
    );
  }
}
