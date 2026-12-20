import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';

/// Pure display-layer formatter for Arabic Tafsir & scholarly texts.
///
/// Cleans legacy digitization artifacts at render time (never modifies stored
/// source files):
/// - Unescapes double-escaped quotes `\"` -> `«...»`.
/// - Converts curly-brace verse quotes `{ ... }` -> ornate `﴿...﴾`.
/// - Converts legacy ASCII commas `,` in Arabic prose -> `،`.
/// - Styles Quranic verse quotes `﴿...﴾` and quoted sayings `«...»` cleanly.
class TafsirTextFormatter {
  const TafsirTextFormatter._();

  static final RegExp _curlyVerseRe = RegExp(r'\{\s*([^{}]+?)\s*\}');
  static final RegExp _pairedQuotesRe = RegExp(r'"\s*([^"\n]+?)\s*"');
  static final RegExp _arabicAsciiCommaRe = RegExp(
    r'([\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF﴾»\]\)\d]),(?=\s|$|[\u0600-\u06FF﴿«\[])',
  );
  static final RegExp _excessBlankLinesRe = RegExp(r'\n{3,}');
  static final RegExp _richTokenRe = RegExp(r'(﴿[^﴾]+﴾|«[^»]+»)');

  /// Returns display-cleaned Arabic Tafsir text without altering meaning.
  static String formatForDisplay(String raw) {
    if (raw.isEmpty) return raw;
    var text = raw.replaceAll('\r\n', '\n');
    // 1. Unescape legacy SQL/PHP double-escaped quotes (`\"` -> `"`).
    if (text.contains(r'\"')) {
      text = text.replaceAll(r'\"', '"');
    }
    // 2. Convert curly-brace Quranic quotes `{ ... }` -> `﴿...﴾`.
    if (text.contains('{')) {
      text = text.replaceAllMapped(
        _curlyVerseRe,
        (m) => '﴿${m.group(1)!.trim()}﴾',
      );
    }
    // 3. Convert paired straight quotes `"..."` -> Arabic guillemets `«...»`.
    if (text.contains('"')) {
      text = text.replaceAllMapped(
        _pairedQuotesRe,
        (m) => '«${m.group(1)!.trim()}»',
      );
    }
    // 4. Replace ASCII commas in Arabic prose with proper Arabic commas `،`.
    if (text.contains(',')) {
      text = text.replaceAllMapped(_arabicAsciiCommaRe, (m) => '${m.group(1)}،');
    }
    return text.replaceAll(_excessBlankLinesRe, '\n\n').trim();
  }

  /// Builds a styled [TextSpan] highlighting Quranic verses `﴿...﴾` and
  /// quoted sayings `«...»` cleanly inside Tafsir cards.
  static TextSpan buildRichSpan(
    String raw, {
    required bool isDark,
    required Color accentColor,
    TextStyle? baseStyle,
  }) {
    final cleaned = formatForDisplay(raw);
    final bodyStyle = baseStyle ??
        TextStyle(
          fontSize: 16.5,
          height: 1.92,
          color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
        );
    final ayahStyle = QuranTextStyles.tajweedHafsStyle(
      fontSize: 18.0,
      height: 1.92,
      color: isDark ? AppColors.darkGold : AppColors.primary,
    ).copyWith(fontWeight: FontWeight.w600);
    final quoteStyle = bodyStyle.copyWith(
      fontWeight: FontWeight.w600,
      color: isDark
          ? AppColors.darkGold.withValues(alpha: 0.92)
          : accentColor.withValues(alpha: 0.92),
    );

    final spans = <InlineSpan>[];
    int cursor = 0;
    for (final match in _richTokenRe.allMatches(cleaned)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: cleaned.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('﴿')) {
        spans.add(TextSpan(text: token, style: ayahStyle));
      } else {
        spans.add(TextSpan(text: token, style: quoteStyle));
      }
      cursor = match.end;
    }
    if (cursor < cleaned.length) {
      spans.add(TextSpan(text: cleaned.substring(cursor)));
    }
    if (spans.isEmpty) {
      return TextSpan(text: cleaned, style: bodyStyle);
    }
    return TextSpan(style: bodyStyle, children: spans);
  }
}
