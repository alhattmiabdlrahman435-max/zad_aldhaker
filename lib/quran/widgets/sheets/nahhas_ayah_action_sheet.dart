import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber, getVerse;

import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_qiraat_decoder.dart';
import '../../services/quran_storage_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import '../reader/nahhas_audio_widgets.dart';
import 'mushaf_note_editor_sheet.dart';
import 'nahhas_riwayah_tafsir_sheet.dart';

/// Verified Quranpedia Qalun ayah-by-ayah audio base URL (audited in Report 23).
const String kQaloonAudioBaseUrl = 'https://files.quranpedia.net/recitations/257';

String qaloonAudioUrlForAyah(int surah, int ayah) {
  final s = surah.clamp(1, 114).toString().padLeft(3, '0');
  final a = ayah.clamp(1, 286).toString().padLeft(3, '0');
  return '$kQaloonAudioBaseUrl/$s$a.mp3';
}

/// Interactive Ayah action sheet strictly for Section 3 (Ali Al-Nahhas Mushafs).
/// Displays Qaloon Shatibiyyah/Tayyibah margin notes, Ten Qira'at comparison
/// (highlighting Qaloon `r[1]`), Qalun audio, Tafsir/I'rab, Gharib/Mutashabihat,
/// Notes, Bookmark, and Copy.
Future<void> showNahhasAyahActionSheet({
  required BuildContext context,
  required int surah,
  required int ayah,
  required int pdfPage,
  required void Function(int targetSurah, int targetAyah) onJumpToAyah,
  int? ayahMadani,
  List<NahhasMarginNote> nahhasMarginNotes = const [],
  NahhasAyahRectsData? ayahRects,
  NahhasAyahObject? ayahObject,
  String mushafTitle = 'مصحف قالون للشيخ علي النحاس',
  String rawiLabel = 'قالون',
  List<int> rawiIndices = const [1],
}) async {
  final surahName = QuranSurahMetadata.nameAr(surah);
  final verseText = getVerse(surah, ayah);
  final bookmarks = await QuranStorageService.loadBookmarks();
  await NahhasQiraatDecoder.instance.ensureLoaded();
  final qiraatDiffs = NahhasQiraatDecoder.instance.diffsForAyah(surah, ayah);
  final bookmarkKey = '$surah:$ayah';
  bool isBookmarked = bookmarks.any((b) => b.key == bookmarkKey);
  final resolvedObj = ayahObject ??
      NahhasAyahObject(
        surah: surah,
        ayahMadani: ayahMadani ?? ayah,
        ayahKufi: ayah,
        rects: const [],
      );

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
      builder: (ctx, setModalState) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.84,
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
                  const SizedBox(height: 12),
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
                          'سورة $surahName • الآية ${toArabicIndicDigits(ayahMadani ?? ayah)}'
                          '${ayahMadani != null && ayahMadani != ayah ? ' (كوفي ${toArabicIndicDigits(ayah)})' : ''}',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                      Text(
                        'ص ${toArabicIndicDigits(pdfPage)}',
                        style: TextStyle(fontSize: 12, color: mutedColor),
                      ),
                    ],
                  ),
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
                        fontSize: 17.5,
                        height: 1.8,
                        color: textColor,
                      ),
                    ),
                  ),
                  if (nahhasMarginNotes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildNahhasMarginsBox(
                      notes: nahhasMarginNotes,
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
                    _buildQiraatComparisonBox(
                      diffs: qiraatDiffs,
                      ayahText: verseText,
                      rawiLabel: rawiLabel,
                      rawiIndices: rawiIndices,
                      cardBg: cardBg,
                      textColor: textColor,
                      mutedColor: mutedColor,
                    ),
                  ],
                  const SizedBox(height: 12),
                  NahhasThreeModeAudioRow(
                    pdfPage: pdfPage,
                    surah: surah,
                    ayahObject: resolvedObj,
                    ayahRects: ayahRects,
                    onCloseSheet: () => Navigator.of(ctx).pop(),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _actionButton(
                        key: const Key('nahhas_ayah_tafsir_btn'),
                        icon: CupertinoIcons.book_fill,
                        label: 'توجيه الرواية',
                        cardBg: cardBg,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          unawaited(showNahhasRiwayahTafsirSheet(
                            context: context, surah: surah, surahName: surahName,
                            ayahKufi: ayah, ayahDisplay: ayahMadani ?? ayah,
                            verseText: verseText, mushafTitle: mushafTitle,
                            rawiLabel: rawiLabel, rawiIndices: rawiIndices,
                            marginNotes: nahhasMarginNotes, qiraatDiffs: qiraatDiffs,
                            initialTab: 0,
                          ));
                        },
                      ),
                      _actionButton(
                        key: const Key('nahhas_ayah_irab_btn'),
                        icon: CupertinoIcons.textformat_abc,
                        label: 'الإعراب والنحو',
                        cardBg: cardBg,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          unawaited(showNahhasRiwayahTafsirSheet(
                            context: context, surah: surah, surahName: surahName,
                            ayahKufi: ayah, ayahDisplay: ayahMadani ?? ayah,
                            verseText: verseText, mushafTitle: mushafTitle,
                            rawiLabel: rawiLabel, rawiIndices: rawiIndices,
                            marginNotes: nahhasMarginNotes, qiraatDiffs: qiraatDiffs,
                            initialTab: 1,
                          ));
                        },
                      ),
                      _actionButton(
                        key: const Key('nahhas_ayah_gharib_btn'),
                        icon: CupertinoIcons.sparkles,
                        label: 'التفسير والمعاني',
                        cardBg: cardBg,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          unawaited(showNahhasRiwayahTafsirSheet(
                            context: context, surah: surah, surahName: surahName,
                            ayahKufi: ayah, ayahDisplay: ayahMadani ?? ayah,
                            verseText: verseText, mushafTitle: mushafTitle,
                            rawiLabel: rawiLabel, rawiIndices: rawiIndices,
                            marginNotes: nahhasMarginNotes, qiraatDiffs: qiraatDiffs,
                            initialTab: 2,
                          ));
                        },
                      ),
                      _actionButton(
                        key: const Key('nahhas_ayah_note_btn'),
                        icon: CupertinoIcons.pencil_ellipsis_rectangle,
                        label: 'إضافة ملاحظة',
                        cardBg: cardBg,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          unawaited(
                            showMushafNoteEditorSheet(
                              context: context,
                              surah: surah,
                              ayah: ayah,
                            ),
                          );
                        },
                      ),
                      _actionButton(
                        key: const Key('nahhas_ayah_bookmark_btn'),
                        icon: isBookmarked
                            ? CupertinoIcons.bookmark_fill
                            : CupertinoIcons.bookmark,
                        label:
                            isBookmarked ? 'محفوظة بالعلامات' : 'علامة مرجعية',
                        cardBg: cardBg,
                        onTap: () async {
                          final bm = QuranBookmark(
                            surahNumber: surah,
                            ayahNumber: ayah,
                            pageNumber: getPageNumber(surah, ayah),
                            surahNameAr: surahName,
                            excerpt: verseText,
                            createdAt: DateTime.now(),
                          );
                          await QuranStorageService.toggleBookmark(bm);
                          setModalState(() => isBookmarked = !isBookmarked);
                        },
                      ),
                      _actionButton(
                        key: const Key('nahhas_ayah_copy_btn'),
                        icon: CupertinoIcons.doc_on_doc,
                        label: 'نسخ الآية',
                        cardBg: cardBg,
                        onTap: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text: '$verseText ﴿$surahName: $ayah﴾',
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
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _buildNahhasMarginsBox({
  required List<NahhasMarginNote> notes,
  required String ayahText,
  required String mushafTitle,
  required String rawiLabel,
  required Color cardBg,
  required Color textColor,
  required Color mutedColor,
  required bool isDark,
}) {
  final diffCol = isDark ? const Color(0xFFFF5C5C) : const Color(0xFFDC0000);
  final tayCol = isDark ? const Color(0xFF34D399) : const Color(0xFF009944);
  return Container(
    key: const Key('nahhas_sheet_margins_box'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: diffCol.withValues(alpha: 0.25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'هوامش $rawiLabel',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: diffCol,
          ),
        ),
        const SizedBox(height: 6),
        for (final n in notes) ...[
          if (n.word != null && n.word!.isNotEmpty)
            Text(
              '﴿${NahhasQiraatDecoder.vocalizePhraseFromAyah(n.word!, ayahText)}﴾',
              style: TextStyle(
                fontFamily: 'UthmanicHafs',
                fontSize: 18,
                color: diffCol,
              ),
            ),
          if (n.noteText.isNotEmpty)
            Text(
              n.noteText,
              style: TextStyle(fontSize: 13.5, height: 1.55, color: textColor),
            ),
          if (n.tayyibaText != null && n.tayyibaText!.isNotEmpty)
            Text(
              'الطيبة: ${n.tayyibaText}',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: tayCol,
              ),
            ),
          Text(
            '${n.tariqBadgeAr} • $mushafTitle',
            style: TextStyle(fontSize: 10.5, color: mutedColor),
          ),
          const SizedBox(height: 6),
        ],
      ],
    ),
  );
}

Widget _buildQiraatComparisonBox({
  required List<NahhasQiraatPhraseDiff> diffs,
  required String ayahText,
  required String rawiLabel,
  required List<int> rawiIndices,
  required Color cardBg,
  required Color textColor,
  required Color mutedColor,
}) {
  return Container(
    key: const Key('nahhas_sheet_qiraat_box'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.22)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'مقارنة أوجه القراءات العشر (إبراز وجه $rawiLabel)',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 6),
        for (final d in diffs) ...[
          Text(
            '﴿${NahhasQiraatDecoder.vocalizePhraseFromAyah(d.phrase, ayahText)}﴾',
            style: TextStyle(
              fontFamily: 'UthmanicHafs',
              fontSize: 17.5,
              color: textColor,
            ),
          ),
          for (final r in d.readings) ...[
            Builder(
              builder: (_) {
                final isCurrentRawi =
                    rawiIndices.any((idx) => (r.bitmask & (1 << idx)) != 0);
                return Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isCurrentRawi)
                        Container(
                          margin: const EdgeInsets.only(left: 6, top: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            rawiLabel.split(' ').first,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          '${r.tawjeeh} — ${r.isAllRawis ? "الجميع" : r.rawiNames.take(4).join("، ")}${!r.isAllRawis && r.rawiNames.length > 4 ? " (+${r.rawiNames.length - 4})" : ""}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            fontWeight: isCurrentRawi
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: isCurrentRawi ? textColor : mutedColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ],
    ),
  );
}

Widget _actionButton({
  required Key key,
  required IconData icon,
  required String label,
  required Color cardBg,
  required VoidCallback onTap,
}) {
  return ActionChip(
    key: key,
    backgroundColor: cardBg,
    side: BorderSide(color: AppColors.primary.withValues(alpha: 0.22)),
    avatar: Icon(icon, size: 16, color: AppColors.primary),
    label: Text(
      label,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
    ),
    onPressed: onTap,
  );
}
