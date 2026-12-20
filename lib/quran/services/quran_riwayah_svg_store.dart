import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Path, Rect;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/quran_riwayah_mushaf_models.dart';

/// Offline-first store and batch downloader for exact KFGQPC printed SVG pages
/// (`warsh-kfqc`, `qalon-kfqc`, `shubah-kfqc`, `douri-kfqc`) from
/// `cdn.quran.ws/svg/pages/v1.1.1`.
class QuranRiwayahSvgStore extends ChangeNotifier {
  QuranRiwayahSvgStore._();

  static final QuranRiwayahSvgStore instance = QuranRiwayahSvgStore._();

  static const int _maxMemoryPages = 14;
  static const int _batchConcurrency = 6;

  final LinkedHashMap<String, RiwayahSvgPageData> _memCache =
      LinkedHashMap<String, RiwayahSvgPageData>();
  final Map<String, Future<RiwayahSvgPageData?>> _inFlight =
      <String, Future<RiwayahSvgPageData?>>{};
  final Map<int, int> _cachedCounts = <int, int>{};
  final Map<int, double> _batchProgress = <int, double>{};
  final Set<int> _cancelledBatches = <int>{};

  int cachedPageCount(int mushafId) => _cachedCounts[mushafId] ?? 0;

  double? batchDownloadProgress(int mushafId) => _batchProgress[mushafId];

  bool isFullOfflineReady(RiwayahMushafMeta meta) =>
      meta.hasSvgPages && cachedPageCount(meta.mushafId) >= meta.totalPages;

  Future<Directory> _editionDir(RiwayahMushafMeta meta) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(
      p.join(docs.path, 'quran_packs', 'riwayah_svg', meta.svgEditionSlug!),
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _pageFile(RiwayahMushafMeta meta, int pageNumber) async {
    final dir = await _editionDir(meta);
    final name = '${pageNumber.toString().padLeft(3, '0')}.svg';
    return File(p.join(dir.path, name));
  }

  String _memKey(int mushafId, int page) => '$mushafId:$page';

  RiwayahSvgPageData? peekMemory(int mushafId, int page) =>
      _memCache[_memKey(mushafId, page)];

  void _putMemory(String key, RiwayahSvgPageData data) {
    _memCache.remove(key);
    _memCache[key] = data;
    while (_memCache.length > _maxMemoryPages) {
      _memCache.remove(_memCache.keys.first);
    }
  }

  /// Scans local SVG cache counts for all SVG-capable Riwayat.
  Future<void> refreshCachedCounts() async {
    for (final meta in kSupportedRiwayahMushafs) {
      if (!meta.hasSvgPages) continue;
      try {
        final dir = await _editionDir(meta);
        int count = 0;
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File && entity.path.endsWith('.svg')) {
            count++;
          }
        }
        _cachedCounts[meta.mushafId] = count;
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Loads [pageNumber] from memory -> local offline disk -> CDN (caching
  /// atomically via `.tmp`). Returns `null` if unavailable offline.
  Future<RiwayahSvgPageData?> loadPage(
    RiwayahMushafMeta meta,
    int pageNumber, {
    bool prefetchNeighbors = true,
  }) async {
    if (!meta.hasSvgPages) return null;
    final page = pageNumber.clamp(1, meta.totalPages);
    final key = _memKey(meta.mushafId, page);
    final cached = _memCache[key];
    if (cached != null) {
      if (prefetchNeighbors) _scheduleNeighborPrefetch(meta, page);
      return cached;
    }

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _loadPageInternal(meta, page, key);
    _inFlight[key] = future;
    try {
      final result = await future;
      if (result != null && prefetchNeighbors) {
        _scheduleNeighborPrefetch(meta, page);
      }
      return result;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<RiwayahSvgPageData?> _loadPageInternal(
    RiwayahMushafMeta meta,
    int page,
    String key,
  ) async {
    try {
      File? file;
      try {
        file = await _pageFile(meta, page);
        if (await file.exists() && await file.length() > 512) {
          final svg = await file.readAsString();
          if (isValidSvgContent(svg)) {
            final parsed = parseSvgPageData(page, svg);
            _putMemory(key, parsed);
            return parsed;
          }
        }
      } catch (_) {
        file = null;
      }

      final url = meta.svgPageUrl(page);
      if (url == null) return null;
      final svg = await _fetchSvgString(Uri.parse(url));
      if (svg == null || !isValidSvgContent(svg)) return null;

      if (file != null) {
        try {
          await _writeAtomic(file, svg);
        } catch (_) {}
      }
      final parsed = parseSvgPageData(page, svg);
      _putMemory(key, parsed);
      _cachedCounts[meta.mushafId] =
          ((_cachedCounts[meta.mushafId] ?? 0) + 1).clamp(0, meta.totalPages);
      notifyListeners();
      return parsed;
    } catch (e) {
      debugPrint('QuranRiwayahSvgStore loadPage(${meta.mushafId}, $page): $e');
      return null;
    }
  }

  void _scheduleNeighborPrefetch(RiwayahMushafMeta meta, int page) {
    for (final next in [page + 1, page - 1]) {
      if (next < 1 || next > meta.totalPages) continue;
      final k = _memKey(meta.mushafId, next);
      if (_memCache.containsKey(k) || _inFlight.containsKey(k)) continue;
      unawaited(loadPage(meta, next, prefetchNeighbors: false));
    }
  }

  Future<String?> _fetchSvgString(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'ZadAlDhaker/1.0');
      req.headers.set('Accept', 'image/svg+xml, */*');
      final resp = await req.close().timeout(const Duration(seconds: 25));
      if (resp.statusCode != 200) {
        await resp.drain<void>();
        return null;
      }
      final bytes = await resp
          .fold<BytesBuilder>(BytesBuilder(copy: false), (b, c) => b..add(c))
          .timeout(const Duration(seconds: 30));
      return String.fromCharCodes(bytes.takeBytes());
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _writeAtomic(File target, String content) async {
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(target.path);
  }

  void cancelBatchDownload(int mushafId) {
    _cancelledBatches.add(mushafId);
  }

  /// Downloads all 604 SVG pages for [meta] with resume support (skips pages
  /// already cached on disk) so the Riwayah works 100% offline.
  Future<bool> downloadAllPages(RiwayahMushafMeta meta) async {
    if (!meta.hasSvgPages || _batchProgress.containsKey(meta.mushafId)) {
      return false;
    }
    _cancelledBatches.remove(meta.mushafId);
    _batchProgress[meta.mushafId] = 0.01;
    notifyListeners();

    int completed = 0;
    int failed = 0;
    final total = meta.totalPages;
    final queue = List<int>.generate(total, (i) => i + 1);
    int cursor = 0;

    Future<void> worker() async {
      while (true) {
        if (_cancelledBatches.contains(meta.mushafId)) return;
        if (cursor >= queue.length) return;
        final page = queue[cursor++];
        try {
          final file = await _pageFile(meta, page);
          if (await file.exists() && await file.length() > 512) {
            completed++;
          } else {
            final url = meta.svgPageUrl(page);
            final svg = url == null ? null : await _fetchSvgString(Uri.parse(url));
            if (svg != null && isValidSvgContent(svg)) {
              await _writeAtomic(file, svg);
              completed++;
            } else {
              failed++;
            }
          }
        } catch (_) {
          failed++;
        }
        _cachedCounts[meta.mushafId] = completed.clamp(0, total);
        _batchProgress[meta.mushafId] =
            ((completed + failed) / total).clamp(0.01, 0.99);
        if ((completed + failed) % 4 == 0 || completed + failed >= total) {
          notifyListeners();
        }
      }
    }

    try {
      await Future.wait(
        List.generate(_batchConcurrency, (_) => worker()),
      );
      final cancelled = _cancelledBatches.contains(meta.mushafId);
      _batchProgress.remove(meta.mushafId);
      _cancelledBatches.remove(meta.mushafId);
      await refreshCachedCounts();
      return !cancelled && failed == 0 && completed >= total;
    } catch (_) {
      _batchProgress.remove(meta.mushafId);
      _cancelledBatches.remove(meta.mushafId);
      notifyListeners();
      return false;
    }
  }

  Future<void> deleteSvgCache(RiwayahMushafMeta meta) async {
    if (!meta.hasSvgPages) return;
    cancelBatchDownload(meta.mushafId);
    _memCache.removeWhere((k, _) => k.startsWith('${meta.mushafId}:'));
    try {
      final dir = await _editionDir(meta);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
    _cachedCounts[meta.mushafId] = 0;
    notifyListeners();
  }

  static bool isValidSvgContent(String svg) =>
      svg.contains('<svg') &&
      svg.contains('viewBox=') &&
      svg.contains('</svg>') &&
      svg.length > 512;

  static final RegExp _viewBoxRe = RegExp(
    r'viewBox="([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _polyTagRe = RegExp(
    r'<path\b[^>]*class="ayahPolygon"[^>]*>',
    caseSensitive: false,
  );
  static final RegExp _surahAttrRe = RegExp(r'\bsurah="(\d+)"');
  static final RegExp _ayahAttrRe = RegExp(r'\bayah="(\d+)"');
  static final RegExp _dAttrRe = RegExp(r'\bd="([^"]+)"');

  /// Extracts exact `viewBox` and every `<path class="ayahPolygon" ...>` into
  /// hit-testable [Path] objects using the SVG's own coordinate space.
  static RiwayahSvgPageData parseSvgPageData(
    int pageNumber,
    String svgContent,
  ) {
    Rect viewBox = const Rect.fromLTWH(-6, 0, 345, 550);
    final vbMatch = _viewBoxRe.firstMatch(svgContent);
    if (vbMatch != null) {
      final nums = vbMatch
          .group(1)!
          .trim()
          .split(RegExp(r'[\s,]+'))
          .map(double.tryParse)
          .whereType<double>()
          .toList(growable: false);
      if (nums.length == 4 && nums[2] > 0 && nums[3] > 0) {
        viewBox = Rect.fromLTWH(nums[0], nums[1], nums[2], nums[3]);
      }
    }

    final polygons = <RiwayahSvgAyahPolygon>[];
    for (final match in _polyTagRe.allMatches(svgContent)) {
      final tag = match.group(0)!;
      final sStr = _surahAttrRe.firstMatch(tag)?.group(1);
      final aStr = _ayahAttrRe.firstMatch(tag)?.group(1);
      final dStr = _dAttrRe.firstMatch(tag)?.group(1);
      if (sStr == null || aStr == null || dStr == null) continue;
      final surah = int.tryParse(sStr);
      final ayah = int.tryParse(aStr);
      if (surah == null || ayah == null) continue;
      final path = parsePolygonPath(dStr);
      if (path != null) {
        polygons.add(
          RiwayahSvgAyahPolygon(surah: surah, ayah: ayah, path: path),
        );
      }
    }

    return RiwayahSvgPageData(
      pageNumber: pageNumber,
      svgContent: svgContent,
      viewBox: viewBox,
      polygons: polygons,
    );
  }

  /// Parses `M x y L x y ... Z` (multi-subpath) SVG polygon paths into [Path].
  static Path? parsePolygonPath(String d) {
    final tokens = RegExp(r'[MLZmlz]|-?\d+(?:\.\d+)?')
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    if (tokens.isEmpty) return null;

    final path = Path();
    String cmd = '';
    int i = 0;
    bool hasGeometry = false;
    while (i < tokens.length) {
      final t = tokens[i];
      if (t == 'M' || t == 'm' || t == 'L' || t == 'l') {
        cmd = t;
        i++;
        continue;
      }
      if (t == 'Z' || t == 'z') {
        path.close();
        i++;
        continue;
      }
      if (i + 1 >= tokens.length) break;
      final x = double.tryParse(tokens[i]);
      final y = double.tryParse(tokens[i + 1]);
      i += 2;
      if (x == null || y == null) continue;
      if (cmd == 'M' || cmd == 'm' || !hasGeometry) {
        path.moveTo(x, y);
        cmd = 'L';
        hasGeometry = true;
      } else {
        path.lineTo(x, y);
      }
    }
    return hasGeometry ? path : null;
  }

  @visibleForTesting
  void putForTest(int mushafId, RiwayahSvgPageData page) {
    _putMemory(_memKey(mushafId, page.pageNumber), page);
    _cachedCounts[mushafId] = (_cachedCounts[mushafId] ?? 0) + 1;
    notifyListeners();
  }
}
