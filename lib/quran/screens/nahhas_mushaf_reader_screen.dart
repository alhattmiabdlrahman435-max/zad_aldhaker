import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../models/quran_digital_qiraat_models.dart';
import '../models/quran_nahhas_mushaf_models.dart';
import '../models/quran_nahhas_page_models.dart';
import '../services/nahhas_audio_controller.dart';
import '../services/nahhas_bookmarks_store.dart';
import '../services/nahhas_moshaf_layout_registry.dart';
import '../services/nahhas_reader_prefs.dart';
import '../services/nahhas_reading_stats_store.dart';
import '../services/nahhas_moshaf_pack_manager.dart';
import '../services/nahhas_qiraat_decoder.dart';
import '../services/quran_nahhas_mushaf_store.dart';
import '../widgets/reader/nahhas_audio_widgets.dart';
import '../widgets/reader/nahhas_original_page_view.dart';
import '../widgets/reader/nahhas_reader_controls.dart';
import '../widgets/sanaa_mushaf_chrome.dart';
import '../widgets/sheets/nahhas_audio_sheet.dart';
import '../widgets/sheets/nahhas_ayah_action_sheet.dart';
import '../widgets/sheets/nahhas_ayah_search_sheet.dart';
import '../widgets/sheets/nahhas_bookmarks_sheet.dart';
import '../widgets/sheets/nahhas_margin_note_sheet.dart';
import '../widgets/sheets/nahhas_pack_manager_sheet.dart';
import '../widgets/sheets/nahhas_page_navigation_sheet.dart';

/// Section 3 — Sheikh Ali Al-Nahhas Mushaf Reader (strictly Section 3 ONLY).
/// Image-first architecture matching `com.khair.zad`:
/// - Direct online HTTP Range page streaming + automatic local offline caching
///   + optional full-pack offline download.
/// - Exact 2-type rendering (16 body-only Mushafs + 26 with-margin Mushafs
///   with calibrated odd/even `bodyBox` highlights & Auto-Zoom `🔍+`).
/// - Strict per-riwayah reciter filtering and exact `AyahCountMapper` tracking.
class NahhasMushafReaderScreen extends StatefulWidget {
  const NahhasMushafReaderScreen({
    super.key,
    required this.entry,
    this.initialPage,
    this.initialIllustratedMode = true,
    this.preloadedData,
    this.preloadedDigitalData,
    this.preloadedAyahRects,
    this.imageProviderOverride,
  });

  final NahhasMushafCatalogEntry entry;
  final int? initialPage;
  final bool initialIllustratedMode;
  final NahhasMushafData? preloadedData;
  final DigitalQiraatMushafData? preloadedDigitalData;
  final NahhasAyahRectsData? preloadedAyahRects;
  final ImageProvider? imageProviderOverride;

  @override
  State<NahhasMushafReaderScreen> createState() =>
      _NahhasMushafReaderScreenState();
}

class _NahhasMushafReaderScreenState extends State<NahhasMushafReaderScreen> {
  PageController? _pageCtrl;

  late NahhasMushafCatalogEntry _entry = widget.entry;
  NahhasMushafData? _mushafData;
  DigitalQiraatMushafData? _digitalData;
  NahhasAyahRectsData? _ayahRects;
  Map<String, NahhasMarginNote> _notesById = const {};
  NahhasMoshafLayout _layout = NahhasMoshafLayout.defaultBodyOnly;
  String _effectivePackUrl = '';
  String _storageKey = '';
  String? _error;

  int _currentPage = 1;
  bool _autoZoomBody = false;
  bool? _darkOverride;
  NahhasAyahObject? _selectedAyah;

  @override
  void initState() {
    super.initState();
    NahhasAudioController.instance.addListener(_onAudioChanged);
    NahhasAudioController.instance.onPageTurnRequested = _onAudioPageTurn;
    unawaited(NahhasBookmarksStore.instance.ensureLoaded());
    unawaited(NahhasReaderPrefs.instance.ensureLoaded().then((_) {
      NahhasReaderPrefs.instance.applyWakeLock(NahhasReaderPrefs.instance.keepScreenOn);
    }));
    _initForEntry(_entry, initialPageOverride: widget.initialPage);
  }

  void _onAudioChanged() {
    if (!mounted) return;
    final active = NahhasAudioController.instance.activeAyah;
    if (active != null && active != _selectedAyah) {
      setState(() => _selectedAyah = active);
    }
  }

  void _onAudioPageTurn(int targetPage) {
    if (!mounted || targetPage == _currentPage) return;
    _jumpToPage(targetPage);
  }

  Future<void> _initForEntry(
    NahhasMushafCatalogEntry entry, {
    int? initialPageOverride,
  }) async {
    try {
      await NahhasMoshafLayoutRegistry.instance.ensureLoaded();
      final results = await Future.wait<dynamic>([
        (widget.preloadedData != null && entry.id == widget.entry.id)
            ? Future.value(widget.preloadedData!)
            : QuranNahhasMushafStore.instance.loadMushaf(entry),
        (widget.preloadedDigitalData != null && entry.id == widget.entry.id)
            ? Future.value(widget.preloadedDigitalData!)
            : QuranNahhasMushafStore.instance.loadDigitalPages(entry),
        (widget.preloadedAyahRects != null && entry.id == widget.entry.id)
            ? Future.value(widget.preloadedAyahRects!)
            : QuranNahhasMushafStore.instance.loadAyahRects(entry),
        initialPageOverride != null
            ? Future.value(initialPageOverride)
            : QuranNahhasMushafStore.instance.loadLastDigitalPage(entry.id),
        NahhasMoshafPackManager.instance.loadCustomPackUrl(entry.id),
      ]);
      unawaited(NahhasQiraatDecoder.instance.ensureLoaded());
      unawaited(
        QuranNahhasMushafStore.instance.isIllustratedPackDownloaded(entry.id),
      );
      await NahhasAudioController.instance.configureForMushaf(
        mushafId: entry.id,
        rawiIndices: entry.rawiIndices,
        defaultReciterId: entry.defaultReciterId,
      );

      final data = results[0] as NahhasMushafData;
      final digital = results[1] as DigitalQiraatMushafData;
      final rects = results[2] as NahhasAyahRectsData;
      final savedPage = (results[3] as int).clamp(1, digital.totalPages);
      final customUrl = results[4] as String?;
      final packUrl = (customUrl != null && customUrl.isNotEmpty)
          ? customUrl
          : entry.illustratedPackUrl;
      final storageKey = NahhasMoshafPackManager.storageKeyFor(
        entry.id,
        packUrl,
      );
      unawaited(
        QuranNahhasMushafStore.instance.isIllustratedPackDownloaded(storageKey),
      );
      final layout = NahhasMoshafLayoutRegistry.instance.layoutForPackUrl(
        packUrl,
      );
      final notesMap = {for (final n in data.notes) n.id: n};

      if (!mounted) return;
      _pageCtrl?.dispose();
      _pageCtrl = PageController(initialPage: savedPage - 1);
      setState(() {
        _entry = entry;
        _mushafData = data;
        _digitalData = digital;
        _ayahRects = rects;
        _notesById = notesMap;
        _effectivePackUrl = packUrl;
        _storageKey = storageKey;
        _layout = layout;
        _currentPage = savedPage;
        _autoZoomBody = false;
        _selectedAyah = null;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'تعذّر تحميل بيانات مصحف النحاس محلياً: $e');
    }
  }

  @override
  void dispose() {
    NahhasAudioController.instance.removeListener(_onAudioChanged);
    if (NahhasAudioController.instance.onPageTurnRequested == _onAudioPageTurn) {
      NahhasAudioController.instance.onPageTurnRequested = null;
    }
    unawaited(NahhasReaderPrefs.instance.applyWakeLock(false));
    _pageCtrl?.dispose();
    super.dispose();
  }

  void _jumpToPage(int page) {
    final data = _digitalData;
    final ctrl = _pageCtrl;
    if (data == null || ctrl == null) return;
    final clamped = page.clamp(1, data.totalPages);
    if (ctrl.hasClients) ctrl.jumpToPage(clamped - 1);
    final audio = NahhasAudioController.instance;
    setState(() {
      _currentPage = clamped;
      _selectedAyah = audio.activePage == clamped ? audio.activeAyah : null;
    });
    QuranNahhasMushafStore.instance.saveLastDigitalPage(_entry.id, clamped);
  }

  Future<void> _openNavigationSheet() async {
    final data = _digitalData;
    if (data == null) return;
    final target = await showNahhasPageNavigationSheet(context: context, digitalData: data, currentPage: _currentPage);
    if (target != null && mounted) _jumpToPage(target);
  }

  Future<void> _openQuickMushafSwitcher() async {
    final picked = await showNahhasQuickSwitcherSheet(context: context, currentMushafId: _entry.id);
    if (picked != null && picked.id != _entry.id && mounted) {
      unawaited(NahhasAudioController.instance.stop());
      await _initForEntry(picked, initialPageOverride: _currentPage);
    }
  }

  void _openAyahSheet(
    int surah,
    int ayahKufi,
    int ayahMadani, {
    NahhasAyahObject? ayahObject,
  }) {
    final notes =
        _mushafData?.notesForAyah(surah, ayahMadani, includeUnreviewed: true) ??
        const [];
    showNahhasAyahActionSheet(
      context: context,
      surah: surah,
      ayah: ayahKufi,
      ayahMadani: ayahMadani,
      pdfPage: _currentPage,
      nahhasMarginNotes: notes,
      marginsResolver: (s, aM) =>
          _mushafData?.notesForAyah(s, aM, includeUnreviewed: true) ?? const [],
      ayahRects: _ayahRects,
      ayahObject: ayahObject,
      mushafId: _entry.id,
      mushafTitle: _entry.title,
      rawiLabel: _entry.rawi,
      rawiIndices: _entry.rawiIndices,
      onJumpToAyah: (s, a) {
        if (_digitalData != null) {
          _jumpToPage(_digitalData!.pageForSurahAyah(s, a));
        }
      },
    );
  }

  void _handleSelectIllustratedAyah(NahhasAyahObject obj) {
    setState(() => _selectedAyah = obj);
    _openAyahSheet(obj.surah, obj.ayahKufi, obj.ayahMadani, ayahObject: obj);
  }

  void _openMarginSheet(NahhasMarginNote n) {
    final sName = n.surah != null
        ? (_digitalData?.surahByNumber(n.surah!)?.name ?? '')
        : '';
    showNahhasMarginNoteSheet(
      context: context,
      note: n,
      surahName: sName,
      fontFamily: 'UthmanicHafs',
      mushafTitle: _entry.title,
    );
  }

  void _openPageMarginsSheet() {
    final data = _digitalData;
    if (data == null) return;
    final pg = data.pageByNumber(_currentPage);
    final ids = <String>[
      for (final blk in pg.blocks)
        for (final a in blk.ayahs) ...a.noteIds,
      ...pg.footnoteIds,
    ];
    final pageNotes = ids
        .map((id) => _notesById[id])
        .whereType<NahhasMarginNote>()
        .toList(growable: false);
    showNahhasPageMarginsListSheet(
      context: context,
      pdfPage: pg.page,
      pageNotes: pageNotes,
      onSelectNote: _openMarginSheet,
      mushafTitle: _entry.title,
    );
  }

  Future<void> _openPackManager() async {
    await showNahhasPackManagerSheet(context: context, entry: _entry);
    final customUrl = await NahhasMoshafPackManager.instance.loadCustomPackUrl(
      _entry.id,
    );
    final nextUrl = (customUrl != null && customUrl.isNotEmpty)
        ? customUrl
        : _entry.illustratedPackUrl;
    final nextKey = NahhasMoshafPackManager.storageKeyFor(_entry.id, nextUrl);
    await QuranNahhasMushafStore.instance.isIllustratedPackDownloaded(nextKey);
    if (!mounted) return;
    setState(() {
      _effectivePackUrl = nextUrl;
      _storageKey = nextKey;
    });
  }

  void _openAudioSheet() {
    final rects = _ayahRects;
    final data = _digitalData;
    if (rects == null || data == null) return;
    final pg = data.pageByNumber(_currentPage);
    showNahhasAudioSheet(
      context: context,
      currentPage: _currentPage,
      currentSurah: pg.blocks.isNotEmpty ? pg.blocks.first.surah : 1,
      ayahRects: rects,
      selectedAyah: _selectedAyah,
      rawiLabel: _entry.rawi,
      availableReciters: NahhasAudioController.instance.allowedReciters,
    );
  }

  void _openSettingsSheet(bool isDark) => showNahhasReaderSettingsSheet(
    context: context, isDark: isDark, isIllustratedMode: true,
    onIllustratedModeChanged: (_) {},
    onDarkChanged: (v) => setState(() => _darkOverride = v),
    showAutoZoom: true, autoZoomActive: _autoZoomBody,
    onAutoZoomChanged: (v) => setState(() => _autoZoomBody = v),
    onOpenPackManager: _openPackManager, onJumpToPage: _jumpToPage,
    entry: _entry, currentPage: _currentPage,
    onOpenBookmarks: () => showNahhasBookmarksSheet(
      context: context, mushafId: _entry.id, mushafTitle: _entry.title, onJumpToPage: _jumpToPage,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isDark =
        _darkOverride ?? (Theme.of(context).brightness == Brightness.dark);
    final bg = isDark ? const Color(0xFF0F1318) : const Color(0xFFF3F4F6);
    final barBg = isDark ? const Color(0xFF162235) : const Color(0xFFFDFBF5);
    final textColor = isDark
        ? const Color(0xFFF1F5F9)
        : const Color(0xFF1B1F1D);
    final mutedColor = isDark
        ? const Color(0xFF9AA5B1)
        : AppColors.textSecondary;

    final data = _digitalData;
    final rects = _ayahRects;
    final mData = _mushafData;
    final page = data?.pageByNumber(_currentPage);
    final surahLabel = (page != null && page.blocks.isNotEmpty)
        ? 'سورة ${page.blocks.first.name}'
        : _entry.title;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: barBg,
          foregroundColor: textColor,
          iconTheme: IconThemeData(color: textColor),
          elevation: 0,
          centerTitle: true,
          title: NahhasReaderTitlePill(
            title: _entry.title,
            subtitle: page != null
                ? '$surahLabel • ص ${toArabicIndicDigits(page.page)}'
                : null,
            isDark: isDark,
            bg: bg,
            textColor: textColor,
            mutedColor: mutedColor,
            onTap: _openQuickMushafSwitcher,
          ),
          actions: [
            IconButton(
              key: const Key('nahhas_audio_btn'),
              tooltip: 'التلاوة والتحميل (${_entry.rawi})',
              onPressed: data == null ? null : _openAudioSheet,
              icon: const Icon(CupertinoIcons.speaker_2_fill, size: 19),
            ),
            IconButton(
              key: const Key('nahhas_dark_mode_btn'),
              tooltip: 'الوضع الليلي',
              onPressed: () => setState(() => _darkOverride = !isDark),
              icon: Icon(
                isDark ? CupertinoIcons.sun_max_fill : CupertinoIcons.moon_fill,
                size: 19,
              ),
            ),
            IconButton(
              key: const Key('nahhas_page_margins_btn'),
              tooltip: 'هوامش وخلافات الصفحة',
              onPressed: data == null ? null : _openPageMarginsSheet,
              icon: const Icon(CupertinoIcons.doc_text_search, size: 19),
            ),
            IconButton(
              key: const Key('nahhas_reader_settings_btn'),
              tooltip: 'إعدادات العرض',
              onPressed: () => _openSettingsSheet(isDark),
              icon: const Icon(CupertinoIcons.slider_horizontal_3, size: 19),
            ),
          ],
        ),
        body: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!, textAlign: TextAlign.center),
                ),
              )
            : data == null ||
                  rects == null ||
                  mData == null ||
                  _pageCtrl == null
            ? const Center(child: CupertinoActivityIndicator())
            : PageView.builder(
                key: const Key('nahhas_dual_pageview'),
                controller: _pageCtrl,
                physics: const BouncingScrollPhysics(),
                itemCount: data.totalPages,
                onPageChanged: (i) {
                  final next = i + 1;
                  final audio = NahhasAudioController.instance;
                  setState(() {
                    _currentPage = next;
                    _selectedAyah = audio.activePage == next
                        ? audio.activeAyah
                        : null;
                  });
                  QuranNahhasMushafStore.instance.saveLastDigitalPage(_entry.id, next);
                  unawaited(NahhasReadingStatsStore.instance.recordPageVisit(next));
                },
                itemBuilder: (_, i) {
                  Widget buildSingle(int idx) {
                    final pNum = idx + 1;
                    return NahhasOriginalPageView(
                      mushafId: _storageKey, packUrl: _effectivePackUrl,
                      pageNumber: pNum, layout: _layout, fontFamily: 'UthmanicHafs',
                      digitalPage: data.pages[idx], notesById: _notesById,
                      ayahRectsData: rects, isDark: isDark, autoZoomBody: _autoZoomBody,
                      selectedAyah: _selectedAyah,
                      localImageFile: QuranNahhasMushafStore.instance.localIllustratedPageFileSync(_storageKey, pNum),
                      onSelectAyah: _handleSelectIllustratedAyah,
                      onTapMarginNote: _openMarginSheet,
                      onToggleAutoZoom: () => setState(() => _autoZoomBody = !_autoZoomBody),
                      onRequestDownloadPack: _openPackManager,
                      imageProviderOverride: widget.imageProviderOverride,
                    );
                  }
                  final isLand = MediaQuery.of(context).orientation == Orientation.landscape;
                  if (isLand && NahhasReaderPrefs.instance.landscapeTwoPages && i + 1 < data.totalPages) {
                    return Row(children: [Expanded(child: buildSingle(i)), const VerticalDivider(width: 1), Expanded(child: buildSingle(i + 1))]);
                  }
                  return buildSingle(i);
                },
              ),
        bottomNavigationBar: data == null || page == null
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NahhasAudioMiniBar(
                    barBg: barBg, textColor: textColor, mutedColor: mutedColor,
                    onOpenAudioSheet: _openAudioSheet,
                  ),
                  NahhasReaderBottomBar(
                    currentPage: page.page, totalPages: data.totalPages, jozz: page.jozz,
                    isIllustratedMode: true, showAutoZoom: true, autoZoomActive: _autoZoomBody,
                    onToggleAutoZoom: () => setState(() => _autoZoomBody = !_autoZoomBody),
                    onOpenPackManager: _openPackManager,
                    onOpenSearch: () => showNahhasAyahSearchSheet(
                      context: context,
                      onSelectHit: (pg, s, a) {
                        _jumpToPage(pg);
                        final match = _ayahRects?.ayahsOnPage(pg).where((o) => o.surah == s && o.ayahKufi == a);
                        if (match != null && match.isNotEmpty) setState(() => _selectedAyah = match.first);
                      },
                    ),
                    barBg: barBg, textColor: textColor, mutedColor: mutedColor,
                    onPrevPage: page.page > 1 ? () => _jumpToPage(page.page - 1) : null,
                    onNextPage: page.page < data.totalPages ? () => _jumpToPage(page.page + 1) : null,
                    onOpenNav: _openNavigationSheet,
                  ),
                ],
              ),
      ),
    );
  }
}
