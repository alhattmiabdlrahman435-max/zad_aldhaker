import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_models.dart';
import '../../models/quran_riwayah_mushaf_models.dart';
import '../../services/quran_riwayah_svg_store.dart';

/// Exact KFGQPC printed-Mushaf SVG page canvas (100% literal line/word/waqf
/// fidelity, zero vertical scroll, `BoxFit.contain`, pinch-to-zoom, and
/// transparent Ayah-polygon hit-testing & highlighting).
class MushafRiwayahSvgPageView extends StatefulWidget {
  final RiwayahMushafMeta meta;
  final int pageNumber;
  final MushafPaperTheme paper;
  final RiwayahAyah? selectedAyah;
  final ({int surah, int ayah})? activeAudioAyah;
  final ({int surah, int ayah})? activeTasmeeAyah;
  final Set<String> bookmarkedKeys;
  final bool maskForMemorization;
  final Set<String> revealedAyahKeys;
  final int stateVersion;
  final void Function(int surah, int ayah) onTapAyah;
  final ValueChanged<bool> onZoomStateChanged;
  final VoidCallback? onFallbackToText;

  const MushafRiwayahSvgPageView({
    super.key,
    required this.meta,
    required this.pageNumber,
    required this.paper,
    required this.selectedAyah,
    this.activeAudioAyah,
    this.activeTasmeeAyah,
    this.bookmarkedKeys = const {},
    this.maskForMemorization = false,
    this.revealedAyahKeys = const {},
    this.stateVersion = 0,
    required this.onTapAyah,
    required this.onZoomStateChanged,
    this.onFallbackToText,
  });

  @override
  State<MushafRiwayahSvgPageView> createState() =>
      _MushafRiwayahSvgPageViewState();
}

class _MushafRiwayahSvgPageViewState extends State<MushafRiwayahSvgPageView> {
  final _svgStore = QuranRiwayahSvgStore.instance;
  final TransformationController _transformCtrl = TransformationController();
  RiwayahSvgPageData? _pageData;
  bool _loading = true;
  bool _failed = false;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transformCtrl.addListener(_handleTransformChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant MushafRiwayahSvgPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.meta.mushafId != widget.meta.mushafId ||
        oldWidget.pageNumber != widget.pageNumber) {
      _resetZoom();
      _load();
    }
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_handleTransformChanged);
    _transformCtrl.dispose();
    super.dispose();
  }

  void _handleTransformChanged() {
    final scale = _transformCtrl.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.04;
    if (zoomed != _isZoomed) {
      _isZoomed = zoomed;
      widget.onZoomStateChanged(zoomed);
    }
  }

  void _resetZoom() {
    if (_transformCtrl.value != Matrix4.identity()) {
      _transformCtrl.value = Matrix4.identity();
    }
    if (_isZoomed) {
      _isZoomed = false;
      widget.onZoomStateChanged(false);
    }
  }

  void _load() {
    final immediate = _svgStore.peekMemory(
      widget.meta.mushafId,
      widget.pageNumber,
    );
    if (immediate != null) {
      setState(() {
        _pageData = immediate;
        _loading = false;
        _failed = false;
      });
      unawaited(
        _svgStore.loadPage(widget.meta, widget.pageNumber, prefetchNeighbors: true),
      );
      return;
    }
    setState(() {
      _pageData = null;
      _loading = true;
      _failed = false;
    });
    unawaited(_fetchAsync());
  }

  Future<void> _fetchAsync() async {
    final targetMushaf = widget.meta.mushafId;
    final targetPage = widget.pageNumber;
    final loaded = await _svgStore.loadPage(widget.meta, targetPage);
    if (!mounted ||
        widget.meta.mushafId != targetMushaf ||
        widget.pageNumber != targetPage) {
      return;
    }
    setState(() {
      _pageData = loaded;
      _loading = false;
      _failed = loaded == null;
    });
  }

  void _handleTapOnCanvas(
    TapUpDetails details,
    Size renderSize,
    RiwayahSvgPageData data,
  ) {
    if (renderSize.width <= 0 || renderSize.height <= 0) return;
    final vb = data.viewBox;
    final svgX = vb.left + (details.localPosition.dx / renderSize.width) * vb.width;
    final svgY = vb.top + (details.localPosition.dy / renderSize.height) * vb.height;
    final hit = data.hitTest(Offset(svgX, svgY));
    if (hit != null) {
      widget.onTapAyah(hit.surah, hit.ayah);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoActivityIndicator(color: widget.paper.accentColor),
            const SizedBox(height: 10),
            Text(
              'جاري تحميل الصفحة المطبوعة (${widget.meta.rawiNameAr})...',
              style: TextStyle(
                fontSize: 12.5,
                color: widget.paper.inkColor.withValues(alpha: 0.72),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (_failed || _pageData == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CupertinoIcons.wifi_slash,
                size: 36,
                color: widget.paper.accentColor,
              ),
              const SizedBox(height: 10),
              Text(
                'الصفحة غير محفوظة محلياً حالياً',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: widget.paper.inkColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'اتصل بالإنترنت لتحميل الصفحة أو نزّل حزمة الصفحات كاملة للعمل دون اتصال.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: widget.paper.inkColor.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(CupertinoIcons.refresh, size: 15),
                    label: const Text('إعادة المحاولة'),
                  ),
                  if (widget.onFallbackToText != null)
                    OutlinedButton.icon(
                      onPressed: widget.onFallbackToText,
                      icon: const Icon(CupertinoIcons.doc_text, size: 15),
                      label: const Text('العرض النصي المحلي'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final data = _pageData!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final aspect = data.aspectRatio;
        double drawW = constraints.maxWidth;
        double drawH = drawW / aspect;
        if (drawH > constraints.maxHeight) {
          drawH = constraints.maxHeight;
          drawW = drawH * aspect;
        }
        final renderSize = Size(drawW, drawH);

        return InteractiveViewer(
          transformationController: _transformCtrl,
          minScale: 1.0,
          maxScale: 3.2,
          panEnabled: _isZoomed,
          boundaryMargin: const EdgeInsets.all(16),
          child: Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: _resetZoom,
              onTapUp: (details) =>
                  _handleTapOnCanvas(details, renderSize, data),
              child: SizedBox(
                width: drawW,
                height: drawH,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _SvgAyahOverlayPainter(
                        data: data,
                        paper: widget.paper,
                        selectedAyah: widget.selectedAyah,
                        activeAudioAyah: widget.activeAudioAyah,
                        activeTasmeeAyah: widget.activeTasmeeAyah,
                        bookmarkedKeys: widget.bookmarkedKeys,
                        maskForMemorization: false,
                        revealedAyahKeys: widget.revealedAyahKeys,
                        stateVersion: widget.stateVersion,
                      ),
                    ),
                    SvgPicture.string(
                      data.svgContent,
                      fit: BoxFit.contain,
                      colorFilter: ColorFilter.mode(
                        widget.paper.inkColor,
                        BlendMode.srcIn,
                      ),
                    ),
                    if (widget.maskForMemorization)
                      CustomPaint(
                        painter: _SvgAyahOverlayPainter(
                          data: data,
                          paper: widget.paper,
                          selectedAyah: widget.selectedAyah,
                          activeAudioAyah: widget.activeAudioAyah,
                          activeTasmeeAyah: widget.activeTasmeeAyah,
                          bookmarkedKeys: const {},
                          maskForMemorization: true,
                          revealedAyahKeys: widget.revealedAyahKeys,
                          stateVersion: widget.stateVersion,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SvgAyahOverlayPainter extends CustomPainter {
  final RiwayahSvgPageData data;
  final MushafPaperTheme paper;
  final RiwayahAyah? selectedAyah;
  final ({int surah, int ayah})? activeAudioAyah;
  final ({int surah, int ayah})? activeTasmeeAyah;
  final Set<String> bookmarkedKeys;
  final bool maskForMemorization;
  final Set<String> revealedAyahKeys;
  final int stateVersion;

  const _SvgAyahOverlayPainter({
    required this.data,
    required this.paper,
    required this.selectedAyah,
    required this.activeAudioAyah,
    required this.activeTasmeeAyah,
    required this.bookmarkedKeys,
    required this.maskForMemorization,
    required this.revealedAyahKeys,
    required this.stateVersion,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final vb = data.viewBox;
    if (vb.width <= 0 || vb.height <= 0) return;

    canvas.save();
    canvas.scale(size.width / vb.width, size.height / vb.height);
    canvas.translate(-vb.left, -vb.top);

    if (maskForMemorization) {
      final maskPaint = Paint()
        ..color = paper.bannerBgColor.withValues(alpha: 0.99)
        ..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..color = paper.borderColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7;
      for (final poly in data.polygons) {
        final key = '${poly.surah}:${poly.ayah}';
        if (!revealedAyahKeys.contains(key)) {
          canvas.drawPath(poly.path, maskPaint);
          canvas.drawPath(poly.path, borderPaint);
        }
      }
      canvas.restore();
      return;
    }

    for (final poly in data.polygons) {
      final isAudio = activeAudioAyah != null &&
          activeAudioAyah!.surah == poly.surah &&
          activeAudioAyah!.ayah == poly.ayah;
      final isTasmee = activeTasmeeAyah != null &&
          activeTasmeeAyah!.surah == poly.surah &&
          activeTasmeeAyah!.ayah == poly.ayah;
      final isSelected = selectedAyah != null &&
          selectedAyah!.surah == poly.surah &&
          selectedAyah!.number == poly.ayah;
      final isBookmarked =
          bookmarkedKeys.contains('${poly.surah}:${poly.ayah}');

      Color? fill;
      if (isTasmee) {
        fill = AppColors.primary.withValues(alpha: paper.isDark ? 0.34 : 0.24);
      } else if (isAudio) {
        fill = AppColors.primary.withValues(alpha: paper.isDark ? 0.30 : 0.22);
      } else if (isSelected) {
        fill = paper.highlightColor
            .withValues(alpha: paper.isDark ? 0.34 : 0.28);
      } else if (isBookmarked) {
        fill = AppColors.accent.withValues(alpha: paper.isDark ? 0.22 : 0.16);
      }
      if (fill != null) {
        canvas.drawPath(poly.path, Paint()..color = fill);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SvgAyahOverlayPainter old) =>
      old.data != data ||
      old.paper != paper ||
      old.selectedAyah?.surah != selectedAyah?.surah ||
      old.selectedAyah?.number != selectedAyah?.number ||
      old.activeAudioAyah != activeAudioAyah ||
      old.activeTasmeeAyah != activeTasmeeAyah ||
      old.bookmarkedKeys.length != bookmarkedKeys.length ||
      old.maskForMemorization != maskForMemorization ||
      old.stateVersion != stateVersion ||
      old.revealedAyahKeys.length != revealedAyahKeys.length;
}
