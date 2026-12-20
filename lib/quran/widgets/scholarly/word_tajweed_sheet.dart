import 'package:flutter/material.dart';
import 'unified_word_card_sheet.dart';

/// Delegates to [showUnifiedWordCardSheet] so all existing callers seamlessly
/// present the Phase 3 Unified Word Card (Meaning & Tajweed, Morphology, I'rab,
/// Word Audio, and Word Note).
Future<void> showWordTajweedSheet({
  required BuildContext context,
  required int surahNumber,
  required int ayahNumber,
  required int wordIndex,
  required String wordText,
  required VoidCallback onOpenFullAyahSheet,
  bool isTajweed = true,
  VoidCallback? onPlayAyah,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
}) {
  return showUnifiedWordCardSheet(
    context: context,
    surahNumber: surahNumber,
    ayahNumber: ayahNumber,
    wordIndex: wordIndex,
    wordText: wordText,
    onOpenFullAyahSheet: onOpenFullAyahSheet,
    isTajweed: isTajweed,
    onPlayAyah: onPlayAyah,
    onJumpToAyah: onJumpToAyah,
  );
}
