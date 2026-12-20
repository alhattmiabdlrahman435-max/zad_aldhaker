import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/quran_nahhas_mushaf_models.dart';

/// Color-coded Qira'at Usool & Farsh categories matching Sheikh Ali Al-Nahhas's
/// digital Mushaf color legend (extensible for Warsh and other Riwayat).
enum QiraatUsoolCategory {
  diff,
  meemJam,
  ghunnaLamRa,
  tayyibaMadd;

  String get labelAr {
    switch (this) {
      case QiraatUsoolCategory.diff:
        return 'الحرف المختلف';
      case QiraatUsoolCategory.meemJam:
        return 'ميم الجمع';
      case QiraatUsoolCategory.ghunnaLamRa:
        return 'الغنة في اللام والراء من الطيبة';
      case QiraatUsoolCategory.tayyibaMadd:
        return 'مد التعظيم من الطيبة';
    }
  }

  Color color({required bool isDark}) {
    switch (this) {
      case QiraatUsoolCategory.diff:
        return isDark ? const Color(0xFFFF5C5C) : const Color(0xFFDC0000);
      case QiraatUsoolCategory.meemJam:
        return isDark ? const Color(0xFFC084FC) : const Color(0xFF7030A0);
      case QiraatUsoolCategory.ghunnaLamRa:
        return isDark ? const Color(0xFFFB923C) : const Color(0xFFE36C0A);
      case QiraatUsoolCategory.tayyibaMadd:
        return isDark ? const Color(0xFF34D399) : const Color(0xFF009944);
    }
  }

  Color get pillColor {
    switch (this) {
      case QiraatUsoolCategory.diff:
        return const Color(0xFFE00000);
      case QiraatUsoolCategory.meemJam:
        return const Color(0xFF7030A0);
      case QiraatUsoolCategory.ghunnaLamRa:
        return const Color(0xFFE36C0A);
      case QiraatUsoolCategory.tayyibaMadd:
        return const Color(0xFF009944);
    }
  }
}

/// Abstract rule set for Riwayah-specific programmatic Usool/Farsh highlighting.
/// Future Riwayat (Warsh: taqlil/ibdal/naql/badal, Douri, Sousi, Shubah, Bazzi,
/// Qunbul) implement this interface without changing the digital page UI.
abstract class QiraatUsoolRuleSet {
  String get riwayahId;
  List<QiraatUsoolCategory> get legendCategories;

  List<InlineSpan> buildAyahSpans({
    required int surah,
    required int ayah,
    required String ayahText,
    required List<NahhasMarginNote> ayahNotes,
    required Set<QiraatUsoolCategory> enabledCategories,
    required bool isDark,
    required String? activeNoteId,
    required List<TapGestureRecognizer> recognizers,
    required void Function(String noteId, String word) onTapFarshWord,
    required void Function(int surah, int ayah, String word) onTapRegularWord,
  });
}

/// Programmatic Usool & Farsh highlighter for Qaloon 'an Nafi' (Shatibiyyah & Tayyibah).
class QaloonUsoolRuleSet implements QiraatUsoolRuleSet {
  const QaloonUsoolRuleSet();

  @override
  String get riwayahId => 'qaloon';

  @override
  List<QiraatUsoolCategory> get legendCategories => QiraatUsoolCategory.values;

  static final RegExp _diacriticsRe = RegExp(
    r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u08D3-\u08FF]',
  );
  static final RegExp _nonArLettersRe = RegExp(r'[^ء-ي]');
  static final RegExp _waqfStripRe = RegExp(r'[\u06D6-\u06ED]');
  static final RegExp _meemRe = RegExp(
    r'(?:ه|ك|ت)[\u064B-\u065F\u0670\u06D6-\u06ED]*م[\u064B-\u065F\u0670\u06D6-\u06ED]*$',
  );
  static final RegExp _tanweenRe = RegExp(
    r'[\u064B\u064C\u064D\u0657\u065E\u08F0-\u08F2\u0656]',
  );
  static final RegExp _noonSakinEndRe = RegExp(r'ن[\u0652\u06E1]?$');
  static final RegExp _trailingWaqfRe = RegExp(r'[\u06D6-\u06ED]+$');
  static final RegExp _leadingLamRaRe = RegExp(
    r'^([لر][\u064B-\u065F\u0670]*)(.*)$',
  );

  static const Set<String> _nonMeemEndings = {
    'اللهم', 'جهنم', 'ابراهيم', 'مريم', 'حكيم', 'عليم', 'رحيم', 'كريم',
    'عظيم', 'اليم', 'مستقيم', 'قديم', 'مقيم', 'اثيم', 'حميم', 'سقيم',
    'يتيم', 'ذميم', 'رجيم', 'خصيم', 'تسنيم', 'نعيم', 'جحيم', 'عميم',
    'فهم', 'علم', 'حكم', 'ظلم', 'سلم', 'كلم', 'ختم', 'نعم',
  };

  static const Set<String> _explicitMeemPronouns = {
    'هم', 'كم', 'انتم', 'كنتم', 'لهم', 'بهم', 'فيهم', 'منهم', 'عليهم',
    'اليهم', 'لكم', 'بكم', 'فيكم', 'منكم', 'عليكم', 'اليكم', 'عنهم', 'عنكم',
  };

  static const Set<String> _noonParticles = {
    'من', 'عن', 'ان', 'لن', 'فان', 'وان', 'ممن', 'عمن',
  };

  static String stripArabic(String s) {
    return s
        .replaceAll(_diacriticsRe, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(_nonArLettersRe, '');
  }

  static bool isMeemJam(String word) {
    final plain = stripArabic(word);
    if (plain.length < 2 || !plain.endsWith('م')) return false;
    if (_nonMeemEndings.contains(plain)) return false;
    if (_explicitMeemPronouns.contains(plain)) return true;
    return _meemRe.hasMatch(word.replaceAll(_waqfStripRe, ''));
  }

  static bool hasTanweenOrNoonSakin(String word) {
    final tail = word.length > 4 ? word.substring(word.length - 4) : word;
    if (_tanweenRe.hasMatch(tail)) return true;
    final trimmed = word.replaceAll(_trailingWaqfRe, '');
    if (_noonSakinEndRe.hasMatch(trimmed)) {
      final plain = stripArabic(trimmed);
      if (_noonParticles.contains(plain) || !plain.endsWith('ون')) {
        return true;
      }
    }
    return false;
  }

  static bool startsWithLamOrRa(String word) =>
      word.isNotEmpty && (word.startsWith('ل') || word.startsWith('ر'));

  @override
  List<InlineSpan> buildAyahSpans({
    required int surah,
    required int ayah,
    required String ayahText,
    required List<NahhasMarginNote> ayahNotes,
    required Set<QiraatUsoolCategory> enabledCategories,
    required bool isDark,
    required String? activeNoteId,
    required List<TapGestureRecognizer> recognizers,
    required void Function(String noteId, String word) onTapFarshWord,
    required void Function(int surah, int ayah, String word) onTapRegularWord,
  }) {
    final words =
        ayahText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final wordToNote = <int, String>{};

    // 1. Farsh word mapping from Ayah margin notes
    for (final n in ayahNotes) {
      final w = n.word;
      if (w == null || w.isEmpty) continue;
      final nw = w.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
      final target = stripArabic(w);
      if (target.isEmpty) continue;
      for (var i = 0; i + nw.length <= words.length; i++) {
        final slice = words.sublist(i, i + nw.length).join(' ');
        if (stripArabic(slice) == target) {
          for (var k = i; k < i + nw.length; k++) {
            wordToNote.putIfAbsent(k, () => n.id);
          }
          break;
        }
      }
    }

    // 2. Ghunna in Lam / Ra (Tayyibah)
    final ghunnaPrev = <int>{};
    final ghunnaNext = <int>{};
    for (var i = 0; i < words.length - 1; i++) {
      if (hasTanweenOrNoonSakin(words[i]) && startsWithLamOrRa(words[i + 1])) {
        ghunnaPrev.add(i);
        ghunnaNext.add(i + 1);
      }
    }

    // 3. Madd al-Ta'zeem (Tayyibah): لا إله إلا
    final tazeemIdx = <int>{};
    for (var i = 0; i < words.length - 2; i++) {
      if (stripArabic(words[i]) == 'لا' &&
          stripArabic(words[i + 1]) == 'اله' &&
          stripArabic(words[i + 2]) == 'الا') {
        tazeemIdx.add(i);
      }
    }

    final diffColor = QiraatUsoolCategory.diff.color(isDark: isDark);
    final meemColor = QiraatUsoolCategory.meemJam.color(isDark: isDark);
    final ghunnaColor = QiraatUsoolCategory.ghunnaLamRa.color(isDark: isDark);
    final tayyibaColor = QiraatUsoolCategory.tayyibaMadd.color(isDark: isDark);
    final activeBg =
        isDark ? const Color(0xFF4B3D0B) : const Color(0xFFFFF3B0);

    final showDiff = enabledCategories.contains(QiraatUsoolCategory.diff);
    final showMeem = enabledCategories.contains(QiraatUsoolCategory.meemJam);
    final showGhunna =
        enabledCategories.contains(QiraatUsoolCategory.ghunnaLamRa);
    final showTayyiba =
        enabledCategories.contains(QiraatUsoolCategory.tayyibaMadd);

    final spans = <InlineSpan>[];
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (i > 0) spans.add(const TextSpan(text: ' '));

      final noteId = wordToNote[i];
      if (noteId != null) {
        final rec = TapGestureRecognizer()
          ..onTap = () => onTapFarshWord(noteId, w);
        recognizers.add(rec);
        final isActive = activeNoteId == noteId;
        spans.add(
          TextSpan(
            text: w,
            recognizer: rec,
            style: TextStyle(
              color: showDiff ? diffColor : null,
              backgroundColor: isActive ? activeBg : null,
            ),
          ),
        );
        continue;
      }

      final regularRec = TapGestureRecognizer()
        ..onTap = () => onTapRegularWord(surah, ayah, w);
      recognizers.add(regularRec);

      if (tazeemIdx.contains(i) && showTayyiba) {
        spans.add(
          TextSpan(
            text: w,
            recognizer: regularRec,
            style: TextStyle(color: tayyibaColor),
          ),
        );
      } else if (ghunnaPrev.contains(i) && showGhunna) {
        spans.add(
          TextSpan(
            text: w,
            recognizer: regularRec,
            style: TextStyle(color: ghunnaColor),
          ),
        );
      } else if (ghunnaNext.contains(i) && showGhunna) {
        final m = _leadingLamRaRe.firstMatch(w);
        if (m != null) {
          final lead = m.group(1)!;
          final rest = m.group(2)!;
          spans.add(
            TextSpan(
              text: lead,
              recognizer: regularRec,
              style: TextStyle(color: ghunnaColor),
            ),
          );
          if (rest.isNotEmpty) {
            spans.addAll(
              _buildMeemOrPlain(
                rest,
                showMeem: showMeem,
                meemColor: meemColor,
                recognizer: regularRec,
              ),
            );
          }
        } else {
          spans.add(TextSpan(text: w, recognizer: regularRec));
        }
      } else {
        spans.addAll(
          _buildMeemOrPlain(
            w,
            showMeem: showMeem,
            meemColor: meemColor,
            recognizer: regularRec,
          ),
        );
      }
    }
    return spans;
  }

  List<InlineSpan> _buildMeemOrPlain(
    String word, {
    required bool showMeem,
    required Color meemColor,
    required TapGestureRecognizer recognizer,
  }) {
    if (!showMeem || !isMeemJam(word)) {
      return [TextSpan(text: word, recognizer: recognizer)];
    }
    final idx = word.lastIndexOf('م');
    if (idx < 0) return [TextSpan(text: word, recognizer: recognizer)];
    return [
      if (idx > 0)
        TextSpan(text: word.substring(0, idx), recognizer: recognizer),
      TextSpan(
        text: word.substring(idx),
        recognizer: recognizer,
        style: TextStyle(color: meemColor),
      ),
    ];
  }
}

/// Registry resolving the appropriate [QiraatUsoolRuleSet] by Riwayah ID.
class QiraatUsoolHighlighter {
  const QiraatUsoolHighlighter._();

  static const QiraatUsoolRuleSet qaloon = QaloonUsoolRuleSet();

  static QiraatUsoolRuleSet forRiwayah(String riwayahId) {
    switch (riwayahId) {
      case 'qaloon':
      default:
        return qaloon;
    }
  }
}
