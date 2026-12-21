import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../models/quran_digital_qiraat_models.dart';
import '../../models/quran_nahhas_mushaf_models.dart';
import '../../models/quran_nahhas_page_models.dart';
import '../../services/nahhas_audio_controller.dart';
import '../../services/nahhas_bookmarks_store.dart';
import '../../services/nahhas_moshaf_layout_registry.dart';
import '../../services/nahhas_reader_prefs.dart';
import '../../services/nahhas_remote_zip_streamer.dart';
import '../../services/qiraat_usool_highlighter.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;
import 'nahhas_original_page_parts.dart';

/// Authentic Sheikh Ali Al-Nahhas illustrated Mushaf page viewer (Section 3 ONLY).
/// - Instant direct online streaming (HTTP Range ZIP) + automatic offline cache.
/// - Unified margins & Auto-Zoom (`🔍+` or double-tap) on ALL 52 Mushafs:
///   1) `body_only` (16 Mushafs, e.g. Qaloon/Warsh): shows right margin column
///      (28% / 72%) by default; Auto-Zoom hides the margin column for 100% width.
///   2) `with_margin` (26 Mushafs, e.g. Twasot/Ashra): displays full uncropped
///      page with its printed margin; Auto-Zoom crops into `bodyBox` to hide
///      the printed margin and enlarge the 15-line Quran frame.
/// - Live `ListenableBuilder` on `NahhasAudioController` for real-time ayah
///   highlighting during Ayah, Page, and Surah playback.
class NahhasOriginalPageView extends StatefulWidget {
  const NahhasOriginalPageView({
    super.key,
    required this.mushafId,
    required this.packUrl,
    required this.pageNumber,
    required this.layout,
    required this.ayahRectsData,
    required this.isDark,
    required this.autoZoomBody,
    required this.selectedAyah,
    required this.localImageFile,
    required this.onSelectAyah,
    required this.onToggleAutoZoom,
    required this.onRequestDownloadPack,
    this.fontFamily = 'UthmanicHafs',
    this.digitalPage,
    this.notesById = const {},
    this.onTapMarginNote,
    this.imageProviderOverride,
  });

  final String mushafId;
  final String packUrl;
  final int pageNumber;
  final NahhasMoshafLayout layout;
  final NahhasAyahRectsData ayahRectsData;
  final bool isDark;
  final bool autoZoomBody;
  final NahhasAyahObject? selectedAyah;
  final File? localImageFile;
  final ValueChanged<NahhasAyahObject> onSelectAyah;
  final VoidCallback onToggleAutoZoom;
  final VoidCallback onRequestDownloadPack;
  final String fontFamily;
  final DigitalQiraatPage? digitalPage;
  final Map<String, NahhasMarginNote> notesById;
  final ValueChanged<NahhasMarginNote>? onTapMarginNote;
  final ImageProvider? imageProviderOverride;

  @override
  State<NahhasOriginalPageView> createState() => _NahhasOriginalPageViewState();
}

class _NahhasOriginalPageViewState extends State<NahhasOriginalPageView> {
  File? _streamedFile;
  bool _loadingRemote = false;
  String? _remoteError;

  @override
  void initState() {
    super.initState();
    _ensurePageAvailable();
  }

  @override
  void didUpdateWidget(covariant NahhasOriginalPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mushafId != widget.mushafId ||
        oldWidget.pageNumber != widget.pageNumber ||
        oldWidget.packUrl != widget.packUrl ||
        oldWidget.localImageFile?.path != widget.localImageFile?.path) {
      _streamedFile = null;
      _remoteError = null;
      _ensurePageAvailable();
    }
  }

  void _ensurePageAvailable() {
    if (widget.imageProviderOverride != null || widget.localImageFile != null) {
      if (widget.packUrl.isNotEmpty) {
        NahhasRemoteZipStreamer.instance.prefetchNeighbors(
          mushafId: widget.mushafId,
          zipUrl: widget.packUrl,
          currentPage: widget.pageNumber,
        );
      }
      return;
    }
    if (widget.packUrl.trim().isEmpty) return;
    unawaited(_fetchRemotePage());
  }

  Future<void> _fetchRemotePage() async {
    if (_loadingRemote) return;
    setState(() {
      _loadingRemote = true;
      _remoteError = null;
    });
    final f = await NahhasRemoteZipStreamer.instance.fetchPage(
      mushafId: widget.mushafId,
      zipUrl: widget.packUrl,
      page: widget.pageNumber,
    );
    if (!mounted) return;
    if (f != null && f.existsSync()) {
      setState(() {
        _streamedFile = f;
        _loadingRemote = false;
      });
      NahhasRemoteZipStreamer.instance.prefetchNeighbors(
        mushafId: widget.mushafId,
        zipUrl: widget.packUrl,
        currentPage: widget.pageNumber,
      );
    } else {
      setState(() {
        _loadingRemote = false;
        _remoteError = NahhasRemoteZipStreamer.instance
                .lastError(widget.mushafId) ??
            'تعذّر تحميل الصفحة — تأكد من الاتصال بالإنترنت أو حمّل المصحف كاملاً.';
      });
    }
  }

  List<({NahhasMarginNote note, int ayahNum})> _collectPageMargins() {
    final dp = widget.digitalPage;
    if (dp == null) return const [];
    final out = <({NahhasMarginNote note, int ayahNum})>[];
    final seen = <String>{};
    for (final blk in dp.blocks) {
      for (final a in blk.ayahs) {
        for (final id in a.noteIds) {
          final n = widget.notesById[id];
          if (n != null && seen.add(n.id)) {
            out.add((note: n, ayahNum: a.number));
          }
        }
      }
    }
    return out;
  }

  void _handleHit(Offset localPos, Size boxSize, Rect activeBodyBox) {
    if (boxSize.width <= 0 || boxSize.height <= 0) return;
    final nx = (localPos.dx / boxSize.width).clamp(0.0, 1.0);
    final ny = (localPos.dy / boxSize.height).clamp(0.0, 1.0);
    if (nx < activeBodyBox.left ||
        nx > activeBodyBox.right ||
        ny < activeBodyBox.top ||
        ny > activeBodyBox.bottom) {
      return;
    }
    final relX = ((nx - activeBodyBox.left) / activeBodyBox.width).clamp(0.0, 1.0);
    final relY = ((ny - activeBodyBox.top) / activeBodyBox.height).clamp(0.0, 1.0);
    final hit = widget.ayahRectsData.hitTest(widget.pageNumber, Offset(relX, relY));
    if (hit != null) {
      widget.onSelectAyah(hit);
    }
  }

  Widget _buildMissingPrompt(Color sheetBg, Color ink, Color muted) {
    return Container(
      key: Key('nahhas_illustrated_frame_${widget.pageNumber}'),
      color: sheetBg,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(22),
      child: _loadingRemote
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CupertinoActivityIndicator(radius: 14),
                const SizedBox(height: 12),
                Text(
                  'جاري فتح صفحة ${toArabicIndicDigits(widget.pageNumber)} مباشرةً...',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'تُحفظ الصفحة تلقائياً للعمل لاحقاً بدون إنترنت',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ],
            )
          : Column(
              key: const Key('nahhas_pack_missing_prompt'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.wifi_slash, size: 36, color: muted),
                const SizedBox(height: 10),
                Text(
                  _remoteError ?? 'لا يوجد اتصال بالإنترنت لعرض الصفحة مباشرةً',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'اتصل بالإنترنت للعرض المباشر، أو نزّل حزمة المصحف كاملاً (٦٠٤ صفحات) للقراءة أوفلاين ١٠٠٪.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.8, height: 1.45, color: muted),
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (widget.packUrl.isNotEmpty)
                      OutlinedButton.icon(
                        key: const Key('nahhas_retry_stream_btn'),
                        onPressed: _fetchRemotePage,
                        icon: const Icon(CupertinoIcons.refresh, size: 16),
                        label: const Text('إعادة المحاولة'),
                      ),
                    FilledButton.icon(
                      key: const Key('nahhas_inline_download_pack_btn'),
                      onPressed: widget.onRequestDownloadPack,
                      icon: const Icon(CupertinoIcons.cloud_download_fill, size: 16),
                      label: const Text('تنزيل المصحف أوفلاين'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sheetBg = widget.isDark ? const Color(0xFF14191F) : Colors.white;
    final ink = widget.isDark ? const Color(0xFFE8EDF2) : const Color(0xFF111418);
    final muted = widget.isDark ? const Color(0xFF9AA5B1) : const Color(0xFF5A6470);
    final lineCol = widget.isDark ? const Color(0xFF2D3846) : const Color(0xFFCBD5E1);

    final activeFile = widget.localImageFile ?? _streamedFile;
    final ImageProvider? provider = widget.imageProviderOverride ??
        (activeFile != null ? FileImage(activeFile) : null);

    if (provider == null) {
      return _buildMissingPrompt(sheetBg, ink, muted);
    }

    final ayahs = widget.ayahRectsData.ayahsOnPage(widget.pageNumber);
    final isZoomedMargin = widget.layout.isWithMargin && widget.autoZoomBody;
    final pageBox = widget.layout.bodyBoxForPage(widget.pageNumber);

    // Padded zoom viewport around `pageBox` so the ornate frame and every outer
    // letter/diacritic stay 100% unclipped, while keeping Multi-rect aligned.
    final Rect zoomBox = isZoomedMargin
        ? Rect.fromLTRB(
            (pageBox.left - 0.028).clamp(0.0, 1.0),
            (pageBox.top - 0.022).clamp(0.0, 1.0),
            (pageBox.right + 0.028).clamp(0.0, 1.0),
            (pageBox.bottom + 0.022).clamp(0.0, 1.0),
          )
        : const Rect.fromLTWH(0, 0, 1, 1);

    final double refW = !widget.layout.isWithMargin
        ? (widget.ayahRectsData.refW > 0 ? widget.ayahRectsData.refW : 625.0)
        : isZoomedMargin
            ? 1000.0 * widget.layout.aspectRatio * (zoomBox.width / zoomBox.height)
            : 1000.0 * widget.layout.aspectRatio;
    final double refH = !widget.layout.isWithMargin
        ? (widget.ayahRectsData.refH > 0 ? widget.ayahRectsData.refH : 970.0)
        : 1000.0;
    final nativeSize = Size(refW, refH);
    final Rect overlayBodyBox = !widget.layout.isWithMargin
        ? const Rect.fromLTWH(0, 0, 1, 1)
        : isZoomedMargin
            ? Rect.fromLTWH(
                (pageBox.left - zoomBox.left) / zoomBox.width,
                (pageBox.top - zoomBox.top) / zoomBox.height,
                pageBox.width / zoomBox.width,
                pageBox.height / zoomBox.height,
              )
            : pageBox;

    final colorFilter = widget.isDark
        ? const ColorFilter.matrix(<double>[
            -0.92, 0, 0, 0, 240,
            0, -0.92, 0, 0, 240,
            0, 0, -0.92, 0, 240,
            0, 0, 0, 1, 0,
          ])
        : const ColorFilter.mode(Colors.transparent, BlendMode.dst);

    final imageWidget = Image(
      key: Key('nahhas_illustrated_img_${widget.pageNumber}'),
      image: provider,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Center(
        child: Text(
          'تعذّر قراءة صفحة ${toArabicIndicDigits(widget.pageNumber)}',
          style: TextStyle(color: muted),
        ),
      ),
    );

    final pageCanvas = Center(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: refW,
          height: refH,
          child: GestureDetector(
            key: Key('nahhas_illustrated_tap_${widget.pageNumber}'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _handleHit(d.localPosition, nativeSize, overlayBodyBox),
            onLongPressStart: (d) =>
                _handleHit(d.localPosition, nativeSize, overlayBodyBox),
            onDoubleTap: widget.onToggleAutoZoom,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ListenableBuilder(
                  listenable: NahhasReaderPrefs.instance,
                  builder: (_, child) {
                    final boosted = NahhasReaderPrefs.instance.clarityBoost;
                    final activeFilter = boosted
                        ? NahhasReaderPrefs.clarityBoostFilter(isDark: widget.isDark)
                        : colorFilter;
                    return ColorFiltered(colorFilter: activeFilter, child: child);
                  },
                  child: isZoomedMargin
                      ? ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topLeft,
                            minWidth: refW / zoomBox.width,
                            maxWidth: refW / zoomBox.width,
                            minHeight: refH / zoomBox.height,
                            maxHeight: refH / zoomBox.height,
                            child: Transform.translate(
                              offset: Offset(
                                -zoomBox.left * (refW / zoomBox.width),
                                -zoomBox.top * (refH / zoomBox.height),
                              ),
                              child: imageWidget,
                            ),
                          ),
                        )
                      : imageWidget,
                ),
                ListenableBuilder(
                  listenable: Listenable.merge([
                    NahhasAudioController.instance,
                    NahhasBookmarksStore.instance,
                  ]),
                  builder: (_, _) {
                    final audio = NahhasAudioController.instance;
                    final liveAudioAyah = audio.activePage == widget.pageNumber
                        ? audio.activeAyah
                        : null;
                    return CustomPaint(
                      key: Key('nahhas_ayah_painter_${widget.pageNumber}'),
                      painter: NahhasAyahOverlayPainter(
                        ayahs: ayahs,
                        selected: liveAudioAyah ?? widget.selectedAyah,
                        notedMadaniKeys: const {},
                        isDark: widget.isDark,
                        bodyBox: overlayBodyBox,
                        bookmarkColors: NahhasBookmarksStore.instance
                            .colorMapForPage(widget.pageNumber, widget.mushafId),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Body-only Mushafs (e.g. Qaloon, Warsh) show their clean right margin
    // column when Auto-Zoom is off; Auto-Zoom hides it for 100% full width.
    final showBodyMarginColumn =
        !widget.layout.isWithMargin && !widget.autoZoomBody && widget.digitalPage != null;

    if (!showBodyMarginColumn) {
      return Container(
        key: Key('nahhas_illustrated_frame_${widget.pageNumber}'),
        color: sheetBg,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: pageCanvas,
      );
    }

    final pageNotes = _collectPageMargins();
    final footnotes = widget.digitalPage!.footnoteIds
        .map((id) => widget.notesById[id])
        .whereType<NahhasMarginNote>()
        .toList(growable: false);
    final diffCol = QiraatUsoolCategory.diff.color(isDark: widget.isDark);
    final tayCol = QiraatUsoolCategory.tayyibaMadd.color(isDark: widget.isDark);
    final activeBg =
        widget.isDark ? const Color(0xFF4B3D0B) : const Color(0xFFFFF3B0);

    return Container(
      key: Key('nahhas_illustrated_frame_${widget.pageNumber}'),
      color: sheetBg,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 28,
            child: NahhasIllustratedMarginColumn(
              pageNumber: widget.pageNumber,
              pageNotes: pageNotes,
              footnotes: footnotes,
              selectedAyah: widget.selectedAyah,
              fontFamily: widget.fontFamily,
              ink: ink,
              muted: muted,
              lineCol: lineCol,
              diffCol: diffCol,
              tayCol: tayCol,
              activeBg: activeBg,
              onTapMarginNote: widget.onTapMarginNote ?? (_) {},
            ),
          ),
          Container(width: 1.0, color: lineCol),
          Expanded(flex: 72, child: pageCanvas),
        ],
      ),
    );
  }
}
