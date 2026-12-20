import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'nahhas_moshaf_pack_manager.dart';

class _RemoteZipEntry {
  const _RemoteZipEntry({
    required this.method,
    required this.compressedSize,
    required this.localHeaderOffset,
  });

  final int method;
  final int compressedSize;
  final int localHeaderOffset;

  Map<String, dynamic> toJson() => {
        'm': method,
        's': compressedSize,
        'o': localHeaderOffset,
      };

  factory _RemoteZipEntry.fromJson(Map<String, dynamic> j) => _RemoteZipEntry(
        method: (j['m'] as num).toInt(),
        compressedSize: (j['s'] as num).toInt(),
        localHeaderOffset: (j['o'] as num).toInt(),
      );
}

/// Streams individual `.webp` Mushaf pages directly from GitHub Releases `.zip`
/// packs using HTTP 206 Range Requests, caching every opened page locally so it
/// loads instantly offline afterwards. Strictly for Section 3 (Ali Al-Nahhas).
class NahhasRemoteZipStreamer {
  NahhasRemoteZipStreamer._();
  static final NahhasRemoteZipStreamer instance = NahhasRemoteZipStreamer._();

  final Map<String, Map<String, _RemoteZipEntry>> _indexCache = {};
  final Map<String, Future<Map<String, _RemoteZipEntry>>> _indexInFlight = {};
  final Map<String, Future<File?>> _pageInFlight = {};
  final Map<String, String> _lastErrorByMushaf = {};

  String? lastError(String mushafId) => _lastErrorByMushaf[mushafId];

  void clearCache(String mushafId) {
    _indexCache.remove(mushafId);
    _lastErrorByMushaf.remove(mushafId);
  }

  /// Returns local cached page if present, otherwise fetches ONLY that page's
  /// byte range from `zipUrl`, saves it to `<mushafDir>/pageXXX.webp`, and returns it.
  Future<File?> fetchPage({
    required String mushafId,
    required String zipUrl,
    required int page,
  }) async {
    final p = page.clamp(1, 604);
    final existing =
        await NahhasMoshafPackManager.instance.localPageFile(mushafId, p);
    if (existing != null && existing.lengthSync() > 120) {
      return existing;
    }
    if (zipUrl.trim().isEmpty) return null;

    final key = '$mushafId:$p';
    final inflight = _pageInFlight[key];
    if (inflight != null) return inflight;

    final fut = _fetchPageInternal(mushafId: mushafId, zipUrl: zipUrl, page: p);
    _pageInFlight[key] = fut;
    try {
      return await fut;
    } finally {
      _pageInFlight.remove(key);
    }
  }

  /// Silently prefetches adjacent pages (`page + 1`, `page - 1`) for instant swiping.
  void prefetchNeighbors({
    required String mushafId,
    required String zipUrl,
    required int currentPage,
  }) {
    if (zipUrl.trim().isEmpty) return;
    for (final next in [currentPage + 1, currentPage - 1]) {
      if (next >= 1 && next <= 604) {
        final local =
            NahhasMoshafPackManager.instance.localPageFileSync(mushafId, next);
        if (local == null) {
          unawaited(
            fetchPage(mushafId: mushafId, zipUrl: zipUrl, page: next)
                .catchError((_) => null),
          );
        }
      }
    }
  }

  Future<File?> _fetchPageInternal({
    required String mushafId,
    required String zipUrl,
    required int page,
  }) async {
    try {
      final index = await _loadIndex(mushafId: mushafId, zipUrl: zipUrl);
      final fileName = 'page${page.toString().padLeft(3, '0')}.webp';
      final entry = index[fileName];
      if (entry == null) {
        _lastErrorByMushaf[mushafId] = 'الصفحة غير موجودة داخل الحزمة';
        return null;
      }

      // Local header is 30 bytes + filename (~12 bytes) + optional extra (<= 64 bytes).
      final start = entry.localHeaderOffset;
      final end = start + 30 + 128 + entry.compressedSize;
      final raw = await _httpRangeGet(zipUrl, start, end);
      if (raw.length < 30) return null;

      final bd = ByteData.sublistView(raw);
      if (bd.getUint32(0, Endian.little) != 0x04034b50) return null;
      final nameLen = bd.getUint16(26, Endian.little);
      final extraLen = bd.getUint16(28, Endian.little);
      final dataStart = 30 + nameLen + extraLen;
      final dataEnd = dataStart + entry.compressedSize;
      if (dataEnd > raw.length) return null;

      final compSlice = Uint8List.sublistView(raw, dataStart, dataEnd);
      final List<int> outBytes;
      if (entry.method == 0) {
        outBytes = compSlice;
      } else if (entry.method == 8) {
        outBytes = ZLibDecoder(raw: true).convert(compSlice);
      } else {
        throw UnsupportedError('Unsupported ZIP method ${entry.method}');
      }

      final dir = await NahhasMoshafPackManager.instance.mushafDir(mushafId);
      await dir.create(recursive: true);
      final tmp = File('${dir.path}${Platform.pathSeparator}$fileName.part');
      final dst = File('${dir.path}${Platform.pathSeparator}$fileName');
      await tmp.writeAsBytes(outBytes, flush: true);
      await tmp.rename(dst.path);
      _lastErrorByMushaf.remove(mushafId);
      return dst;
    } catch (e) {
      _lastErrorByMushaf[mushafId] =
          'تعذّر عرض الصفحة مباشرةً (تأكد من الاتصال بالإنترنت أو حمّل المصحف كاملاً)';
      return null;
    }
  }

  Future<Map<String, _RemoteZipEntry>> _loadIndex({
    required String mushafId,
    required String zipUrl,
  }) async {
    final mem = _indexCache[mushafId];
    if (mem != null && mem.isNotEmpty) return mem;

    final inflight = _indexInFlight[mushafId];
    if (inflight != null) return inflight;

    final fut = _loadIndexInternal(mushafId: mushafId, zipUrl: zipUrl);
    _indexInFlight[mushafId] = fut;
    try {
      final result = await fut;
      _indexCache[mushafId] = result;
      return result;
    } finally {
      _indexInFlight.remove(mushafId);
    }
  }

  Future<Map<String, _RemoteZipEntry>> _loadIndexInternal({
    required String mushafId,
    required String zipUrl,
  }) async {
    final dir = await NahhasMoshafPackManager.instance.mushafDir(mushafId);
    final cacheFile = File('${dir.path}${Platform.pathSeparator}.zip_index.json');
    if (cacheFile.existsSync()) {
      try {
        final raw = jsonDecode(await cacheFile.readAsString()) as Map<String, dynamic>;
        if (raw['url'] == zipUrl && raw['entries'] is Map) {
          final map = <String, _RemoteZipEntry>{};
          (raw['entries'] as Map).forEach((k, v) {
            if (v is Map<String, dynamic>) {
              map[k.toString()] = _RemoteZipEntry.fromJson(v);
            }
          });
          if (map.isNotEmpty) return map;
        }
      } catch (_) {}
    }

    // 1. Discover total ZIP file size via tiny 1-byte Range probe (works cleanly with GitHub 302 redirects).
    final totalSize = await _probeTotalSize(zipUrl);
    if (totalSize < 22) {
      throw const FormatException('Invalid remote ZIP size');
    }

    // 2. Fetch last 65536 bytes to locate EOCD & Central Directory.
    final tailLen = totalSize < 65536 ? totalSize : 65536;
    final tailStart = totalSize - tailLen;
    var tail = await _httpRangeGet(zipUrl, tailStart, totalSize - 1);

    final bdTail = ByteData.sublistView(tail);
    var eocdPos = -1;
    for (var i = tail.length - 22; i >= 0; i--) {
      if (bdTail.getUint32(i, Endian.little) == 0x06054b50) {
        eocdPos = i;
        break;
      }
    }
    if (eocdPos < 0) throw const FormatException('ZIP EOCD not found');

    final totalEntries = bdTail.getUint16(eocdPos + 10, Endian.little);
    final cdSize = bdTail.getUint32(eocdPos + 12, Endian.little);
    final cdOffset = bdTail.getUint32(eocdPos + 16, Endian.little);

    Uint8List cdBytes;
    if (cdOffset >= tailStart && (cdOffset - tailStart) + cdSize <= tail.length) {
      cdBytes = Uint8List.sublistView(
        tail,
        cdOffset - tailStart,
        (cdOffset - tailStart) + cdSize,
      );
    } else {
      cdBytes = await _httpRangeGet(zipUrl, cdOffset, cdOffset + cdSize - 1);
    }

    final bd = ByteData.sublistView(cdBytes);
    final entries = <String, _RemoteZipEntry>{};
    var pos = 0;
    for (var i = 0; i < totalEntries && pos + 46 <= cdBytes.length; i++) {
      if (bd.getUint32(pos, Endian.little) != 0x02014b50) break;
      final method = bd.getUint16(pos + 10, Endian.little);
      final compSize = bd.getUint32(pos + 20, Endian.little);
      final nameLen = bd.getUint16(pos + 28, Endian.little);
      final extraLen = bd.getUint16(pos + 30, Endian.little);
      final commentLen = bd.getUint16(pos + 32, Endian.little);
      final localOffset = bd.getUint32(pos + 42, Endian.little);
      final name = String.fromCharCodes(cdBytes.sublist(pos + 46, pos + 46 + nameLen))
          .split('/')
          .last
          .split('\\')
          .last;
      if (name.toLowerCase().endsWith('.webp')) {
        entries[name] = _RemoteZipEntry(
          method: method,
          compressedSize: compSize,
          localHeaderOffset: localOffset,
        );
      }
      pos += 46 + nameLen + extraLen + commentLen;
    }

    // Persist index cache locally for instant startup next time.
    try {
      await dir.create(recursive: true);
      await cacheFile.writeAsString(
        jsonEncode({
          'url': zipUrl,
          'entries': entries.map((k, v) => MapEntry(k, v.toJson())),
        }),
      );
    } catch (_) {}

    return entries;
  }

  Future<int> _probeTotalSize(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
      final res = await req.close();
      await res.drain<void>();
      final cr = res.headers.value(HttpHeaders.contentRangeHeader);
      if (cr != null && cr.contains('/')) {
        final total = int.tryParse(cr.split('/').last.trim());
        if (total != null && total > 0) return total;
      }
      if (res.contentLength > 0) return res.contentLength;
      throw HttpException('Could not determine ZIP size (HTTP ${res.statusCode})');
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> _httpRangeGet(String url, int start, int end) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');
      final res = await req.close();
      if (res.statusCode != HttpStatus.partialContent &&
          res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        throw HttpException('HTTP ${res.statusCode}');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      client.close(force: true);
    }
  }
}
