import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageNumber;
import '../../../theme/app_colors.dart';
import '../../models/quran_notes_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_notes_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Opens a compact RTL bottom sheet to create, edit, or delete a personal
/// Quranic note anchored to `(surah, ayah)` or `(surah, ayah, wordIndex)`.
Future<bool> showMushafNoteEditorSheet({
  required BuildContext context,
  required int surah,
  required int ayah,
  int? wordIndex,
  String? wordLabel,
  QuranNote? existingNote,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafNoteEditorSheetBody(
      surah: surah,
      ayah: ayah,
      wordIndex: existingNote?.wordIndex ?? wordIndex,
      wordLabel: wordLabel,
      existingNote: existingNote,
    ),
  );
  return saved ?? false;
}

class _MushafNoteEditorSheetBody extends StatefulWidget {
  final int surah;
  final int ayah;
  final int? wordIndex;
  final String? wordLabel;
  final QuranNote? existingNote;

  const _MushafNoteEditorSheetBody({
    required this.surah,
    required this.ayah,
    this.wordIndex,
    this.wordLabel,
    this.existingNote,
  });

  @override
  State<_MushafNoteEditorSheetBody> createState() =>
      _MushafNoteEditorSheetBodyState();
}

class _MushafNoteEditorSheetBodyState
    extends State<_MushafNoteEditorSheetBody> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  late final Set<String> _selectedTags;
  late bool _isPinned;
  bool _saving = false;
  List<QuranNote> _existingOnAyah = const [];

  @override
  void initState() {
    super.initState();
    final n = widget.existingNote;
    _titleCtrl = TextEditingController(text: n?.title ?? '');
    _bodyCtrl = TextEditingController(text: n?.body ?? '');
    _selectedTags = <String>{...(n?.tags ?? const [])};
    _isPinned = n?.isPinned ?? false;
    if (n == null) {
      _loadExistingForAyah();
    }
  }

  Future<void> _loadExistingForAyah() async {
    final notes = await QuranNotesStore.instance.notesForAyah(
      widget.surah,
      widget.ayah,
    );
    if (mounted) setState(() => _existingOnAyah = notes);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final body = _bodyCtrl.text.trim();
    if (body.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final page = getPageNumber(widget.surah, widget.ayah).clamp(1, 604);
      final note = QuranNote(
        id: widget.existingNote?.id,
        surah: widget.surah,
        ayah: widget.ayah,
        wordIndex: widget.wordIndex,
        pageNumber: page,
        title: _titleCtrl.text.trim(),
        body: body,
        tags: _selectedTags.toList(growable: false),
        isPinned: _isPinned,
        createdAt: widget.existingNote?.createdAt ?? now,
        updatedAt: now,
      );
      await QuranNotesStore.instance.saveNote(note);
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final id = widget.existingNote?.id;
    if (id == null || _saving) return;
    setState(() => _saving = true);
    await QuranNotesStore.instance.deleteNote(id);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final surahName = QuranSurahMetadata.nameAr(widget.surah);
    final headerSub = widget.wordIndex != null
        ? 'سورة $surahName • الآية ${toArabicIndicDigits(widget.ayah)}'
            '${widget.wordLabel != null ? ' • كلمة «${widget.wordLabel}»' : ''}'
        : 'سورة $surahName • الآية ${toArabicIndicDigits(widget.ayah)}';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.86,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBorder : AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(CupertinoIcons.pencil_ellipsis_rectangle,
                          color: primary, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.existingNote == null
                                  ? 'إضافة ملاحظة قرآنية'
                                  : 'تعديل الملاحظة',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              headerSub,
                              style: TextStyle(
                                fontSize: 12,
                                color: primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _isPinned ? 'إلغاء التثبيت' : 'تثبيت الملاحظة',
                        onPressed: () => setState(() => _isPinned = !_isPinned),
                        icon: Icon(
                          _isPinned
                              ? CupertinoIcons.pin_fill
                              : CupertinoIcons.pin,
                          color: _isPinned ? AppColors.accent : null,
                          size: 20,
                        ),
                      ),
                      if (widget.existingNote?.id != null)
                        IconButton(
                          tooltip: 'حذف الملاحظة',
                          onPressed: _delete,
                          icon: const Icon(
                            CupertinoIcons.trash,
                            color: Colors.redAccent,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'عنوان مختصر (اختياري)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bodyCtrl,
                    minLines: 3,
                    maxLines: 6,
                    autofocus: widget.existingNote == null,
                    decoration: InputDecoration(
                      labelText: 'اكتب فائدتك أو تدبرك أو تنبيه الحفظ...',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: kDefaultQuranNoteTags.map((tag) {
                      final selected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        selectedColor: primary.withValues(alpha: 0.18),
                        checkmarkColor: primary,
                        onSelected: (v) => setState(() {
                          if (v) {
                            _selectedTags.add(tag);
                          } else {
                            _selectedTags.remove(tag);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _saving ? null : _save,
                    icon: const Icon(CupertinoIcons.checkmark_alt, size: 18),
                    label: Text(
                      widget.existingNote == null
                          ? 'حفظ الملاحظة'
                          : 'تحديث الملاحظة',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_existingOnAyah.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'ملاحظاتك السابقة على هذه الآية (${toArabicIndicDigits(_existingOnAyah.length)})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ..._existingOnAyah.map(
                      (n) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          dense: true,
                          title: Text(
                            n.title.isNotEmpty ? n.title : n.body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: n.title.isNotEmpty
                              ? Text(n.body,
                                  maxLines: 2, overflow: TextOverflow.ellipsis)
                              : null,
                          trailing: const Icon(CupertinoIcons.pencil, size: 16),
                          onTap: () {
                            Navigator.of(context).pop(false);
                            showMushafNoteEditorSheet(
                              context: context,
                              surah: n.surah,
                              ayah: n.ayah,
                              existingNote: n,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
