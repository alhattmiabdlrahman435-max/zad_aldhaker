import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_notes_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_notes_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'mushaf_note_editor_sheet.dart';

/// Opens a searchable RTL sheet displaying all saved personal Quranic notes
/// with tag filters, edit/delete, and one-tap jump to the anchored ayah.
Future<void> showMushafNotesBrowserSheet({
  required BuildContext context,
  required void Function(int page, int surah, int ayah) onJumpToAyah,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafNotesBrowserBody(onJumpToAyah: onJumpToAyah),
  );
}

class _MushafNotesBrowserBody extends StatefulWidget {
  final void Function(int page, int surah, int ayah) onJumpToAyah;

  const _MushafNotesBrowserBody({required this.onJumpToAyah});

  @override
  State<_MushafNotesBrowserBody> createState() =>
      _MushafNotesBrowserBodyState();
}

class _MushafNotesBrowserBodyState extends State<_MushafNotesBrowserBody> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _activeTag;
  List<QuranNote> _notes = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    QuranNotesStore.instance.notesChangedNotifier.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    QuranNotesStore.instance.notesChangedNotifier.removeListener(_refresh);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final res = await QuranNotesStore.instance.searchNotes(
      query: _searchCtrl.text,
      tag: _activeTag,
    );
    if (mounted) {
      setState(() {
        _notes = res;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        expand: false,
        builder: (ctx, scrollCtrl) => Container(
          decoration: BoxDecoration(
            color: Theme.of(ctx).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkBorder : AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.doc_text_fill,
                          color: primary, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ملاحظاتي القرآنية (${toArabicIndicDigits(_notes.length)})',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(CupertinoIcons.xmark_circle_fill),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => _refresh(),
                    decoration: InputDecoration(
                      hintText: 'ابحث في ملاحظاتك...',
                      prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                _refresh();
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: const Text('الكل',
                              style: TextStyle(fontSize: 12)),
                          selected: _activeTag == null,
                          onSelected: (_) {
                            setState(() => _activeTag = null);
                            _refresh();
                          },
                        ),
                      ),
                      ...kDefaultQuranNoteTags.map(
                        (tag) => Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            label:
                                Text(tag, style: const TextStyle(fontSize: 12)),
                            selected: _activeTag == tag,
                            onSelected: (sel) {
                              setState(() => _activeTag = sel ? tag : null);
                              _refresh();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _loading
                      ? const Center(child: CupertinoActivityIndicator())
                      : _notes.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'لا توجد ملاحظات بعد.\nاختر أي آية في المصحف واضغط «ملاحظة» لحفظ فوائدك وتدبراتك.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: scrollCtrl,
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: _notes.length,
                              itemBuilder: (ctx, idx) {
                                final note = _notes[idx];
                                return _NoteTile(
                                  note: note,
                                  primary: primary,
                                  onJump: () {
                                    Navigator.of(ctx).pop();
                                    widget.onJumpToAyah(
                                      note.pageNumber,
                                      note.surah,
                                      note.ayah,
                                    );
                                  },
                                  onEdit: () => showMushafNoteEditorSheet(
                                    context: ctx,
                                    surah: note.surah,
                                    ayah: note.ayah,
                                    existingNote: note,
                                  ),
                                  onDelete: () async {
                                    if (note.id != null) {
                                      await QuranNotesStore.instance
                                          .deleteNote(note.id!);
                                    }
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  final QuranNote note;
  final Color primary;
  final VoidCallback onJump;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _NoteTile({
    required this.note,
    required this.primary,
    required this.onJump,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final surahName = QuranSurahMetadata.nameAr(note.surah);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onJump,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (note.isPinned)
                    const Padding(
                      padding: EdgeInsetsDirectional.only(end: 4),
                      child: Icon(CupertinoIcons.pin_fill,
                          size: 14, color: AppColors.accent),
                    ),
                  Expanded(
                    child: Text(
                      'سورة $surahName • الآية ${toArabicIndicDigits(note.ayah)} (ص ${toArabicIndicDigits(note.pageNumber)})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تعديل',
                    onPressed: onEdit,
                    icon: const Icon(CupertinoIcons.pencil, size: 17),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'حذف',
                    onPressed: onDelete,
                    icon: const Icon(CupertinoIcons.trash,
                        size: 17, color: Colors.redAccent),
                  ),
                ],
              ),
              if (note.title.isNotEmpty) ...[
                Text(
                  note.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              Text(
                note.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, height: 1.5),
              ),
              if (note.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: note.tags
                      .map(
                        (t) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            t,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: primary,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
