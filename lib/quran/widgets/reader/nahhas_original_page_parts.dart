import 'package:flutter/material.dart';

import '../../models/quran_nahhas_mushaf_models.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'digital_qiraat_legend_bar.dart';

/// Vertical, independently scrollable Shatibiyyah & Tayyibah margin column
/// (including page footnotes at the bottom so the Mushaf image keeps 100%
/// identical fixed dimensions across all 604 pages).
class NahhasIllustratedMarginColumn extends StatelessWidget {
  const NahhasIllustratedMarginColumn({
    super.key,
    required this.pageNumber,
    required this.pageNotes,
    required this.footnotes,
    required this.selectedAyah,
    required this.fontFamily,
    required this.ink,
    required this.muted,
    required this.lineCol,
    required this.diffCol,
    required this.tayCol,
    required this.activeBg,
    required this.onTapMarginNote,
  });

  final int pageNumber;
  final List<({NahhasMarginNote note, int ayahNum})> pageNotes;
  final List<NahhasMarginNote> footnotes;
  final NahhasAyahObject? selectedAyah;
  final String fontFamily;
  final Color ink;
  final Color muted;
  final Color lineCol;
  final Color diffCol;
  final Color tayCol;
  final Color activeBg;
  final ValueChanged<NahhasMarginNote> onTapMarginNote;

  @override
  Widget build(BuildContext context) {
    if (pageNotes.isEmpty && footnotes.isEmpty) {
      return Center(
        key: Key('nahhas_illustrated_margin_col_$pageNumber'),
        child: Text(
          '—',
          style: TextStyle(fontSize: 12, color: muted.withValues(alpha: 0.45)),
        ),
      );
    }
    return ListView(
      key: Key('nahhas_illustrated_margin_col_$pageNumber'),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      children: [
        for (var i = 0; i < pageNotes.length; i++) ...[
          if (i > 0)
            Divider(
              height: 10,
              thickness: 0.6,
              color: lineCol.withValues(alpha: 0.6),
            ),
          _buildNoteCard(pageNotes[i]),
        ],
        if (footnotes.isNotEmpty) ...[
          const SizedBox(height: 6),
          DigitalQiraatFootnotesBox(
            pageNumber: pageNumber,
            footnotes: footnotes,
            fontFamily: fontFamily,
            lineColor: lineCol,
            inkColor: ink,
            diffColor: diffCol,
            tayyibaColor: tayCol,
            onTapFootnote: onTapMarginNote,
          ),
        ],
      ],
    );
  }

  Widget _buildNoteCard(({NahhasMarginNote note, int ayahNum}) item) {
    final n = item.note;
    final isSelected = selectedAyah != null &&
        n.surah == selectedAyah!.surah &&
        item.ayahNum == selectedAyah!.ayahMadani;
    return InkWell(
      key: Key('nahhas_margin_col_note_${n.id}'),
      borderRadius: BorderRadius.circular(6),
      onTap: () => onTapMarginNote(n),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : null,
          borderRadius: BorderRadius.circular(6),
          border: isSelected
              ? Border.all(color: diffCol.withValues(alpha: 0.55))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 3,
              children: [
                Container(
                  width: 17,
                  height: 17,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: lineCol, width: 0.9),
                  ),
                  child: Text(
                    toArabicIndicDigits(item.ayahNum),
                    style: TextStyle(fontSize: 8.5, color: muted),
                  ),
                ),
                if (n.word != null && n.word!.isNotEmpty)
                  Text(
                    '﴿${n.word}﴾',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 13.5,
                      color: diffCol,
                      height: 1.35,
                    ),
                  ),
              ],
            ),
            if (n.noteText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: Text(
                  n.prefix != null && n.prefix!.isNotEmpty
                      ? '${n.prefix} ${n.noteText}'
                      : n.noteText,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.8, height: 1.38, color: ink),
                ),
              ),
            if (n.tayyibaText != null && n.tayyibaText!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: Text(
                  n.tayyibaText!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.3,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: tayCol,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Multi-rect Ayah Objects overlay painter for Section 3 illustrated pages.
class NahhasAyahOverlayPainter extends CustomPainter {
  const NahhasAyahOverlayPainter({
    required this.ayahs,
    required this.selected,
    required this.notedMadaniKeys,
    required this.isDark,
    this.bodyBox = const Rect.fromLTWH(0, 0, 1, 1),
    this.bookmarkColors = const {},
  });

  final List<NahhasAyahObject> ayahs;
  final NahhasAyahObject? selected;
  final Set<String> notedMadaniKeys;
  final bool isDark;
  final Rect bodyBox;
  final Map<String, Color> bookmarkColors;

  Rect _project(Rect r, Size size) => Rect.fromLTWH(
        (bodyBox.left + r.left * bodyBox.width) * size.width,
        (bodyBox.top + r.top * bodyBox.height) * size.height,
        r.width * bodyBox.width * size.width,
        r.height * bodyBox.height * size.height,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final notedPaint = Paint()
      ..color = (isDark ? const Color(0xFFFF6B6B) : const Color(0xFFDC0000))
          .withValues(alpha: 0.24)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    for (final a in ayahs) {
      final bmColor = bookmarkColors['${a.surah}:${a.ayahKufi}'];
      if (bmColor != null && a.rects.isNotEmpty) {
        final bmFill = Paint()
          ..color = bmColor.withValues(alpha: isDark ? 0.24 : 0.18)
          ..style = PaintingStyle.fill;
        final bmStroke = Paint()
          ..color = bmColor.withValues(alpha: 0.55)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke;
        for (final r in a.rects) {
          final rrect = RRect.fromRectAndRadius(_project(r, size), const Radius.circular(4));
          canvas.drawRRect(rrect, bmFill);
          canvas.drawRRect(rrect, bmStroke);
        }
      }
      if (notedMadaniKeys.contains(a.madaniKey) && a.rects.isNotEmpty) {
        final pr = _project(a.rects.first, size);
        canvas.drawLine(
          Offset(pr.left, pr.bottom),
          Offset(pr.right, pr.bottom),
          notedPaint,
        );
      }
    }

    final sel = selected;
    if (sel == null) return;
    final fillPaint = Paint()
      ..color = (isDark ? const Color(0xFF34D399) : const Color(0xFFC59B27))
          .withValues(alpha: 0.26)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = (isDark ? const Color(0xFF34D399) : const Color(0xFF9A7412))
          .withValues(alpha: 0.58)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    for (final r in sel.rects) {
      final rect = _project(r, size);
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(4));
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant NahhasAyahOverlayPainter old) =>
      old.selected != selected ||
      old.ayahs != ayahs ||
      old.notedMadaniKeys != notedMadaniKeys ||
      old.isDark != isDark ||
      old.bodyBox != bodyBox ||
      old.bookmarkColors != bookmarkColors;
}

/// Vertical, independently scrollable margin column for Digital 2-column mode
/// (includes footnotes inside the scroll area so the outer page frame stays
/// 100% locked across all 604 pages).
class NahhasDigitalMarginColumn extends StatelessWidget {
  const NahhasDigitalMarginColumn({
    super.key,
    required this.pageNumber,
    required this.pageNotes,
    required this.footnotes,
    required this.activeNoteId,
    required this.fontFamily,
    required this.fontSize,
    required this.ink,
    required this.muted,
    required this.lineCol,
    required this.diffCol,
    required this.tayCol,
    required this.activeBg,
    required this.onTapMarginCard,
  });

  final int pageNumber;
  final List<({NahhasMarginNote note, int ayahNum, String surahName})> pageNotes;
  final List<NahhasMarginNote> footnotes;
  final String? activeNoteId;
  final String fontFamily;
  final double fontSize;
  final Color ink;
  final Color muted;
  final Color lineCol;
  final Color diffCol;
  final Color tayCol;
  final Color activeBg;
  final void Function(NahhasMarginNote note, String surahName) onTapMarginCard;

  @override
  Widget build(BuildContext context) {
    if (pageNotes.isEmpty && footnotes.isEmpty) {
      return Center(
        child: Text(
          '—',
          style: TextStyle(fontSize: 12, color: muted.withValues(alpha: 0.4)),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      children: [
        for (var i = 0; i < pageNotes.length; i++) ...[
          if (i > 0)
            Divider(
              height: 10,
              thickness: 0.6,
              color: lineCol.withValues(alpha: 0.6),
            ),
          _buildCard(pageNotes[i]),
        ],
        if (footnotes.isNotEmpty) ...[
          const SizedBox(height: 6),
          DigitalQiraatFootnotesBox(
            pageNumber: pageNumber,
            footnotes: footnotes,
            fontFamily: fontFamily,
            lineColor: lineCol,
            inkColor: ink,
            diffColor: diffCol,
            tayyibaColor: tayCol,
            onTapFootnote: (fn) => onTapMarginCard(fn, ''),
          ),
        ],
      ],
    );
  }

  Widget _buildCard(
    ({NahhasMarginNote note, int ayahNum, String surahName}) item,
  ) {
    final note = item.note;
    final isActive = activeNoteId == note.id;
    return InkWell(
      key: Key('digital_margin_card_${note.id}'),
      borderRadius: BorderRadius.circular(6),
      onTap: () => onTapMarginCard(note, item.surahName),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
        decoration: BoxDecoration(
          color: isActive ? activeBg : null,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 3,
              children: [
                Container(
                  width: 17,
                  height: 17,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: lineCol, width: 0.9),
                  ),
                  child: Text(
                    toArabicIndicDigits(item.ayahNum),
                    style: TextStyle(fontSize: 8.5, color: muted),
                  ),
                ),
                if (note.word != null && note.word!.isNotEmpty)
                  Text(
                    '﴿${note.word}﴾',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: (fontSize * 0.68).clamp(12.5, 22),
                      color: diffCol,
                      height: 1.38,
                    ),
                  ),
              ],
            ),
            if (note.noteText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: Text(
                  note.prefix != null && note.prefix!.isNotEmpty
                      ? '${note.prefix} ${note.noteText}'
                      : note.noteText,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, height: 1.4, color: ink),
                ),
              ),
            if (note.tayyibaText != null && note.tayyibaText!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: Text(
                  note.tayyibaText!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.38,
                    fontWeight: FontWeight.w700,
                    color: tayCol,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
