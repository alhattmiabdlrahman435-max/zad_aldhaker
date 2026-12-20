import 'package:qcf_quran_lite/qcf_quran_lite.dart'
    show getPageNumber, getVerseCount;
import '../models/quran_tafsir_pack_models.dart';
import 'quran_tafsir_service.dart';

/// Stateless offline full-text search helper across bundled and downloaded
/// Tafsir / Classical I'rab packs (supports both `v1` and `quranpedia_v2`).
class QuranTafsirSearchHelper {
  const QuranTafsirSearchHelper._();

  static final RegExp _diacriticsRe = RegExp(r'[\u064B-\u065F\u0670\u0640]');

  static String normalizeArabic(String s) => s
      .replaceAll(_diacriticsRe, '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');

  static Future<List<TafsirSearchHit>> searchPacks({
    required List<QuranTafsirPack> enabledPacks,
    required Future<DecodedTafsirPackData?> Function(String packId) loadPack,
    required String query,
    int limit = 40,
  }) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final qNorm = normalizeArabic(q);
    final hits = <TafsirSearchHit>[];

    for (final pack in enabledPacks) {
      if (hits.length >= limit) break;
      if (pack.packId == 'saadi' || pack.packId == 'muyassar') {
        if (pack.packId == 'saadi') await QuranTafsirService.ensureLoaded();
        for (int s = 1; s <= 114 && hits.length < limit; s++) {
          final count = getVerseCount(s);
          for (int a = 1; a <= count && hits.length < limit; a++) {
            final text = pack.packId == 'saadi'
                ? QuranTafsirService.getTafsirAlSaadi(s, a).text
                : QuranTafsirService.getTafsirAlMuyassar(s, a);
            if (text != null &&
                (text.contains(q) || normalizeArabic(text).contains(qNorm))) {
              hits.add(_buildHit(pack, s, a, text, q));
            }
          }
        }
      } else {
        final data = await loadPack(pack.packId);
        if (data == null) continue;
        final iterable = data.isV2
            ? data.refs.entries
                .map((e) => MapEntry(e.key, data.blocks[e.value]))
            : data.legacyMap.entries;
        for (final entry in iterable) {
          if (hits.length >= limit) break;
          if (entry.value.contains(q) ||
              normalizeArabic(entry.value).contains(qNorm)) {
            final parts = entry.key.split(':');
            if (parts.length != 2) continue;
            final s = int.tryParse(parts[0]);
            final a = int.tryParse(parts[1]);
            if (s != null && a != null) {
              hits.add(_buildHit(pack, s, a, entry.value, q));
            }
          }
        }
      }
    }
    return hits;
  }

  static TafsirSearchHit _buildHit(
    QuranTafsirPack pack,
    int surah,
    int ayah,
    String text,
    String q,
  ) {
    var idx = text.indexOf(q);
    if (idx < 0) idx = 0;
    final start = (idx - 35).clamp(0, text.length);
    final end = (idx + q.length + 75).clamp(0, text.length);
    final snippet =
        '${start > 0 ? '…' : ''}${text.substring(start, end).trim()}${end < text.length ? '…' : ''}';
    return TafsirSearchHit(
      packId: pack.packId,
      packNameAr: pack.nameAr,
      surah: surah,
      ayah: ayah,
      pageNumber: getPageNumber(surah, ayah).clamp(1, 604),
      snippet: snippet,
    );
  }
}
