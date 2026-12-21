import 'nahhas_audio_models.dart';
import 'quran_nahhas_page_models.dart';
import 'quran_surah_metadata.dart';

/// Configuration for Section 3 Hifz Loop / Range Repeat audio playback.
/// `rangeRepeatCount == 0` represents infinite (`∞`) range repetition.
class NahhasHifzLoopConfig {
  const NahhasHifzLoopConfig({
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
    this.ayahRepeatCount = 3,
    this.rangeRepeatCount = 3,
  });

  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;
  final int ayahRepeatCount;
  final int rangeRepeatCount;

  bool get isInfiniteRange => rangeRepeatCount <= 0;

  bool get isValid {
    if (startSurah < 1 || startSurah > 114) return false;
    if (endSurah < 1 || endSurah > 114) return false;
    if (startSurah > endSurah) return false;
    if (startSurah == endSurah && startAyah > endAyah) return false;
    return ayahRepeatCount >= 1 && rangeRepeatCount >= 0;
  }

  /// Collects all unique ayahs in `[start..end]` ordered by mushaf flow.
  List<NahhasQueuedAyah> buildRangeQueue(NahhasAyahRectsData rects) {
    if (!isValid) return const [];
    final out = <NahhasQueuedAyah>[];
    final seen = <String>{};
    for (var p = 1; p <= rects.totalPages; p++) {
      for (final o in rects.ayahsOnPage(p)) {
        final afterStart = o.surah > startSurah ||
            (o.surah == startSurah && o.ayahMadani >= startAyah);
        final beforeEnd = o.surah < endSurah ||
            (o.surah == endSurah && o.ayahMadani <= endAyah);
        if (!afterStart || !beforeEnd) continue;
        final key = '${o.surah}:${o.ayahKufi}';
        if (seen.add(key)) {
          out.add(NahhasQueuedAyah(pageNumber: p, ayah: o));
        }
      }
    }
    return out;
  }

  String progressBadge({
    required int currentAyahRep,
    required int currentRangeRep,
  }) {
    final rangeTotal = isInfiniteRange ? '∞' : '$rangeRepeatCount';
    return 'آية $currentAyahRep/$ayahRepeatCount • دورة $currentRangeRep/$rangeTotal';
  }

  String summaryLabel() {
    final sName = QuranSurahMetadata.nameAr(startSurah);
    final eName = QuranSurahMetadata.nameAr(endSurah);
    if (startSurah == endSurah) {
      return '$sName ($startAyah ← $endAyah)';
    }
    return '$sName:$startAyah ← $eName:$endAyah';
  }

  /// Computes next `(queueIndex, ayahRep, rangeRep)` or `null` when finished.
  ({int queueIndex, int ayahRep, int rangeRep})? nextStep({
    required int queueIndex,
    required int queueLength,
    required int ayahRep,
    required int rangeRep,
  }) {
    if (ayahRep < ayahRepeatCount) {
      return (queueIndex: queueIndex, ayahRep: ayahRep + 1, rangeRep: rangeRep);
    }
    if (queueIndex + 1 < queueLength) {
      return (queueIndex: queueIndex + 1, ayahRep: 1, rangeRep: rangeRep);
    }
    if (isInfiniteRange || rangeRep < rangeRepeatCount) {
      return (queueIndex: 0, ayahRep: 1, rangeRep: rangeRep + 1);
    }
    return null;
  }
}
