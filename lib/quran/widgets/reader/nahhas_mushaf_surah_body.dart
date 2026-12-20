import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../sanaa_mushaf_chrome.dart';

/// Renders a single Surah's canonical Quranic text, interactive word-linked
/// margin notes, and separated general notes for Section 3 Mushafs.
class NahhasMushafSurahBody extends StatefulWidget {
  const NahhasMushafSurahBody({
    super.key,
    required this.scrollController,
    required this.data,
    required this.surah,
    required this.fontFamily,
    required this.fontSize,
    required this.showMarginHighlights,
    required this.includeUnreviewedNotes,
    required this.onTapNote,
  });

  final ScrollController scrollController;
  final NahhasMushafData data;
  final NahhasMushafSurah surah;
  final String fontFamily;
  final double fontSize;
  final bool showMarginHighlights;
  final bool includeUnreviewedNotes;
  final ValueChanged<NahhasMarginNote> onTapNote;

  @override
  State<NahhasMushafSurahBody> createState() => _NahhasMushafSurahBodyState();
}

class _NahhasMushafSurahBodyState extends State<NahhasMushafSurahBody> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? AppColors.darkSurface : const Color(0xFFFDFBF5);
    final textColor =
        isDark ? AppColors.darkTextPrimary : const Color(0xFF1B1F1D);
    final mutedColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final surah = widget.surah;
    final surahNotes = widget.data.notesForSurah(
      surah.number,
      includeUnreviewed: widget.includeUnreviewedNotes,
    );
    final generalNotes = widget.data.generalNotesForSurah(surah.number);

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        _buildSurahBanner(
          surah,
          surahNotes.length,
          pageBg,
          textColor,
          mutedColor,
        ),
        const SizedBox(height: 10),
        _buildScientificNoticeStrip(isDark),
        const SizedBox(height: 12),
        if (surah.number != 1 && surah.number != 9)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'بِسْمِ اِ۬للَّهِ اِ۬لرَّحْمَٰنِ اِ۬لرَّحِيمِ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: widget.fontFamily,
                fontSize: widget.fontSize + 2,
                color: AppColors.primary,
                height: 1.8,
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: BoxDecoration(
            color: pageBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFD9C9A8)
                  .withValues(alpha: isDark ? 0.2 : 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final ayah in surah.ayahs)
                _buildAyahRow(
                  ayah: ayah,
                  ayahNotes: widget.data.notesForAyah(
                    surah.number,
                    ayah.number,
                    includeUnreviewed: widget.includeUnreviewedNotes,
                  ),
                  textColor: textColor,
                  mutedColor: mutedColor,
                ),
            ],
          ),
        ),
        if (generalNotes.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildGeneralNotesSection(generalNotes, pageBg, textColor, mutedColor),
        ],
      ],
    );
  }

  Widget _buildSurahBanner(
    NahhasMushafSurah surah,
    int visibleNotesCount,
    Color pageBg,
    Color textColor,
    Color mutedColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: pageBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${toArabicIndicDigits(surah.ayahCount)} آية',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'سورة ${surah.name}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
          Text(
            '${toArabicIndicDigits(visibleNotesCount)} هامش',
            style: TextStyle(fontSize: 12, color: mutedColor),
          ),
        ],
      ),
    );
  }

  Widget _buildScientificNoticeStrip(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: (widget.includeUnreviewedNotes
                ? const Color(0xFFB76E00)
                : AppColors.primary)
            .withValues(alpha: isDark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        widget.includeUnreviewedNotes
            ? 'وضع المراجعة مفعّل: تظهر الهوامش التقريبية وغير المراجعة بوسوم واضحة — ليست معتمدة علمياً.'
            : 'النص القرآني بالرسم العثماني الرسمي لرواية قالون • الهوامش المعروضة مطابقات آلية حرفية بانتظار المراجعة العلمية.',
        style: TextStyle(
          fontSize: 11.5,
          height: 1.45,
          color: widget.includeUnreviewedNotes
              ? const Color(0xFFB76E00)
              : AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildAyahRow({
    required NahhasMushafAyah ayah,
    required List<NahhasMarginNote> ayahNotes,
    required Color textColor,
    required Color mutedColor,
  }) {
    final words =
        ayah.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final spans = <InlineSpan>[];

    for (var i = 0; i < words.length; i++) {
      NahhasMarginNote? matched;
      if (widget.showMarginHighlights) {
        for (final n in ayahNotes) {
          if (n.wordStart != null &&
              n.wordEnd != null &&
              i >= n.wordStart! &&
              i <= n.wordEnd!) {
            matched = n;
            break;
          }
        }
      }
      if (matched != null) {
        final note = matched;
        final rec = TapGestureRecognizer()..onTap = () => widget.onTapNote(note);
        _recognizers.add(rec);
        spans.add(
          TextSpan(
            text: words[i],
            recognizer: rec,
            style: TextStyle(
              color: note.semanticColor,
              backgroundColor: note.semanticColor.withValues(alpha: 0.12),
              decoration: TextDecoration.underline,
              decorationColor: note.semanticColor.withValues(alpha: 0.6),
              decorationStyle: note.isDefaultDisplayEligible
                  ? TextDecorationStyle.solid
                  : TextDecorationStyle.dotted,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: words[i]));
      }
      spans.add(const TextSpan(text: ' '));
    }

    spans.add(
      TextSpan(
        text: '﴿${toArabicIndicDigits(ayah.number)}﴾',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: (widget.fontSize * 0.62).clamp(12, 20),
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RichText(
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.justify,
            text: TextSpan(
              style: TextStyle(
                fontFamily: widget.fontFamily,
                fontSize: widget.fontSize,
                height: 2.05,
                color: textColor,
              ),
              children: spans,
            ),
          ),
          if (widget.showMarginHighlights && ayahNotes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final n in ayahNotes)
                  ActionChip(
                    key: Key('nahhas_note_chip_${n.id}'),
                    visualDensity: VisualDensity.compact,
                    avatar: CircleAvatar(
                      backgroundColor: n.semanticColor,
                      radius: 5,
                    ),
                    label: Text(
                      '${n.word ?? "هامش آية"}'
                      '${n.tayyibaText != null ? " • طيبة" : ""}'
                      '${!n.isDefaultDisplayEligible ? " (غير مراجع)" : ""}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: () => widget.onTapNote(n),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Divider(height: 1, color: mutedColor.withValues(alpha: 0.14)),
        ],
      ),
    );
  }

  Widget _buildGeneralNotesSection(
    List<NahhasMarginNote> generalNotes,
    Color pageBg,
    Color textColor,
    Color mutedColor,
  ) {
    return Container(
      key: const Key('nahhas_general_notes_section'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pageBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF5A5F8A).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                CupertinoIcons.doc_plaintext,
                size: 17,
                color: Color(0xFF5A5F8A),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ملاحظات عامة في السورة (غير مرتبطة بآية محددة)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF5A5F8A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final gn in generalNotes)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading:
                  CircleAvatar(backgroundColor: gn.semanticColor, radius: 6),
              title: Text(
                gn.noteText.isNotEmpty ? gn.noteText : (gn.tayyibaText ?? '—'),
                style: TextStyle(fontSize: 13.5, color: textColor),
              ),
              subtitle: Text(
                'ص ${toArabicIndicDigits(gn.page)} • ${gn.verificationStatus.labelAr}',
                style: TextStyle(fontSize: 11.5, color: mutedColor),
              ),
              onTap: () => widget.onTapNote(gn),
            ),
        ],
      ),
    );
  }
}
