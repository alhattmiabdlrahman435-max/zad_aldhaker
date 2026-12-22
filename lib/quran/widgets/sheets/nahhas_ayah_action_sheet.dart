import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getVerse;

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_bookmarks_store.dart';
import '../../services/nahhas_qiraat_decoder.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import '../reader/nahhas_audio_widgets.dart';
import 'nahhas_ayah_sheet_boxes.dart';
import 'nahhas_bookmarks_sheet.dart';
import 'nahhas_comparative_audio_sheet.dart';
import 'nahhas_notes_sheet.dart';
import 'nahhas_riwayah_tafsir_sheet.dart';

/// Verified Quranpedia Qalun ayah-by-ayah audio base URL (audited in Report 23).
const String kQaloonAudioBaseUrl = 'https://files.quranpedia.net/recitations/257';

String qaloonAudioUrlForAyah(int surah, int ayah) {
  final s = surah.clamp(1, 114).toString().padLeft(3, '0');
  final a = ayah.clamp(1, 286).toString().padLeft(3, '0');
  return '$kQaloonAudioBaseUrl/$s$a.mp3';
}

/// Interactive Ayah action sheet strictly for Section 3 (Ali Al-Nahhas Mushafs).
/// Supports in-sheet Previous/Next Ayah navigation without closing the modal.
Future<void> showNahhasAyahActionSheet({
  required BuildContext context,
  required int surah,
  required int ayah,
  required int pdfPage,
  required void Function(int targetSurah, int targetAyah) onJumpToAyah,
  int? ayahMadani,
  List<NahhasMarginNote> nahhasMarginNotes = const [],
  List<NahhasMarginNote> Function(int surah, int ayahMadani)? marginsResolver,
  NahhasAyahRectsData? ayahRects,
  NahhasAyahObject? ayahObject,
  String mushafId = 'qaloon',
  String mushafTitle = 'مصحف قالون للشيخ علي النحاس',
  String rawiLabel = 'قالون',
  List<int> rawiIndices = const [1],
}) async {
  await NahhasBookmarksStore.instance.ensureLoaded();
  await NahhasQiraatDecoder.instance.ensureLoaded();

  var curSurah = surah;
  var curAyah = ayah;
  var curAyahMadani = ayahMadani ?? ayah;
  var curPdfPage = pdfPage;
  var curObj = ayahObject ??
      NahhasAyahObject(
        surah: curSurah,
        ayahMadani: curAyahMadani,
        ayahKufi: curAyah,
        rects: const [],
      );
  var curMargins = nahhasMarginNotes;

  if (!context.mounted) return;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bg = isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1);
  final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;
  final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  final mutedColor =
      isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final surahName = QuranSurahMetadata.nameAr(curSurah);
        final verseText = getVerse(curSurah, curAyah);
        final qiraatDiffs =
            NahhasQiraatDecoder.instance.diffsForAyah(curSurah, curAyah);
        final coloredBm = NahhasBookmarksStore.instance.findBookmark(
          surah: curSurah,
          ayahKufi: curAyah,
          mushafId: mushafId,
        );
        final bmCat = coloredBm != null
            ? NahhasBookmarksStore.instance.categoryById(coloredBm.categoryId)
            : null;
        final prevAdj = findNahhasAdjacentAyah(
          rects: ayahRects,
          surah: curSurah,
          ayahKufi: curAyah,
          delta: -1,
        );
        final nextAdj = findNahhasAdjacentAyah(
          rects: ayahRects,
          surah: curSurah,
          ayahKufi: curAyah,
          delta: 1,
        );

        void moveTo(NahhasAdjacentAyah adj) {
          final o = adj.ayahObject;
          setModalState(() {
            curSurah = o.surah;
            curAyah = o.ayahKufi;
            curAyahMadani = o.ayahMadani;
            curPdfPage = adj.pageNumber;
            curObj = o;
            curMargins = marginsResolver != null
                ? marginsResolver(o.surah, o.ayahMadani)
                : const [];
          });
          onJumpToAyah(o.surah, o.ayahKufi);
        }

        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: mutedColor.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.book_circle_fill,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'سورة $surahName • الآية ${toArabicIndicDigits(curAyahMadani)}'
                            '${curAyahMadani != curAyah ? ' (كوفي ${toArabicIndicDigits(curAyah)})' : ''}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ),
                        Text(
                          'ص ${toArabicIndicDigits(curPdfPage)}',
                          style: TextStyle(fontSize: 12, color: mutedColor),
                        ),
                      ],
                    ),
                    if (ayahRects != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('nahhas_sheet_prev_ayah_btn'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                              ),
                              onPressed:
                                  prevAdj == null ? null : () => moveTo(prevAdj),
                              icon: const Icon(CupertinoIcons.chevron_right, size: 15),
                              label: const Text(
                                'الآية السابقة',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('nahhas_sheet_next_ayah_btn'),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                              ),
                              onPressed:
                                  nextAdj == null ? null : () => moveTo(nextAdj),
                              icon: const Icon(CupertinoIcons.chevron_left, size: 15),
                              label: const Text(
                                'الآية التالية',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Text(
                        verseText,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'UthmanicHafs',
                          fontSize: 18,
                          height: 1.8,
                          color: textColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    NahhasThreeModeAudioRow(
                      pdfPage: curPdfPage,
                      surah: curSurah,
                      ayahObject: curObj,
                      ayahRects: ayahRects,
                      onCloseSheet: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(13),
                      child: InkWell(
                        key: const Key('nahhas_ayah_compare_audio_btn'),
                        borderRadius: BorderRadius.circular(13),
                        onTap: () {
                          final obj = curObj;
                          final txt = verseText;
                          Navigator.of(ctx).pop();
                          unawaited(
                            showNahhasComparativeAudioSheet(
                              context: context,
                              ayahObject: obj,
                              verseText: txt,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: const Color(0xFFB4842E)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                CupertinoIcons.waveform_path_ecg,
                                size: 17,
                                color: Color(0xFFB4842E),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'الاستماع المقارن بالروايات العشرين',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.55,
                      children: [
                        buildNahhasAyahActionTile(
                          key: const Key('nahhas_ayah_tafsir_btn'),
                          icon: CupertinoIcons.book_fill,
                          iconColor: const Color(0xFF174C3C),
                          label: 'توجيه الرواية',
                          cardBg: cardBg,
                          textColor: textColor,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            unawaited(showNahhasRiwayahTafsirSheet(
                              context: context, surah: curSurah, surahName: surahName,
                              ayahKufi: curAyah, ayahDisplay: curAyahMadani,
                              verseText: verseText, mushafTitle: mushafTitle,
                              rawiLabel: rawiLabel, rawiIndices: rawiIndices,
                              marginNotes: curMargins, qiraatDiffs: qiraatDiffs,
                              initialTab: 0,
                            ));
                          },
                        ),
                        buildNahhasAyahActionTile(
                          key: const Key('nahhas_ayah_gharib_btn'),
                          icon: CupertinoIcons.sparkles,
                          iconColor: const Color(0xFFB4842E),
                          label: 'التفسير والمعاني',
                          cardBg: cardBg,
                          textColor: textColor,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            unawaited(showNahhasRiwayahTafsirSheet(
                              context: context, surah: curSurah, surahName: surahName,
                              ayahKufi: curAyah, ayahDisplay: curAyahMadani,
                              verseText: verseText, mushafTitle: mushafTitle,
                              rawiLabel: rawiLabel, rawiIndices: rawiIndices,
                              marginNotes: curMargins, qiraatDiffs: qiraatDiffs,
                              initialTab: 2,
                            ));
                          },
                        ),
                        buildNahhasAyahActionTile(
                          key: const Key('nahhas_ayah_irab_btn'),
                          icon: CupertinoIcons.textformat_abc,
                          iconColor: const Color(0xFF1E56A0),
                          label: 'الإعراب والنحو',
                          cardBg: cardBg,
                          textColor: textColor,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            unawaited(showNahhasRiwayahTafsirSheet(
                              context: context, surah: curSurah, surahName: surahName,
                              ayahKufi: curAyah, ayahDisplay: curAyahMadani,
                              verseText: verseText, mushafTitle: mushafTitle,
                              rawiLabel: rawiLabel, rawiIndices: rawiIndices,
                              marginNotes: curMargins, qiraatDiffs: qiraatDiffs,
                              initialTab: 1,
                            ));
                          },
                        ),
                        buildNahhasAyahActionTile(
                          key: const Key('nahhas_ayah_bookmark_btn'),
                          icon: bmCat != null
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.bookmark,
                          iconColor: const Color(0xFFDC2626),
                          label: bmCat != null ? bmCat.nameAr : 'علامة ملونة',
                          cardBg: cardBg,
                          textColor: textColor,
                          onTap: () async {
                            await showNahhasBookmarkCategoryPicker(
                              context: ctx,
                              surah: curSurah,
                              ayahKufi: curAyah,
                              ayahMadani: curAyahMadani,
                              pageNumber: curPdfPage,
                              mushafId: mushafId,
                              verseText: verseText,
                            );
                            setModalState(() {});
                          },
                        ),
                        buildNahhasAyahActionTile(
                          key: const Key('nahhas_ayah_note_btn'),
                          icon: CupertinoIcons.pencil_ellipsis_rectangle,
                          iconColor: const Color(0xFF0D9488),
                          label: 'ملاحظة',
                          cardBg: cardBg,
                          textColor: textColor,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            unawaited(showNahhasNoteEditorSheet(
                              context: context,
                              surah: curSurah,
                              ayahKufi: curAyah,
                              ayahMadani: curAyahMadani,
                              pageNumber: curPdfPage,
                            ));
                          },
                        ),
                        buildNahhasAyahActionTile(
                          key: const Key('nahhas_ayah_copy_btn'),
                          icon: CupertinoIcons.doc_on_doc,
                          iconColor: const Color(0xFF6D28D9),
                          label: 'نسخ الآية',
                          cardBg: cardBg,
                          textColor: textColor,
                          onTap: () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text: '$verseText ﴿$surahName: $curAyah﴾',
                              ),
                            );
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'تم نسخ نص الآية',
                                  textDirection: TextDirection.rtl,
                                ),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    if (curMargins.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      buildNahhasMarginsBox(
                        notes: curMargins,
                        ayahText: verseText,
                        mushafTitle: mushafTitle,
                        rawiLabel: rawiLabel,
                        cardBg: cardBg,
                        textColor: textColor,
                        mutedColor: mutedColor,
                        isDark: isDark,
                      ),
                    ],
                    if (qiraatDiffs.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      buildNahhasQiraatComparisonBox(
                        diffs: qiraatDiffs,
                        ayahText: verseText,
                        rawiLabel: rawiLabel,
                        rawiIndices: rawiIndices,
                        cardBg: cardBg,
                        textColor: textColor,
                        mutedColor: mutedColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
