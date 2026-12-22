import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/nahhas_books_models.dart';

/// Lazy loader, downloader, cache manager, favorites, and reading-progress
/// store strictly for Section 3's «مكتبة الكتب والمتون العلمية».
class NahhasBooksStore {
  NahhasBooksStore._();
  static final NahhasBooksStore instance = NahhasBooksStore._();

  static const String _mutoonAssetPath =
      'assets/quran/nahhas_books/nahhas_mutoon.json.gz';
  static const String _prefsFavoritesKey = 'nahhas_books_favorites_v1';
  static const String _prefsProgressPrefix = 'nahhas_book_last_pos_v1_';
  static const String _prefsMatnBookmarksPrefix = 'nahhas_matn_bm_v1_';
  static const String _prefsFontSizeKey = 'nahhas_matn_font_size_v1';
  static const String _prefsThemeKey = 'nahhas_books_reader_theme_v1';

  Map<String, NahhasMatnContent>? _mutoonCache;
  Directory? _booksDirCache;
  final Map<String, HttpClient> _activeDownloads = {};

  Future<Map<String, NahhasMatnContent>> loadAllMutoon() async {
    if (_mutoonCache != null) return _mutoonCache!;
    final raw = await rootBundle.load(_mutoonAssetPath);
    final decodedBytes = gzip.decode(raw.buffer.asUint8List());
    final map = jsonDecode(utf8.decode(decodedBytes)) as Map<String, dynamic>;
    final list = (map['mutoon'] as List?) ?? const [];
    final out = <String, NahhasMatnContent>{};
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        final content = NahhasMatnContent.fromJson(item);
        if (content.id.isNotEmpty) {
          out[content.id] = content;
        }
      }
    }
    _mutoonCache = out;
    return out;
  }

  Future<NahhasMatnContent?> loadMatn(String id) async {
    final all = await loadAllMutoon();
    return all[id];
  }

  Future<Directory> _resolveBooksDir() async {
    if (_booksDirCache != null) return _booksDirCache!;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}nahhas_books');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    _booksDirCache = dir;
    return dir;
  }

  Future<File> localPdfFile(NahhasBookEntry entry) async {
    final dir = await _resolveBooksDir();
    final name = entry.assetFileName.isNotEmpty
        ? entry.assetFileName
        : '${entry.id}.pdf';
    return File('${dir.path}${Platform.pathSeparator}$name');
  }

  Future<bool> isPdfDownloaded(NahhasBookEntry entry) async {
    if (entry.kind != NahhasBookKind.pdf) return true;
    final f = await localPdfFile(entry);
    return f.existsSync() && f.lengthSync() > 1024;
  }

  Future<Set<String>> downloadedBookIds() async {
    final result = <String>{};
    for (final entry in NahhasBookEntry.catalog) {
      if (entry.kind == NahhasBookKind.pdf && await isPdfDownloaded(entry)) {
        result.add(entry.id);
      }
    }
    return result;
  }

  Future<File> downloadPdf({
    required NahhasBookEntry entry,
    void Function(double progress, String label)? onProgress,
  }) async {
    final uri = Uri.tryParse(entry.remoteUrl.trim());
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      throw const FormatException('رابط الكتاب غير صالح');
    }
    final target = await localPdfFile(entry);
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');

    cancelDownload(entry.id);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    _activeDownloads[entry.id] = client;

    try {
      onProgress?.call(0.02, 'جاري الاتصال بالخادم...');
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'zad-aldhaker-app');
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('فشل التنزيل (HTTP ${res.statusCode})', uri: uri);
      }
      final total = res.contentLength;
      var received = 0;
      final sink = part.openWrite();
      try {
        await for (final chunk in res) {
          if (!_activeDownloads.containsKey(entry.id)) {
            throw const HttpException('تم إلغاء التنزيل');
          }
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            final mb = (received / 1048576).toStringAsFixed(1);
            final totMb = (total / 1048576).toStringAsFixed(1);
            onProgress?.call(
              (received / total).clamp(0.0, 1.0),
              '$mb / $totMb م.ب',
            );
          } else {
            final mb = (received / 1048576).toStringAsFixed(1);
            onProgress?.call(0.5, '$mb م.ب');
          }
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      if (target.existsSync()) {
        await target.delete();
      }
      await part.rename(target.path);
      onProgress?.call(1.0, 'اكتمل التنزيل ✓');
      return target;
    } catch (_) {
      if (part.existsSync()) {
        try {
          await part.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      _activeDownloads.remove(entry.id);
      client.close(force: false);
    }
  }

  void cancelDownload(String bookId) {
    final existing = _activeDownloads.remove(bookId);
    existing?.close(force: true);
  }

  Future<void> deletePdf(NahhasBookEntry entry) async {
    final f = await localPdfFile(entry);
    if (f.existsSync()) {
      await f.delete();
    }
  }

  // ── Favorites, Last Position, Bookmarks, Reader Prefs ──

  Future<Set<String>> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_prefsFavoritesKey) ?? const []).toSet();
  }

  Future<Set<String>> toggleFavorite(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList(_prefsFavoritesKey) ?? const []).toSet();
    if (!set.add(bookId)) set.remove(bookId);
    await prefs.setStringList(_prefsFavoritesKey, set.toList());
    return set;
  }

  Future<int> loadLastPosition(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('$_prefsProgressPrefix$bookId') ?? 1;
  }

  Future<void> saveLastPosition(String bookId, int position) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_prefsProgressPrefix$bookId', position);
  }

  Future<Set<int>> loadMatnBookmarks(String matnId) async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList('$_prefsMatnBookmarksPrefix$matnId') ?? const [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
  }

  Future<Set<int>> toggleMatnBookmark(String matnId, int verseNumber) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsMatnBookmarksPrefix$matnId';
    final set = (prefs.getStringList(key) ?? const [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
    if (!set.add(verseNumber)) set.remove(verseNumber);
    final sorted = set.toList()..sort();
    await prefs.setStringList(key, sorted.map((e) => e.toString()).toList());
    return set;
  }

  Future<double> loadMatnFontSize() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getDouble(_prefsFontSizeKey) ?? 18.0).clamp(14.0, 28.0);
  }

  Future<void> saveMatnFontSize(double size) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefsFontSizeKey, size.clamp(14.0, 28.0));
  }

  Future<int> loadReaderThemeIndex() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt(_prefsThemeKey) ?? 0).clamp(0, 2);
  }

  Future<void> saveReaderThemeIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsThemeKey, index.clamp(0, 2));
  }

  /// Strips Arabic diacritics/tatweel for tolerant search inside Mutoon & catalog.
  static String normalizeArabic(String input) {
    return input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .trim()
        .toLowerCase();
  }
}
