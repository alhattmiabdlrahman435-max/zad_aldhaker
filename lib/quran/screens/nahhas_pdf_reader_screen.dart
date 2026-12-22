import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../models/nahhas_books_models.dart';
import '../services/nahhas_books_store.dart';
import '../services/nahhas_pdf_bridge.dart';
import '../widgets/sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Native Android `PdfRenderer`-backed reader for Section 3's 17 Sheikh Ali Al-Nahhas PDF books.
class NahhasPdfReaderScreen extends StatefulWidget {
  const NahhasPdfReaderScreen({
    super.key,
    required this.entry,
    required this.filePath,
  });

  final NahhasBookEntry entry;
  final String filePath;

  @override
  State<NahhasPdfReaderScreen> createState() => _NahhasPdfReaderScreenState();
}

class _NahhasPdfReaderScreenState extends State<NahhasPdfReaderScreen> {
  static const int _maxCachedPages = 10;

  PageController? _pageController;
  int _pageCount = 0;
  int _currentPage = 1;
  bool _loading = true;
  String? _error;
  int _tintMode = 0; // 0: normal, 1: warm sepia, 2: inverted dark

  final Map<int, Uint8List> _pageCache = {};
  final List<int> _lruOrder = [];
  final Set<int> _inFlight = {};

  @override
  void initState() {
    super.initState();
    unawaited(_initPdf());
  }

  @override
  void dispose() {
    _pageController?.dispose();
    unawaited(NahhasPdfBridge.close());
    super.dispose();
  }

  Future<void> _initPdf() async {
    try {
      final info = await NahhasPdfBridge.open(widget.filePath);
      final savedPage =
          await NahhasBooksStore.instance.loadLastPosition(widget.entry.id);
      final savedTheme =
          await NahhasBooksStore.instance.loadReaderThemeIndex();
      final count = info.pageCount.clamp(0, 5000);
      final start = count > 0 ? savedPage.clamp(1, count) : 1;
      if (!mounted) return;
      _pageController = PageController(initialPage: start - 1);
      setState(() {
        _pageCount = count;
        _currentPage = start;
        _tintMode = savedTheme;
        _loading = false;
      });
      unawaited(_ensurePage(start - 1));
      if (start < count) unawaited(_ensurePage(start));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر فتح ملف الكتاب: $e';
        _loading = false;
      });
    }
  }

  Future<void> _ensurePage(int pageIndex) async {
    if (pageIndex < 0 || pageIndex >= _pageCount) return;
    if (_pageCache.containsKey(pageIndex) || _inFlight.contains(pageIndex)) {
      return;
    }
    _inFlight.add(pageIndex);
    try {
      final bytes = await NahhasPdfBridge.renderPage(
        path: widget.filePath,
        pageIndex: pageIndex,
        widthPx: 1320,
      );
      if (!mounted) return;
      _pageCache[pageIndex] = bytes;
      _lruOrder.remove(pageIndex);
      _lruOrder.add(pageIndex);
      while (_lruOrder.length > _maxCachedPages) {
        final evict = _lruOrder.removeAt(0);
        _pageCache.remove(evict);
      }
      setState(() {});
    } catch (_) {
      // Keep UI responsive; user can swipe back/forth to retry.
    } finally {
      _inFlight.remove(pageIndex);
    }
  }

  void _cycleTint() {
    final next = (_tintMode + 1) % 3;
    setState(() => _tintMode = next);
    unawaited(NahhasBooksStore.instance.saveReaderThemeIndex(next));
  }

  Future<void> _jumpDialog() async {
    final ctrl = TextEditingController(text: '$_currentPage');
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('الانتقال إلى صفحة'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              hintText: '١ - ${toArabicIndicDigits(_pageCount)}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final n = int.tryParse(ctrl.text.trim());
                Navigator.of(ctx).pop(n);
              },
              child: const Text('انتقال'),
            ),
          ],
        ),
      ),
    );
    if (target == null || _pageCount <= 0) return;
    final clamped = target.clamp(1, _pageCount);
    _pageController?.jumpToPage(clamped - 1);
  }

  ColorFilter? get _activeFilter => switch (_tintMode) {
    1 => const ColorFilter.mode(Color(0xFFEEE0C4), BlendMode.multiply),
    2 => const ColorFilter.matrix(<double>[
      -0.92, 0, 0, 0, 238,
      0, -0.92, 0, 0, 236,
      0, 0, -0.92, 0, 232,
      0, 0, 0, 1, 0,
    ]),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final isDark = _tintMode == 2;
    final chromeBg = isDark ? const Color(0xFF151917) : Colors.white;
    final chromeFg = isDark ? const Color(0xFFE9ECEA) : const Color(0xFF1A201D);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0C0F0D) : const Color(0xFFEAE8E1),
        appBar: AppBar(
          backgroundColor: chromeBg,
          foregroundColor: chromeFg,
          elevation: 0.5,
          title: Text(
            widget.entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: chromeFg),
          ),
          actions: [
            if (_pageCount > 0)
              IconButton(
                tooltip: 'انتقال إلى صفحة',
                icon: const Icon(CupertinoIcons.number_square, size: 20),
                onPressed: _jumpDialog,
              ),
            IconButton(
              tooltip: 'وضع القراءة',
              icon: Icon(
                _tintMode == 2
                    ? CupertinoIcons.sun_max
                    : _tintMode == 1
                        ? CupertinoIcons.book
                        : CupertinoIcons.moon,
                size: 19,
              ),
              onPressed: _cycleTint,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: chromeFg, fontSize: 14),
                      ),
                    ),
                  )
                : PageView.builder(
                    controller: _pageController,
                    itemCount: _pageCount,
                    onPageChanged: (idx) {
                      final page = idx + 1;
                      setState(() => _currentPage = page);
                      unawaited(NahhasBooksStore.instance
                          .saveLastPosition(widget.entry.id, page));
                      unawaited(_ensurePage(idx));
                      unawaited(_ensurePage(idx + 1));
                      unawaited(_ensurePage(idx - 1));
                    },
                    itemBuilder: (_, idx) {
                      final bytes = _pageCache[idx];
                      if (bytes == null) {
                        unawaited(_ensurePage(idx));
                        return const Center(child: CircularProgressIndicator());
                      }
                      Widget img = Image.memory(
                        bytes,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      );
                      final filter = _activeFilter;
                      if (filter != null) {
                        img = ColorFiltered(colorFilter: filter, child: img);
                      }
                      return InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Center(child: img),
                      );
                    },
                  ),
        bottomNavigationBar: _pageCount <= 0
            ? null
            : Material(
                color: chromeBg,
                elevation: 4,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 58,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Text(
                            'ص ${toArabicIndicDigits(_currentPage)} / ${toArabicIndicDigits(_pageCount)}',
                            style: TextStyle(
                              color: chromeFg,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Slider(
                              value: _currentPage
                                  .toDouble()
                                  .clamp(1, _pageCount.toDouble()),
                              min: 1,
                              max: _pageCount.toDouble().clamp(1, 5000),
                              activeColor: const Color(0xFF174C3C),
                              onChanged: (v) {
                                final p = v.round().clamp(1, _pageCount);
                                _pageController?.jumpToPage(p - 1);
                              },
                            ),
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
