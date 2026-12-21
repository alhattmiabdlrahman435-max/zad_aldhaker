import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/nahhas_notes_store.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Editor sheet for writing/editing a personal note with colored tags on an ayah.
Future<void> showNahhasNoteEditorSheet({
  required BuildContext context,
  required int surah,
  required int ayahKufi,
  required int ayahMadani,
  required int pageNumber,
}) async {
  final store = NahhasNotesStore.instance;
  await store.ensureLoaded();
  if (!context.mounted) return;
  final existing = store.noteForAyah(surah, ayahKufi);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasNoteEditorBody(
      surah: surah,
      ayahKufi: ayahKufi,
      ayahMadani: ayahMadani,
      pageNumber: pageNumber,
      existing: existing,
    ),
  );
}

class _NahhasNoteEditorBody extends StatefulWidget {
  const _NahhasNoteEditorBody({
    required this.surah,
    required this.ayahKufi,
    required this.ayahMadani,
    required this.pageNumber,
    this.existing,
  });

  final int surah;
  final int ayahKufi;
  final int ayahMadani;
  final int pageNumber;
  final NahhasAyahNote? existing;

  @override
  State<_NahhasNoteEditorBody> createState() => _NahhasNoteEditorBodyState();
}

class _NahhasNoteEditorBodyState extends State<_NahhasNoteEditorBody> {
  late final TextEditingController _textCtrl;
  late Set<String> _selectedTags;

  static const _palette = [0xFF10B981, 0xFF3B82F6, 0xFFF59E0B, 0xFF8B5CF6, 0xFFEC4899, 0xFFEF4444];

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.existing?.text ?? '');
    _selectedTags = Set.of(widget.existing?.tagIds ?? const []);
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCustomTagDialog() async {
    final nameCtrl = TextEditingController();
    var chosenColor = _palette[3];
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إنشاء وسم جديد', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'اسم الوسم (مثلاً: متشابهات)'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final c in _palette)
                      GestureDetector(
                        onTap: () => setDlg(() => chosenColor = c),
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: Color(c),
                          child: chosenColor == c
                              ? const Icon(Icons.check, size: 15, color: Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('إضافة')),
            ],
          ),
        ),
      ),
    );
    final name = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (created == true && name.isNotEmpty) {
      final tag = await NahhasNotesStore.instance.addCustomTag(name, chosenColor);
      if (mounted) setState(() => _selectedTags.add(tag.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = NahhasNotesStore.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final sName = QuranSurahMetadata.nameAr(widget.surah);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 14, 18, MediaQuery.of(context).viewInsets.bottom + 20),
        child: ListenableBuilder(
          listenable: store,
          builder: (_, _) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(CupertinoIcons.pencil_ellipsis_rectangle, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ملاحظة — سورة $sName • آية ${toArabicIndicDigits(widget.ayahMadani)}',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: textColor),
                      ),
                    ),
                    IconButton(
                      icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('nahhas_note_text_field'),
                  controller: _textCtrl,
                  maxLines: 4,
                  minLines: 3,
                  decoration: InputDecoration(
                    hintText: 'اكتب ملاحظتك أو فائدتك حول هذه الآية...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                Text('الوسوم', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: muted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in store.tags)
                      FilterChip(
                        avatar: CircleAvatar(radius: 6, backgroundColor: tag.color),
                        label: Text(tag.nameAr, style: const TextStyle(fontSize: 11.5)),
                        selected: _selectedTags.contains(tag.id),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _selectedTags.add(tag.id);
                          } else {
                            _selectedTags.remove(tag.id);
                          }
                        }),
                      ),
                    ActionChip(
                      avatar: const Icon(CupertinoIcons.add, size: 15),
                      label: const Text('وسم جديد', style: TextStyle(fontSize: 11.5)),
                      onPressed: () => unawaited(_addCustomTagDialog()),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('nahhas_note_save_btn'),
                        onPressed: () async {
                          final txt = _textCtrl.text.trim();
                          if (txt.isEmpty) return;
                          await store.saveNote(NahhasAyahNote(
                            id: widget.existing?.id ?? '${widget.surah}_${widget.ayahKufi}',
                            surah: widget.surah,
                            ayahKufi: widget.ayahKufi,
                            ayahMadani: widget.ayahMadani,
                            pageNumber: widget.pageNumber,
                            text: txt,
                            tagIds: _selectedTags.toList(),
                            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
                          ));
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        icon: const Icon(CupertinoIcons.checkmark_alt, size: 17),
                        label: const Text('حفظ الملاحظة'),
                      ),
                    ),
                    if (widget.existing != null) ...[
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        onPressed: () async {
                          await store.deleteNote(widget.existing!.id);
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        icon: const Icon(CupertinoIcons.trash, color: Colors.redAccent),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full list of Section 3 personal notes with live search & tag filtering.
Future<void> showNahhasNotesListSheet({
  required BuildContext context,
  required ValueChanged<int> onJumpToPage,
}) async {
  await NahhasNotesStore.instance.ensureLoaded();
  if (!context.mounted) return;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : const Color(0xFFFBF8F1),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _NahhasNotesListBody(onJumpToPage: onJumpToPage),
  );
}

class _NahhasNotesListBody extends StatefulWidget {
  const _NahhasNotesListBody({required this.onJumpToPage});
  final ValueChanged<int> onJumpToPage;

  @override
  State<_NahhasNotesListBody> createState() => _NahhasNotesListBodyState();
}

class _NahhasNotesListBodyState extends State<_NahhasNotesListBody> {
  String _query = '';
  String? _tagFilter;

  @override
  Widget build(BuildContext context) {
    final store = NahhasNotesStore.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? const Color(0xFF1D2421) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (_, _) {
            final items = store.filterNotes(query: _query, tagId: _tagFilter);
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.doc_text_fill, color: AppColors.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ملاحظاتي (${toArabicIndicDigits(items.length)})',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: textColor),
                          ),
                        ),
                        IconButton(
                          icon: Icon(CupertinoIcons.xmark_circle_fill, color: muted),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                        hintText: 'ابحث في ملاحظاتك...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('الكل', style: TextStyle(fontSize: 11.5)),
                            selected: _tagFilter == null,
                            onSelected: (_) => setState(() => _tagFilter = null),
                          ),
                          const SizedBox(width: 6),
                          for (final t in store.tags) ...[
                            ChoiceChip(
                              avatar: CircleAvatar(radius: 6, backgroundColor: t.color),
                              label: Text(t.nameAr, style: const TextStyle(fontSize: 11.5)),
                              selected: _tagFilter == t.id,
                              onSelected: (_) => setState(() => _tagFilter = t.id),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        child: Text(
                          'لا توجد ملاحظات مطابقة — انقر على أي آية لإضافة ملاحظة',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        itemCount: items.length,
                        itemBuilder: (_, idx) {
                          final n = items[idx];
                          final sName = QuranSurahMetadata.nameAr(n.surah);
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onJumpToPage(n.pageNumber);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'سورة $sName • آية ${toArabicIndicDigits(n.ayahMadani)} • ص ${toArabicIndicDigits(n.pageNumber)}',
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primary),
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: Icon(CupertinoIcons.trash, size: 16, color: muted),
                                        onPressed: () => unawaited(store.deleteNote(n.id)),
                                      ),
                                    ],
                                  ),
                                  Text(n.text, style: TextStyle(fontSize: 13.5, height: 1.5, color: textColor)),
                                  if (n.tagIds.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        for (final tid in n.tagIds)
                                          if (store.tagById(tid) != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: store.tagById(tid)!.color.withValues(alpha: 0.16),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                store.tagById(tid)!.nameAr,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: store.tagById(tid)!.color,
                                                ),
                                              ),
                                            ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
