import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/quran_riwayah_mushaf_models.dart';
import 'quran_tafsir_pack_fetcher.dart';

/// Offline on-demand store & font loader for the 7 full-text Riwayah Mushafs
/// (`ورش`, `قالون`, `شعبة`, `الدوري`, `السوسي`, `البزي`, `قنبل`).
class QuranRiwayahMushafStore extends ChangeNotifier {
  QuranRiwayahMushafStore._();

  static final QuranRiwayahMushafStore instance = QuranRiwayahMushafStore._();

  static const String _prefActiveMushafKey = 'quran_active_riwayah_mushaf_id';

  final Set<int> _installedIds = <int>{};
  final Set<int> _loadedFonts = <int>{};
  final Map<int, double> _downloadProgress = <int, double>{};
  final Set<int> _cancelledIds = <int>{};
  final Map<int, RiwayahMushafData> _cache = <int, RiwayahMushafData>{};

  int? _activeMushafId; // null = Hafs (default built-in Mushaf)
  bool _initialized = false;
  Future<void>? _initFuture;

  int? get activeMushafId => _activeMushafId;
  bool get isRiwayahActive => activeMeta != null && activeData != null;

  RiwayahMushafMeta? get activeMeta => riwayahMushafById(_activeMushafId);

  RiwayahMushafData? get activeData =>
      _activeMushafId == null ? null : _cache[_activeMushafId];

  bool isInstalled(int mushafId) => _installedIds.contains(mushafId);

  double? downloadProgress(int mushafId) => _downloadProgress[mushafId];

  Future<Directory> _packsDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final packs = Directory(p.join(dir.path, 'quran_packs', 'riwayah_mushafs'));
    if (!await packs.exists()) {
      await packs.create(recursive: true);
    }
    return packs;
  }

  Future<File> _dumpFile(RiwayahMushafMeta meta) async {
    final dir = await _packsDir();
    return File(p.join(dir.path, 'mushaf_${meta.mushafId}.json.gz'));
  }

  Future<File> _fontFile(RiwayahMushafMeta meta) async {
    final dir = await _packsDir();
    return File(p.join(dir.path, 'font_${meta.mushafId}${meta.fontExtension}'));
  }

  Future<void> ensureInitialized() {
    if (_initialized) return Future.value();
    return _initFuture ??= _initFromDisk();
  }

  Future<void> _initFromDisk() async {
    try {
      await refreshInstalledStatus();
      int? savedId;
      try {
        final prefs = await SharedPreferences.getInstance();
        savedId = prefs.getInt(_prefActiveMushafKey);
      } catch (_) {}

      final meta = riwayahMushafById(savedId);
      if (meta != null && _installedIds.contains(meta.mushafId)) {
        await _loadPackIntoMemory(meta);
        _activeMushafId = meta.mushafId;
      } else {
        _activeMushafId = null;
      }
      _initialized = true;
      notifyListeners();
    } catch (e) {
      debugPrint('QuranRiwayahMushafStore init failed: $e');
      _activeMushafId = null;
      _initialized = true;
    } finally {
      _initFuture = null;
    }
  }

  Future<void> refreshInstalledStatus() async {
    _installedIds.clear();
    for (final meta in kSupportedRiwayahMushafs) {
      final df = await _dumpFile(meta);
      final ff = await _fontFile(meta);
      if (await df.exists() &&
          await ff.exists() &&
          await df.length() > 1024 &&
          await ff.length() > 1024) {
        _installedIds.add(meta.mushafId);
      }
    }
    notifyListeners();
  }

  Future<void> _loadPackIntoMemory(RiwayahMushafMeta meta) async {
    if (!_loadedFonts.contains(meta.mushafId)) {
      final ff = await _fontFile(meta);
      final fontBytes = await ff.readAsBytes();
      final loader = FontLoader(meta.fontFamily);
      loader.addFont(Future.value(ByteData.sublistView(fontBytes)));
      await loader.load();
      _loadedFonts.add(meta.mushafId);
    }
    if (!_cache.containsKey(meta.mushafId)) {
      final df = await _dumpFile(meta);
      final gzBytes = await df.readAsBytes();
      final parsed = await compute(
        parseMushafDump,
        (mushafId: meta.mushafId, gzBytes: gzBytes),
      );
      if (!verifyIntegrity(parsed, meta)) {
        throw const FormatException('Corrupt local Riwayah mushaf pack.');
      }
      _cache[meta.mushafId] = parsed;
    }
  }

  void cancelDownload(int mushafId) {
    _cancelledIds.add(mushafId);
  }

  /// Downloads both the `.json.gz` dump and `.ttf`/`.otf` font on-demand,
  /// validates SFNT magic bytes and exact ayah/page integrity, and stores offline.
  Future<bool> downloadAndInstall(int mushafId) async {
    final meta = riwayahMushafById(mushafId);
    if (meta == null || _downloadProgress.containsKey(mushafId)) return false;

    _cancelledIds.remove(mushafId);
    _downloadProgress[mushafId] = 0.02;
    notifyListeners();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    File? tmpDump;
    File? tmpFont;
    try {
      final rawGz = await QuranTafsirPackFetcher.fetchQuranpediaDump(
        client,
        Uri.parse(meta.dumpUrl),
        onProgress: (v) {
          _downloadProgress[mushafId] = (v * 0.65).clamp(0.02, 0.68);
          notifyListeners();
        },
        isCancelled: () => _cancelledIds.contains(mushafId),
      );
      if (_cancelledIds.contains(mushafId)) return false;

      _downloadProgress[mushafId] = 0.70;
      notifyListeners();
      final fontBytes = await _fetchBinary(
        client,
        Uri.parse(meta.fontUrl),
        mushafId,
      );
      if (_cancelledIds.contains(mushafId)) return false;
      if (!isValidFontHeader(fontBytes)) {
        throw const FormatException('Invalid TTF/OTF font file.');
      }

      _downloadProgress[mushafId] = 0.88;
      notifyListeners();
      final parsed = await compute(
        parseMushafDump,
        (mushafId: meta.mushafId, gzBytes: rawGz),
      );
      if (!verifyIntegrity(parsed, meta)) {
        throw const FormatException('Riwayah dump failed integrity check.');
      }

      final targetDump = await _dumpFile(meta);
      final targetFont = await _fontFile(meta);
      tmpDump = File('${targetDump.path}.tmp');
      tmpFont = File('${targetFont.path}.tmp');

      await tmpDump.writeAsBytes(rawGz, flush: true);
      await tmpFont.writeAsBytes(fontBytes, flush: true);
      await tmpDump.rename(targetDump.path);
      tmpDump = null;
      await tmpFont.rename(targetFont.path);
      tmpFont = null;

      final loader = FontLoader(meta.fontFamily);
      loader.addFont(
        Future.value(ByteData.sublistView(Uint8List.fromList(fontBytes))),
      );
      await loader.load();
      _loadedFonts.add(meta.mushafId);
      _cache[meta.mushafId] = parsed;
      _installedIds.add(meta.mushafId);
      _downloadProgress.remove(mushafId);
      notifyListeners();
      return true;
    } catch (e) {
      for (final f in [tmpDump, tmpFont]) {
        if (f != null && await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      debugPrint('QuranRiwayahMushafStore download($mushafId) failed: $e');
      _downloadProgress.remove(mushafId);
      notifyListeners();
      return false;
    } finally {
      _cancelledIds.remove(mushafId);
      client.close(force: true);
    }
  }

  Future<List<int>> _fetchBinary(
    HttpClient client,
    Uri uri,
    int mushafId,
  ) async {
    final req = await client.getUrl(uri);
    req.headers.set('Accept', '*/*');
    req.headers.set('User-Agent', 'ZadAlDhaker/1.0');
    final resp = await req.close().timeout(const Duration(seconds: 30));
    if (resp.statusCode != 200) {
      await resp.drain<void>();
      throw HttpException('HTTP ${resp.statusCode} for $uri');
    }
    final total = resp.contentLength;
    final builder = BytesBuilder(copy: false);
    int received = 0;
    await for (final chunk in resp.timeout(const Duration(seconds: 45))) {
      if (_cancelledIds.contains(mushafId)) {
        throw const HttpException('Download cancelled');
      }
      builder.add(chunk);
      received += chunk.length;
      if (total > 0) {
        _downloadProgress[mushafId] =
            (0.70 + 0.16 * (received / total)).clamp(0.70, 0.86);
        notifyListeners();
      }
    }
    return builder.takeBytes();
  }

  /// Switches the active Mushaf Riwayah (`null` returns cleanly to Hafs).
  Future<bool> activateRiwayah(int? mushafId) async {
    if (mushafId == null) {
      _activeMushafId = null;
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefActiveMushafKey);
      } catch (_) {}
      return true;
    }
    final meta = riwayahMushafById(mushafId);
    if (meta == null) return false;
    if (!_installedIds.contains(mushafId)) {
      await refreshInstalledStatus();
      if (!_installedIds.contains(mushafId)) return false;
    }
    try {
      await _loadPackIntoMemory(meta);
      _activeMushafId = mushafId;
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_prefActiveMushafKey, mushafId);
      } catch (_) {}
      return true;
    } catch (e) {
      debugPrint('Failed activating Riwayah $mushafId: $e');
      return false;
    }
  }

  Future<void> deletePack(int mushafId) async {
    final meta = riwayahMushafById(mushafId);
    if (meta == null) return;
    if (_activeMushafId == mushafId) {
      await activateRiwayah(null);
    }
    _cache.remove(mushafId);
    _installedIds.remove(mushafId);
    for (final f in [await _dumpFile(meta), await _fontFile(meta)]) {
      if (await f.exists()) await f.delete();
    }
    notifyListeners();
  }

  List<RiwayahAyah> getPageAyahs(int page) =>
      activeData?.byPage[page] ?? const [];

  List<RiwayahAyah> getSurahAyahs(int surah) =>
      activeData?.bySurah[surah] ?? const [];

  int firstSurahOnPage(int page) {
    final ayahs = getPageAyahs(page);
    return ayahs.isNotEmpty ? ayahs.first.surah : 1;
  }

  int firstAyahOnPage(int page) {
    final ayahs = getPageAyahs(page);
    return ayahs.isNotEmpty ? ayahs.first.number : 1;
  }

  int? pageForSurah(int surah) {
    final ayahs = getSurahAyahs(surah);
    return ayahs.isNotEmpty ? ayahs.first.pageNumber : null;
  }

  /// Resolves a [RiwayahAyah] for [surah] and [number]. When [matchHafsNumber]
  /// is true, searches `hafsAyahNumbers` first so cross-references from Hafs
  /// QuickJump/Search/Tafsir land on the exact corresponding Riwayah ayah.
  RiwayahAyah? findAyah(
    int surah,
    int number, {
    bool matchHafsNumber = false,
  }) {
    final ayahs = getSurahAyahs(surah);
    if (ayahs.isEmpty) return null;
    if (matchHafsNumber) {
      for (final a in ayahs) {
        if (a.hafsAyahNumbers.contains(number)) return a;
      }
    }
    for (final a in ayahs) {
      if (a.number == number) return a;
    }
    return null;
  }

  int? pageForSurahAyah(
    int surah,
    int number, {
    bool matchHafsNumber = false,
  }) =>
      findAyah(surah, number, matchHafsNumber: matchHafsNumber)?.pageNumber;

  @visibleForTesting
  void loadForTest(RiwayahMushafData data) {
    _cache[data.mushafId] = data;
    _installedIds.add(data.mushafId);
    _loadedFonts.add(data.mushafId);
    _activeMushafId = data.mushafId;
    _initialized = true;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTest() {
    _installedIds.clear();
    _loadedFonts.clear();
    _downloadProgress.clear();
    _cancelledIds.clear();
    _cache.clear();
    _activeMushafId = null;
    _initialized = false;
    _initFuture = null;
    notifyListeners();
  }

  static bool isValidFontHeader(List<int> bytes) {
    if (bytes.length < 12) return false;
    final b0 = bytes[0], b1 = bytes[1], b2 = bytes[2], b3 = bytes[3];
    final isTtf = b0 == 0x00 && b1 == 0x01 && b2 == 0x00 && b3 == 0x00;
    final isTrue = b0 == 0x74 && b1 == 0x72 && b2 == 0x75 && b3 == 0x65;
    final isOtf = b0 == 0x4F && b1 == 0x54 && b2 == 0x54 && b3 == 0x4F;
    return isTtf || isTrue || isOtf;
  }

  static RiwayahMushafData parseMushafDump(
    ({int mushafId, List<int> gzBytes}) input,
  ) {
    final decoded = jsonDecode(utf8.decode(gzip.decode(input.gzBytes)));
    final root = (decoded is Map && decoded['data'] is Map)
        ? decoded['data'] as Map
        : decoded;
    if (root is! Map || root['surahs'] is! List) {
      throw const FormatException('Invalid Quranpedia mushaf JSON structure.');
    }

    final byPage = <int, List<RiwayahAyah>>{};
    final bySurah = <int, List<RiwayahAyah>>{};
    int totalAyahs = 0;

    for (final sRaw in root['surahs'] as List) {
      if (sRaw is! Map) continue;
      final surahId = (sRaw['id'] as num?)?.toInt();
      final ayahsRaw = sRaw['ayahs'];
      if (surahId == null || surahId < 1 || surahId > 114) continue;
      if (ayahsRaw is! List) continue;

      final surahList = <RiwayahAyah>[];
      for (final aRaw in ayahsRaw) {
        if (aRaw is! Map) continue;
        final numVal = (aRaw['number'] as num?)?.toInt();
        final pgVal = (aRaw['page_number'] as num?)?.toInt();
        final textVal = '${aRaw['text'] ?? ''}'.trim();
        if (numVal == null || pgVal == null || textVal.isEmpty) continue;
        final rawHafs = aRaw['number_in_hafs'];
        final hafsNums = <int>[
          if (rawHafs is List)
            for (final n in rawHafs)
              if (n is num) n.toInt(),
        ];
        final ayah = RiwayahAyah(
          surah: surahId,
          number: numVal,
          pageNumber: pgVal,
          juz: (aRaw['juz'] as num?)?.toInt() ?? 1,
          hizb: (aRaw['hizb'] as num?)?.toInt() ?? 1,
          text: textVal,
          marker: '${aRaw['marker'] ?? ''}',
          hafsAyahNumbers: hafsNums.isEmpty ? [numVal] : hafsNums,
        );
        surahList.add(ayah);
        byPage.putIfAbsent(pgVal, () => <RiwayahAyah>[]).add(ayah);
        totalAyahs++;
      }
      if (surahList.isNotEmpty) bySurah[surahId] = surahList;
    }

    return RiwayahMushafData(
      mushafId: input.mushafId,
      byPage: byPage,
      bySurah: bySurah,
      totalAyahs: totalAyahs,
      surahCount: bySurah.length,
      pageCount: byPage.length,
    );
  }

  static bool verifyIntegrity(
    RiwayahMushafData data,
    RiwayahMushafMeta meta,
  ) {
    if (data.surahCount != 114) return false;
    if (data.totalAyahs != meta.expectedAyahCount) return false;
    if (data.pageCount != meta.totalPages) return false;
    return true;
  }
}
