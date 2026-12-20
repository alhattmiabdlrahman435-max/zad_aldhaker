import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Per-pack metadata extracted from `meta.json` inside full-PDF Mushaf packs.
class NahhasPackMeta {
  const NahhasPackMeta({
    required this.aspectRatio,
    required this.fullPdfPage,
    required this.bodyBoxes,
  });

  final double aspectRatio;
  final bool fullPdfPage;
  final Map<int, Rect> bodyBoxes;

  static const Rect _defaultBodyBox = Rect.fromLTWH(0.05, 0.09, 0.65, 0.66);

  Rect bodyBoxForPage(int page) => bodyBoxes[page] ?? _defaultBodyBox;

  factory NahhasPackMeta.fromJson(Map<String, dynamic> j) {
    final boxes = <int, Rect>{};
    final raw = j['body_boxes'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final p = int.tryParse(e.key.toString());
        if (p == null || e.value is! List) continue;
        final arr = e.value as List;
        if (arr.length >= 4) {
          boxes[p] = Rect.fromLTWH(
            (arr[0] as num).toDouble(),
            (arr[1] as num).toDouble(),
            (arr[2] as num).toDouble(),
            (arr[3] as num).toDouble(),
          );
        }
      }
    }
    return NahhasPackMeta(
      aspectRatio: (j['aspect_ratio'] as num?)?.toDouble() ?? 0.6924,
      fullPdfPage: j['full_pdf_page'] == true,
      bodyBoxes: boxes,
    );
  }
}

/// On-demand image pack manager strictly for Section 3 (Ali Al-Nahhas Mushafs).
/// Stores extracted WebP pages at:
/// `<ApplicationDocumentsDirectory>/nahhas_moshafs/<mushafId>/pageXXX.webp`
class NahhasMoshafPackManager {
  NahhasMoshafPackManager._();
  static final NahhasMoshafPackManager instance = NahhasMoshafPackManager._();

  Directory? _baseDirCache;
  Directory? _testBaseDirOverride;
  final Map<String, NahhasPackMeta> _metaCache = {};

  NahhasPackMeta? packMetaSync(String mushafId) => _metaCache[mushafId];

  Future<NahhasPackMeta?> loadPackMeta(String mushafId) async {
    final cached = _metaCache[mushafId];
    if (cached != null) return cached;
    final dir = await mushafDir(mushafId);
    final f = File('${dir.path}${Platform.pathSeparator}meta.json');
    if (!f.existsSync()) return null;
    try {
      final decoded = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final meta = NahhasPackMeta.fromJson(decoded);
      _metaCache[mushafId] = meta;
      return meta;
    } catch (_) {
      return null;
    }
  }

  void setBaseDirectoryForTest(Directory? dir) {
    _testBaseDirOverride = dir;
    _baseDirCache = dir;
  }

  Future<Directory> _resolveBaseDir() async {
    if (_testBaseDirOverride != null) return _testBaseDirOverride!;
    if (_baseDirCache != null) return _baseDirCache!;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}nahhas_moshafs');
    _baseDirCache = dir;
    return dir;
  }

  /// Resolves a stable, collision-free storage folder name from `packUrl`
  /// (e.g. `.../warsh.zip` -> `pack_warsh`) so stale pre-migration PDF caches
  /// under old `mushafId` folders never pollute updated Mushaf packs, and
  /// Mushafs sharing the same pack reuse one local cache.
  static String storageKeyFor(String mushafId, String packUrl) {
    final trimmed = packUrl.trim();
    if (trimmed.isNotEmpty) {
      final last = trimmed.split('/').last.split('?').first;
      final stem = last.toLowerCase().endsWith('.zip')
          ? last.substring(0, last.length - 4)
          : last;
      if (stem.isNotEmpty && !stem.contains('..')) {
        return 'pack_$stem';
      }
    }
    return mushafId;
  }

  Future<Directory> mushafDir(String mushafId) async {
    final base = await _resolveBaseDir();
    return Directory('${base.path}${Platform.pathSeparator}$mushafId');
  }

  Future<File?> localPageFile(String mushafId, int page) async {
    final dir = await mushafDir(mushafId);
    final file = File(
      '${dir.path}${Platform.pathSeparator}page${page.clamp(1, 604).toString().padLeft(3, '0')}.webp',
    );
    return file.existsSync() ? file : null;
  }

  File? localPageFileSync(String mushafId, int page) {
    final base = _baseDirCache;
    if (base == null) return null;
    final file = File(
      '${base.path}${Platform.pathSeparator}$mushafId${Platform.pathSeparator}'
      'page${page.clamp(1, 604).toString().padLeft(3, '0')}.webp',
    );
    return file.existsSync() ? file : null;
  }

  Future<int> downloadedPageCount(String mushafId) async {
    final dir = await mushafDir(mushafId);
    if (!dir.existsSync()) return 0;
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.webp'))
        .length;
  }

  Future<int> downloadedSizeBytes(String mushafId) async {
    final dir = await mushafDir(mushafId);
    if (!dir.existsSync()) return 0;
    var total = 0;
    for (final entity in dir.listSync()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.webp')) {
        total += entity.lengthSync();
      }
    }
    return total;
  }

  Future<bool> isPackDownloaded(
    String mushafId, {
    int expectedPages = 604,
  }) async {
    final dir = await mushafDir(mushafId);
    if (!dir.existsSync()) return false;
    final first = File('${dir.path}${Platform.pathSeparator}page001.webp');
    final last = File(
      '${dir.path}${Platform.pathSeparator}page${expectedPages.toString().padLeft(3, '0')}.webp',
    );
    if (!first.existsSync() || !last.existsSync()) return false;
    return (await downloadedPageCount(mushafId)) >= expectedPages;
  }

  Future<String?> loadCustomPackUrl(String mushafId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'nahhas_pack_url_$mushafId';
      final v = prefs.getString(key)?.trim();
      if (v == null ||
          v.isEmpty ||
          v.contains('github.com/zad-aldhaker/nahhas-packs') ||
          v.contains('/releases/download/kubra-v1.0/') ||
          v.contains('/releases/download/sughra-v1.0/')) {
        if (v != null && v.isNotEmpty) {
          await prefs.remove(key);
        }
        return null;
      }
      return v;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCustomPackUrl(String mushafId, String url) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('nahhas_pack_url_$mushafId', url.trim());
    } catch (_) {}
  }

  Future<void> downloadAndInstallPack({
    required String mushafId,
    required String zipUrl,
    void Function(double progress, String statusLabel)? onProgress,
  }) async {
    final uri = Uri.tryParse(zipUrl.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      throw const FormatException('رابط حزمة الصور غير صالح');
    }
    final dir = await mushafDir(mushafId);
    await dir.create(recursive: true);
    final tempZip = File('${dir.path}${Platform.pathSeparator}pack.zip.part');

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      onProgress?.call(0.02, 'جاري الاتصال بخادم المصحف...');
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('فشل التحميل (HTTP ${res.statusCode})', uri: uri);
      }

      final totalLen = res.contentLength;
      var received = 0;
      final sink = tempZip.openWrite();
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          if (totalLen > 0) {
            final p = (received / totalLen).clamp(0.0, 1.0) * 0.75;
            final mb = (received / 1048576).toStringAsFixed(1);
            final totMb = (totalLen / 1048576).toStringAsFixed(1);
            onProgress?.call(p, 'جاري التنزيل: $mb / $totMb MB');
          } else {
            final mb = (received / 1048576).toStringAsFixed(1);
            onProgress?.call(0.35, 'جاري التنزيل: $mb MB');
          }
        }
      } finally {
        await sink.flush();
        await sink.close();
      }

      onProgress?.call(0.76, 'جاري فك ضغط الصفحات محلياً...');
      final bytes = await tempZip.readAsBytes();
      await extractZipBytes(
        mushafId: mushafId,
        zipBytes: bytes,
        progressStart: 0.76,
        onProgress: onProgress,
      );
      onProgress?.call(1.0, 'تم التثبيت بنجاح');
    } finally {
      client.close(force: true);
      if (tempZip.existsSync()) {
        try {
          tempZip.deleteSync();
        } catch (_) {}
      }
    }
  }

  /// Extracts all `.webp` entries from a standard ZIP archive (supports both
  /// ZIP_STORED method 0 and ZIP_DEFLATED method 8 using pure `dart:io`).
  Future<int> extractZipBytes({
    required String mushafId,
    required Uint8List zipBytes,
    double progressStart = 0.0,
    void Function(double progress, String statusLabel)? onProgress,
  }) async {
    final dir = await mushafDir(mushafId);
    await dir.create(recursive: true);

    final entries = _parseCentralDirectory(zipBytes);
    if (entries.isEmpty) {
      throw const FormatException('ملف الحزمة المضغوط فارغ أو غير صالح');
    }

    final webpEntries = entries
        .where((e) {
          final lower = e.name.toLowerCase();
          return lower.endsWith('.webp') || lower == 'meta.json';
        })
        .toList(growable: false);
    if (webpEntries.isEmpty) {
      throw const FormatException('لا توجد صفحات WebP داخل ملف الحزمة');
    }

    final decoder = ZLibDecoder(raw: true);
    var extracted = 0;
    for (final entry in webpEntries) {
      final safeName = entry.name.split('/').last.split('\\').last;
      if (safeName.isEmpty || safeName.contains('..')) continue;

      final lhOffset = entry.localHeaderOffset;
      if (lhOffset + 30 > zipBytes.length) continue;
      final bd = ByteData.sublistView(zipBytes);
      if (bd.getUint32(lhOffset, Endian.little) != 0x04034b50) continue;

      final nameLen = bd.getUint16(lhOffset + 26, Endian.little);
      final extraLen = bd.getUint16(lhOffset + 28, Endian.little);
      final dataStart = lhOffset + 30 + nameLen + extraLen;
      final dataEnd = dataStart + entry.compressedSize;
      if (dataEnd > zipBytes.length) continue;

      final compSlice = Uint8List.sublistView(zipBytes, dataStart, dataEnd);
      final List<int> outBytes;
      if (entry.method == 0) {
        outBytes = compSlice;
      } else if (entry.method == 8) {
        outBytes = decoder.convert(compSlice);
      } else {
        throw UnsupportedError('طريقة ضغط ZIP غير مدعومة: ${entry.method}');
      }

      final outFile = File('${dir.path}${Platform.pathSeparator}$safeName');
      await outFile.writeAsBytes(outBytes, flush: false);
      extracted++;
      if (extracted % 20 == 0 || extracted == webpEntries.length) {
        final frac = extracted / webpEntries.length;
        final p = progressStart + (1.0 - progressStart) * frac;
        onProgress?.call(p, 'فك الضغط: $extracted / ${webpEntries.length} صفحة');
      }
    }
    return extracted;
  }

  Future<void> deletePack(String mushafId) async {
    _metaCache.remove(mushafId);
    final dir = await mushafDir(mushafId);
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }

  /// Removes legacy pre-migration cache folders (not prefixed with `pack_`)
  /// inside `nahhas_moshafs/` to free storage without touching bookmarks or new packs.
  Future<int> cleanupLegacyCacheDirs() async {
    try {
      final base = await _resolveBaseDir();
      if (!base.existsSync()) return 0;
      var removed = 0;
      for (final entity in base.listSync()) {
        if (entity is Directory) {
          final name = entity.path.split(Platform.pathSeparator).last;
          if (!name.startsWith('pack_')) {
            await entity.delete(recursive: true);
            removed++;
          }
        }
      }
      return removed;
    } catch (_) {
      return 0;
    }
  }

  List<_ZipEntry> _parseCentralDirectory(Uint8List bytes) {
    if (bytes.length < 22) return const [];
    final bd = ByteData.sublistView(bytes);
    final minOffset = (bytes.length - 65557).clamp(0, bytes.length - 22);
    var eocdOffset = -1;
    for (var i = bytes.length - 22; i >= minOffset; i--) {
      if (bd.getUint32(i, Endian.little) == 0x06054b50) {
        eocdOffset = i;
        break;
      }
    }
    if (eocdOffset < 0) return const [];

    final cdOffset = bd.getUint32(eocdOffset + 16, Endian.little);
    final totalEntries = bd.getUint16(eocdOffset + 10, Endian.little);
    final out = <_ZipEntry>[];
    var pos = cdOffset;
    for (var i = 0; i < totalEntries && pos + 46 <= bytes.length; i++) {
      if (bd.getUint32(pos, Endian.little) != 0x02014b50) break;
      final method = bd.getUint16(pos + 10, Endian.little);
      final compSize = bd.getUint32(pos + 20, Endian.little);
      final nameLen = bd.getUint16(pos + 28, Endian.little);
      final extraLen = bd.getUint16(pos + 30, Endian.little);
      final commentLen = bd.getUint16(pos + 32, Endian.little);
      final localOffset = bd.getUint32(pos + 42, Endian.little);
      final nameBytes = bytes.sublist(pos + 46, pos + 46 + nameLen);
      final name = String.fromCharCodes(nameBytes);
      out.add(
        _ZipEntry(
          name: name,
          method: method,
          compressedSize: compSize,
          localHeaderOffset: localOffset,
        ),
      );
      pos += 46 + nameLen + extraLen + commentLen;
    }
    return out;
  }
}

class _ZipEntry {
  const _ZipEntry({
    required this.name,
    required this.method,
    required this.compressedSize,
    required this.localHeaderOffset,
  });

  final String name;
  final int method;
  final int compressedSize;
  final int localHeaderOffset;
}
