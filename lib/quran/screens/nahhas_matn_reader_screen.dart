import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/nahhas_books_models.dart';
import '../services/nahhas_books_store.dart';
import '../widgets/nahhas_matn_widgets.dart';
import '../widgets/sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Offline Arabic poetic reader for classical Mutoon (الشاطبية، الجزرية، تحفة الأطفال).
class NahhasMatnReaderScreen extends StatefulWidget {
  const NahhasMatnReaderScreen({super.key, required this.entry});

  final NahhasBookEntry entry;

  @override
  State<NahhasMatnReaderScreen> createState() => _NahhasMatnReaderScreenState();
}

class _NahhasMatnReaderScreenState extends State<NahhasMatnReaderScreen> {
  final ScrollController _scroll = ScrollController();
  NahhasMatnContent? _content;
  bool _loading = true;
  String? _error;

  String _search = '';
  bool _showSearch = false;
  bool _bookmarksOnly = false;
  Set<int> _bookmarks = {};
  double _fontSize = 18.0;
  int _themeIdx = 0; // 0: light, 1: warm parchment, 2: dark

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        NahhasBooksStore.instance.loadMatn(widget.entry.id),
        NahhasBooksStore.instance.loadMatnBookmarks(widget.entry.id),
        NahhasBooksStore.instance.loadMatnFontSize(),
        NahhasBooksStore.instance.loadReaderThemeIndex(),
      ]);
      final content = results[0] as NahhasMatnContent?;
      if (!mounted) return;
      setState(() {
        _content = content;
        _bookmarks = results[1] as Set<int>;
        _fontSize = results[2] as double;
        _themeIdx = results[3] as int;
        _loading = false;
        if (content == null) _error = 'تعذر تحميل نص المتن';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  List<NahhasMatnVerse> get _filteredVerses {
    final c = _content;
    if (c == null) return const [];
    final q = NahhasBooksStore.normalizeArabic(_search);
    return c.verses.where((v) {
      if (_bookmarksOnly && !_bookmarks.contains(v.number)) return false;
      if (q.isEmpty) return true;
      return NahhasBooksStore.normalizeArabic(v.fullText).contains(q) ||
          NahhasBooksStore.normalizeArabic(v.chapter).contains(q) ||
          v.number.toString() == _search.trim();
    }).toList(growable: false);
  }

  Color get _bg => switch (_themeIdx) {
    1 => const Color(0xFFF6EFE0),
    2 => const Color(0xFF121614),
    _ => const Color(0xFFFAF9F5),
  };

  Color get _cardBg => switch (_themeIdx) {
    1 => const Color(0xFFFCF7EC),
    2 => const Color(0xFF1B221E),
    _ => Colors.white,
  };

  Color get _fg => switch (_themeIdx) {
    1 => const Color(0xFF2B2111),
    2 => const Color(0xFFEAECE9),
    _ => const Color(0xFF1A201D),
  };

  Color get _muted => switch (_themeIdx) {
    1 => const Color(0xFF6E5C3E),
    2 => const Color(0xFF9AA7A0),
    _ => const Color(0xFF5D6A63),
  };

  void _cycleTheme() {
    final next = (_themeIdx + 1) % 3;
    setState(() => _themeIdx = next);
    unawaited(NahhasBooksStore.instance.saveReaderThemeIndex(next));
  }

  void _changeFont(double delta) {
    final next = (_fontSize + delta).clamp(14.0, 28.0);
    setState(() => _fontSize = next);
    unawaited(NahhasBooksStore.instance.saveMatnFontSize(next));
  }

  void _jumpToVerse(int verseNum) {
    setState(() {
      _search = '';
      _bookmarksOnly = false;
    });
    unawaited(
      NahhasBooksStore.instance.saveLastPosition(widget.entry.id, verseNum),
    );
    final idx = (verseNum - 1).clamp(0, (_content?.verses.length ?? 1) - 1);
    final estOffset = idx * (_fontSize * 5.2 + 24);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        estOffset.clamp(0.0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final verses = _filteredVerses;
    final hasMultipleChapters = (_content?.chapters.length ?? 0) > 1;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          foregroundColor: _fg,
          elevation: 0,
          title: Text(
            widget.entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _fg),
          ),
          actions: [
            IconButton(
              tooltip: 'بحث في الأبيات',
              icon: Icon(
                _showSearch ? CupertinoIcons.xmark : CupertinoIcons.search,
                size: 20,
              ),
              onPressed: () => setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) _search = '';
              }),
            ),
            if (hasMultipleChapters)
              IconButton(
                tooltip: 'فهرس الأبواب',
                icon: const Icon(CupertinoIcons.list_bullet, size: 21),
                onPressed: () => showNahhasMatnChaptersSheet(
                  context: context,
                  chapters: _content?.chapters ?? const [],
                  cardBg: _cardBg,
                  fgColor: _fg,
                  mutedColor: _muted,
                  onSelectVerse: _jumpToVerse,
                ),
              ),
            IconButton(
              tooltip: 'العلامات المحفوظة',
              icon: Icon(
                _bookmarksOnly
                    ? CupertinoIcons.bookmark_fill
                    : CupertinoIcons.bookmark,
                size: 19,
                color: _bookmarksOnly ? const Color(0xFFB4842E) : _fg,
              ),
              onPressed: () => setState(() => _bookmarksOnly = !_bookmarksOnly),
            ),
            IconButton(
              tooltip: 'تغيير سمة القراءة',
              icon: Icon(
                _themeIdx == 2 ? CupertinoIcons.sun_max : CupertinoIcons.moon,
                size: 19,
              ),
              onPressed: _cycleTheme,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!, style: TextStyle(color: _muted)))
                : Column(
                    children: [
                      if (_showSearch)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          child: TextField(
                            autofocus: true,
                            onChanged: (v) => setState(() => _search = v),
                            style: TextStyle(color: _fg, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'ابحث بكلمة أو رقم البيت (بدون تشكيل)...',
                              hintStyle: TextStyle(color: _muted, fontSize: 12.5),
                              filled: true,
                              fillColor: _cardBg,
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: verses.isEmpty
                            ? Center(
                                child: Text(
                                  _bookmarksOnly
                                      ? 'لا توجد أبيات معلّمة بعد.'
                                      : 'لا توجد أبيات مطابقة للبحث.',
                                  style: TextStyle(color: _muted),
                                ),
                              )
                            : ListView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(14, 6, 14, 80),
                                itemCount: verses.length,
                                itemBuilder: (_, i) {
                                  final v = verses[i];
                                  return NahhasMatnVerseCard(
                                    verse: v,
                                    showHeader: hasMultipleChapters &&
                                        (i == 0 ||
                                            verses[i - 1].chapter != v.chapter),
                                    isBookmarked: _bookmarks.contains(v.number),
                                    fontSize: _fontSize,
                                    cardBg: _cardBg,
                                    fgColor: _fg,
                                    mutedColor: _muted,
                                    onTap: () => showNahhasMatnVerseActions(
                                      context: context,
                                      matnTitle: widget.entry.title,
                                      verse: v,
                                      isBookmarked: _bookmarks.contains(v.number),
                                      cardBg: _cardBg,
                                      fgColor: _fg,
                                      onToggleBookmark: () async {
                                        final next = await NahhasBooksStore
                                            .instance
                                            .toggleMatnBookmark(
                                          widget.entry.id,
                                          v.number,
                                        );
                                        if (mounted) {
                                          setState(() => _bookmarks = next);
                                        }
                                      },
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
        bottomNavigationBar: Material(
          color: _cardBg,
          elevation: 4,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 50,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(
                      '${toArabicIndicDigits(verses.length)} بيت',
                      style: TextStyle(fontSize: 12, color: _muted),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'تصغير الخط',
                      icon: Text(
                        'أ-',
                        style: TextStyle(
                          color: _fg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: () => _changeFont(-1.5),
                    ),
                    IconButton(
                      tooltip: 'تكبير الخط',
                      icon: Text(
                        'أ+',
                        style: TextStyle(
                          color: _fg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: () => _changeFont(1.5),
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
}
