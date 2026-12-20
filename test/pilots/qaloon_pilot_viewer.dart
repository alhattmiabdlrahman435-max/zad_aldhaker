// Isolated Flutter pilot viewer for Qaloon Digital Mushaf (Task 26).
// Completely separated from production lib/quran/ code.
import 'package:flutter/material.dart';

class QaloonPilotNote {
  const QaloonPilotNote({
    required this.id,
    required this.surah,
    required this.ayah,
    required this.word,
    required this.wordStart,
    required this.wordEnd,
    required this.noteText,
    required this.tayyibaText,
    required this.noteType,
    required this.verificationStatus,
    required this.primaryColorHex,
    required this.colorLabelAr,
    required this.page,
    required this.possibleDuplicate,
  });

  final String id;
  final int? surah;
  final int? ayah;
  final String? word;
  final int? wordStart;
  final int? wordEnd;
  final String noteText;
  final String? tayyibaText;
  final String noteType;
  final String verificationStatus;
  final String primaryColorHex;
  final String colorLabelAr;
  final int page;
  final bool possibleDuplicate;

  factory QaloonPilotNote.fromJson(Map<String, dynamic> j) {
    final wp = j['word_position'] as Map<String, dynamic>?;
    final sc = j['semantic_color'] as Map<String, dynamic>?;
    return QaloonPilotNote(
      id: j['id'] as String,
      surah: j['surah'] as int?,
      ayah: j['ayah'] as int?,
      word: j['word'] as String?,
      wordStart: wp?['start_index'] as int?,
      wordEnd: wp?['end_index'] as int?,
      noteText: (j['note_text'] as String?) ?? '',
      tayyibaText: j['tayyiba_text'] as String?,
      noteType: j['note_type'] as String,
      verificationStatus: j['verification_status'] as String,
      primaryColorHex: (sc?['primary_hex'] as String?) ?? '#000000',
      colorLabelAr: (sc?['label_ar'] as String?) ?? 'نص هامش اعتيادي',
      page: (j['page'] as int?) ?? 1,
      possibleDuplicate: (j['possible_duplicate'] as bool?) ?? false,
    );
  }

  Color get semanticColor {
    final clean = primaryColorHex.replaceFirst('#', '');
    final value = int.tryParse('FF$clean', radix: 16);
    return value != null ? Color(value) : Colors.black87;
  }
}

class QaloonPilotAyah {
  const QaloonPilotAyah({
    required this.surah,
    required this.surahName,
    required this.number,
    required this.text,
  });

  final int surah;
  final String surahName;
  final int number;
  final String text;
}

class QaloonPilotViewer extends StatefulWidget {
  const QaloonPilotViewer({
    super.key,
    required this.ayahs,
    required this.notes,
    this.fontFamily = 'QaloonPilot',
    this.showUnreviewedNotes = true,
  });

  final List<QaloonPilotAyah> ayahs;
  final List<QaloonPilotNote> notes;
  final String fontFamily;
  final bool showUnreviewedNotes;

  @override
  State<QaloonPilotViewer> createState() => _QaloonPilotViewerState();
}

class _QaloonPilotViewerState extends State<QaloonPilotViewer> {
  QaloonPilotNote? _selectedNote;
  late bool _showUnreviewed = widget.showUnreviewedNotes;

  List<QaloonPilotNote> get _visibleNotes => widget.notes.where((n) {
    if (_showUnreviewed) return true;
    return n.verificationStatus == 'HUMAN_VERIFIED' ||
        n.verificationStatus == 'AUTO_MATCHED';
  }).toList();

  @override
  Widget build(BuildContext context) {
    final visible = _visibleNotes;
    final generalNotes = visible
        .where((n) => n.verificationStatus == 'GENERAL_NOTE' || n.ayah == null)
        .toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFFBF8F1),
        appBar: AppBar(
          title: const Text('تجربة عرض مصحف قالون (معزول)'),
          actions: [
            Row(
              children: [
                const Text('إظهار غير المراجع', style: TextStyle(fontSize: 12)),
                Switch(
                  key: const Key('toggle_unreviewed'),
                  value: _showUnreviewed,
                  onChanged: (v) => setState(() => _showUnreviewed = v),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final ayah in widget.ayahs) ...[
              _buildAyahCard(
                ayah,
                visible
                    .where((n) => n.surah == ayah.surah && n.ayah == ayah.number)
                    .toList(),
              ),
              const SizedBox(height: 12),
            ],
            if (generalNotes.isNotEmpty) ...[
              const Divider(height: 28),
              const Text(
                'ملاحظات عامة للصفحات (غير مرتبطة بآية محددة)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              for (final gn in generalNotes) _buildNoteTile(gn),
            ],
            if (_selectedNote != null) ...[
              const SizedBox(height: 16),
              _buildSelectedNoteCard(_selectedNote!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAyahCard(QaloonPilotAyah ayah, List<QaloonPilotNote> ayahNotes) {
    final words = ayah.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'سورة ${ayah.surahName} • آية ${ayah.number}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            RichText(
              textDirection: TextDirection.rtl,
              text: TextSpan(
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  fontSize: 22,
                  height: 2.0,
                  color: Colors.black87,
                ),
                children: [
                  for (int i = 0; i < words.length; i++) ...[
                    _buildWordSpan(words[i], i, ayahNotes),
                    const TextSpan(text: ' '),
                  ],
                ],
              ),
            ),
            if (ayahNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final n in ayahNotes)
                    ActionChip(
                      key: Key('note_chip_${n.id}'),
                      avatar: CircleAvatar(
                        backgroundColor: n.semanticColor,
                        radius: 6,
                      ),
                      label: Text(
                        '${n.word ?? "هامش آية"} • ${_statusLabelAr(n.verificationStatus)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () => setState(() => _selectedNote = n),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  TextSpan _buildWordSpan(String word, int index, List<QaloonPilotNote> notes) {
    QaloonPilotNote? matched;
    for (final n in notes) {
      if (n.wordStart != null &&
          n.wordEnd != null &&
          index >= n.wordStart! &&
          index <= n.wordEnd!) {
        matched = n;
        break;
      }
    }
    if (matched == null) return TextSpan(text: word);
    return TextSpan(
      text: word,
      style: TextStyle(
        color: matched.semanticColor == Colors.black87
            ? const Color(0xFF1F6F5C)
            : matched.semanticColor,
        backgroundColor: matched.semanticColor.withValues(alpha: 0.12),
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildNoteTile(QaloonPilotNote n) {
    return Card(
      key: Key('general_note_${n.id}'),
      color: const Color(0xFFF3F4FA),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: n.semanticColor, radius: 7),
        title: Text(n.noteText.isNotEmpty ? n.noteText : (n.tayyibaText ?? '—')),
        subtitle: Text('ص ${n.page} • ${n.colorLabelAr} • ${_statusLabelAr(n.verificationStatus)}'),
      ),
    );
  }

  Widget _buildSelectedNoteCard(QaloonPilotNote n) {
    return Card(
      key: const Key('selected_note_card'),
      color: const Color(0xFFEEF7F4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(backgroundColor: n.semanticColor, radius: 7),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${n.word ?? "ملاحظة عامة"} — ${n.colorLabelAr}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (n.noteText.isNotEmpty) Text('الشاطبية: ${n.noteText}'),
            if (n.tayyibaText != null && n.tayyibaText!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'الطيبة: ${n.tayyibaText}',
                  style: const TextStyle(color: Color(0xFF008A3E), fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              'الحالة: ${_statusLabelAr(n.verificationStatus)} · ص ${n.page}'
              '${n.possibleDuplicate ? " · ⚠ تكرار محتمل" : ""}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabelAr(String s) {
    switch (s) {
      case 'HUMAN_VERIFIED':
        return 'معتمد بشرياً';
      case 'AUTO_MATCHED':
        return 'مطابقة آلية';
      case 'NEEDS_REVIEW':
        return 'يحتاج مراجعة';
      case 'GENERAL_NOTE':
        return 'ملاحظة عامة';
      case 'REJECTED':
        return 'مرفوض';
      default:
        return 'مستخرج';
    }
  }
}
