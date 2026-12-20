import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getPageNumber, searchWords;
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_storage_service.dart';
import '../../services/quran_tafsir_service.dart';
import '../../services/quran_voice_recitation_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Bookmarks management bottom sheet extracted from `MushafReaderScreen`.
Future<void> showMushafBookmarksSheet({
  required BuildContext context,
  required List<QuranBookmark> bookmarks,
  required void Function({int? page, int? surah, int? ayah}) onSelectBookmark,
  required ValueChanged<List<QuranBookmark>> onBookmarksUpdated,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      var currentList = List<QuranBookmark>.from(bookmarks);
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.68,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.bookmark_fill,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'العلامات المرجعية',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${toArabicIndicDigits(currentList.length)} علامة',
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: currentList.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'لا توجد علامات مرجعية بعد.\nاضغط مطولاً على أي آية لحفظ موضعك.',
                                textAlign: TextAlign.center,
                                style: TextStyle(height: 1.6),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: currentList.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final bm = currentList[index];
                              return Container(
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF212E29)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.25,
                                    ),
                                  ),
                                ),
                                child: ListTile(
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    onSelectBookmark(
                                      page: bm.pageNumber,
                                      surah: bm.surahNumber,
                                      ayah: bm.ayahNumber,
                                    );
                                  },
                                  leading: CircleAvatar(
                                    backgroundColor: AppColors.primary
                                        .withValues(alpha: 0.12),
                                    child: Text(
                                      toArabicIndicDigits(bm.pageNumber),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    'سورة ${bm.surahNameAr} • الآية ${toArabicIndicDigits(bm.ayahNumber)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  subtitle: bm.excerpt.isNotEmpty
                                      ? Text(
                                          bm.excerpt,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        )
                                      : Text('صفحة ${bm.pageNumber}'),
                                  trailing: IconButton(
                                    tooltip: 'حذف',
                                    icon: const Icon(
                                      CupertinoIcons.trash,
                                      color: Colors.redAccent,
                                      size: 19,
                                    ),
                                    onPressed: () async {
                                      final updated =
                                          await QuranStorageService
                                              .removeBookmark(bm.key);
                                      currentList = updated;
                                      onBookmarksUpdated(updated);
                                      setModalState(() {});
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// Offline full-Quran search bottom sheet extracted from `MushafReaderScreen`.
Future<void> showMushafSearchSheet({
  required BuildContext context,
  required void Function(int surah, int ayah) onSelectAyah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MushafSearchSheet(
      onSelectAyah: (surah, ayah) {
        Navigator.pop(ctx);
        onSelectAyah(surah, ayah);
      },
    ),
  );
}

class _MushafSearchSheet extends StatefulWidget {
  final void Function(int surah, int ayah) onSelectAyah;

  const _MushafSearchSheet({required this.onSelectAyah});

  @override
  State<_MushafSearchSheet> createState() => _MushafSearchSheetState();
}

class _MushafSearchSheetState extends State<_MushafSearchSheet> {
  final TextEditingController _ctrl = TextEditingController();
  final QuranVoiceRecitationService _voice =
      QuranVoiceRecitationService.instance;
  bool _exactMatch = false;
  bool _isVoiceSearching = false;
  bool _didSelectAyah = false;
  int _occurrences = 0;
  List<Map<String, dynamic>> _results = const [];

  @override
  void dispose() {
    if (_isVoiceSearching) {
      _voice.stopVoiceSearchCapture();
    }
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isVoiceSearching) {
      await _voice.stopVoiceSearchCapture();
      if (mounted) setState(() => _isVoiceSearching = false);
      return;
    }
    setState(() => _isVoiceSearching = true);
    final ok = await _voice.startVoiceSearchCapture(
      (spoken, isFinal) {
        if (!mounted) return;
        final normalized = QuranSurahMetadata.normalizeArabicForSearch(spoken);
        _ctrl.text = normalized;
        _ctrl.selection = TextSelection.collapsed(offset: normalized.length);
        _runSearch(normalized);
        if (isFinal && _results.isNotEmpty) {
          _voice.stopVoiceSearchCapture();
          if (mounted) setState(() => _isVoiceSearching = false);
        }
      },
      onOfflineAyahMatch: (surah, ayah, isConfident, candidates) {
        if (!mounted || _didSelectAyah) return;
        if (isConfident) {
          _didSelectAyah = true;
          _voice.stopVoiceSearchCapture();
          setState(() => _isVoiceSearching = false);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onSelectAyah(surah, ayah);
          });
          return;
        }
        if (candidates.isNotEmpty) {
          setState(() {
            _occurrences = candidates.length;
            _results = [
              for (final (s, a) in candidates) {'surah': s, 'verse': a},
            ];
          });
        }
      },
    );
    if (!ok && mounted) {
      setState(() => _isVoiceSearching = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تشغيل الميكروفون للبحث الصوتي'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _runSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      setState(() {
        _occurrences = 0;
        _results = const [];
      });
      return;
    }

    final res = searchWords(trimmed, limit: 80, exactMatch: _exactMatch);
    final rawList = (res['result'] as List?) ?? const [];
    setState(() {
      _occurrences = (res['occurences'] as int?) ?? rawList.length;
      _results = rawList
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const suggestions = [
      'الرحمن',
      'الله لا إله',
      'العسر',
      'الصابرين',
      'الحمد لله',
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.84,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _runSearch,
                decoration: InputDecoration(
                  hintText: _isVoiceSearching
                      ? 'استمع الآن... اقرأ جزءاً من الآية للانتقال إليها'
                      : 'ابحث بكلمة أو بالمايك...',
                  prefixIcon: const Icon(CupertinoIcons.search),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_ctrl.text.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _ctrl.clear();
                            _runSearch('');
                          },
                        ),
                      IconButton(
                        tooltip: _isVoiceSearching
                            ? 'إيقاف البحث الصوتي'
                            : 'البحث الصوتي عن آية',
                        onPressed: _toggleVoiceSearch,
                        icon: Icon(
                          _isVoiceSearching
                              ? CupertinoIcons.mic_circle_fill
                              : CupertinoIcons.mic,
                          color: _isVoiceSearching
                              ? Colors.redAccent
                              : AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF212E29) : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('تطابق تام مع التشكيل'),
                    selected: _exactMatch,
                    onSelected: (v) {
                      setState(() => _exactMatch = v);
                      _runSearch(_ctrl.text);
                    },
                  ),
                  const Spacer(),
                  if (_ctrl.text.trim().length >= 2)
                    Text(
                      '${toArabicIndicDigits(_occurrences)} نتيجة',
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            if (_ctrl.text.trim().length < 2)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'اقتراحات البحث',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: suggestions.map((s) {
                        return ActionChip(
                          label: Text(s),
                          onPressed: () {
                            _ctrl.text = s;
                            _runSearch(s);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              )
            else if (_results.isEmpty)
              const Expanded(
                child: Center(
                  child: Text('لم يتم العثور على آيات مطابقة لهذا البحث.'),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: _results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = _results[idx];
                    final s = (item['sora'] as num).toInt();
                    final a = (item['aya_no'] as num).toInt();
                    final page = getPageNumber(s, a);
                    final text = (item['text_emlaey'] as String?) ??
                        QuranTafsirService.getArabicAyahText(s, a) ??
                        '';

                    return Container(
                      decoration: BoxDecoration(
                        color:
                            isDark ? const Color(0xFF212E29) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.22),
                        ),
                      ),
                      child: ListTile(
                        onTap: () => widget.onSelectAyah(s, a),
                        title: Text(
                          text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.65,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'سورة ${QuranSurahMetadata.nameAr(s)} • آية ${toArabicIndicDigits(a)} • ص ${toArabicIndicDigits(page)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
