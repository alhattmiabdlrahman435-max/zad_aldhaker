import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import '../../../theme/app_colors.dart';
import '../../models/quran_linguistic_models.dart';
import '../../services/quran_audio_helpers.dart';
import '../../services/quran_linguistic_store.dart';
import '../../services/quran_tafsir_service.dart';
import '../sheets/mushaf_note_editor_sheet.dart';
import 'ayah_scholar_cards.dart';
import 'tajweed_guide_sheet.dart';
import 'word_card_header_bar.dart';
import 'word_linguistic_sections.dart';

/// Unified Word Card (بطاقة الكلمة) combining Word Audio, Word Note,
/// Meaning & Tajweed Rules, Arabic Morphology (الصرف + Root Search),
/// and Quranic I'rab (الإعراب) in one calm RTL contextual bottom sheet.
Future<void> showUnifiedWordCardSheet({
  required BuildContext context,
  required int surahNumber,
  required int ayahNumber,
  required int wordIndex,
  required String wordText,
  required VoidCallback onOpenFullAyahSheet,
  bool isTajweed = true,
  VoidCallback? onPlayAyah,
  void Function(int page, int surah, int ayah)? onJumpToAyah,
}) async {
  final displayWord = QuranWordTokenHelper.readableWordAt(
    surahNumber,
    ayahNumber,
    wordIndex,
    isTajweed: isTajweed,
    fallbackText: wordText,
  );

  int tajweedIdx = wordIndex;
  if (!isTajweed) {
    final uthmaniChunks =
        QuranWordTokenHelper.getReadableUthmaniWords(surahNumber, ayahNumber);
    final matchIdx = uthmaniChunks.indexOf(displayWord);
    if (matchIdx >= 0) tajweedIdx = matchIdx;
  }

  List<TajweedLetterRule> wordRules = const [];
  try {
    wordRules = getWordTajweedRules(
      surahNumber,
      ayahNumber,
      tajweedIdx,
      includeNaturalMadd: true,
      includeTafkhim: true,
    );
  } catch (_) {}

  final wordMeanings =
      QuranTafsirService.getTadabbur(surahNumber, ayahNumber)?.wordMeanings ??
          const <String>[];
  final linguisticFuture = QuranLinguisticStore.instance.getWordAnalysis(
    surah: surahNumber,
    ayah: ayahNumber,
    wordIndex0: wordIndex,
    isTajweed: isTajweed,
    displayWord: displayWord,
  );

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _UnifiedWordCardBody(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      wordIndex: wordIndex,
      displayWord: displayWord,
      isTajweed: isTajweed,
      wordRules: wordRules,
      wordMeanings: wordMeanings,
      linguisticFuture: linguisticFuture,
      onOpenFullAyahSheet: onOpenFullAyahSheet,
      onJumpToAyah: onJumpToAyah,
    ),
  );
}

class _UnifiedWordCardBody extends StatefulWidget {
  final int surahNumber;
  final int ayahNumber;
  final int wordIndex;
  final String displayWord;
  final bool isTajweed;
  final List<TajweedLetterRule> wordRules;
  final List<String> wordMeanings;
  final Future<WordLinguisticAnalysis?> linguisticFuture;
  final VoidCallback onOpenFullAyahSheet;
  final void Function(int page, int surah, int ayah)? onJumpToAyah;

  const _UnifiedWordCardBody({
    required this.surahNumber,
    required this.ayahNumber,
    required this.wordIndex,
    required this.displayWord,
    required this.isTajweed,
    required this.wordRules,
    required this.wordMeanings,
    required this.linguisticFuture,
    required this.onOpenFullAyahSheet,
    this.onJumpToAyah,
  });

  @override
  State<_UnifiedWordCardBody> createState() => _UnifiedWordCardBodyState();
}

class _UnifiedWordCardBodyState extends State<_UnifiedWordCardBody> {
  int _tab = 0; // 0: المعنى والتجويد, 1: الصرف, 2: الإعراب
  late int _activeWordIndex;
  late String _activeDisplayWord;
  late List<TajweedLetterRule> _activeRules;
  late Future<WordLinguisticAnalysis?> _activeLinguisticFuture;
  late final List<String> _ayahWords;

  @override
  void initState() {
    super.initState();
    _ayahWords = QuranWordTokenHelper.getReadableUthmaniWords(
      widget.surahNumber,
      widget.ayahNumber,
    );
    _activeWordIndex = widget.wordIndex;
    _activeDisplayWord = widget.displayWord;
    _activeRules = widget.wordRules;
    _activeLinguisticFuture = widget.linguisticFuture;
  }

  void _switchWord(int newIdx) {
    if (newIdx < 0 || newIdx >= _ayahWords.length || newIdx == _activeWordIndex) {
      return;
    }
    final word = _ayahWords[newIdx];
    List<TajweedLetterRule> rules = const [];
    try {
      rules = getWordTajweedRules(
        widget.surahNumber,
        widget.ayahNumber,
        newIdx,
        includeNaturalMadd: true,
        includeTafkhim: true,
      );
    } catch (_) {}
    setState(() {
      _activeWordIndex = newIdx;
      _activeDisplayWord = word;
      _activeRules = rules;
      _activeLinguisticFuture = QuranLinguisticStore.instance.getWordAnalysis(
        surah: widget.surahNumber,
        ayah: widget.ayahNumber,
        wordIndex0: newIdx,
        isTajweed: true,
        displayWord: word,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldAccent = isDark ? AppColors.darkGold : AppColors.accent;
    final primary = isDark ? AppColors.darkGold : AppColors.primary;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.80,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                WordCardHeaderBar(
                  surahNumber: widget.surahNumber,
                  ayahNumber: widget.ayahNumber,
                  activeWordIndex: _activeWordIndex,
                  totalWords: _ayahWords.length,
                  displayWord: _activeDisplayWord,
                  isDark: isDark,
                  primary: primary,
                  goldAccent: goldAccent,
                  onSwitchWord: _switchWord,
                  onOpenNoteEditor: () => showMushafNoteEditorSheet(
                    context: context,
                    surah: widget.surahNumber,
                    ayah: widget.ayahNumber,
                    wordIndex: _activeWordIndex,
                    wordLabel: _activeDisplayWord,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _PillTab(
                      label: 'المعنى والتجويد',
                      selected: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                    const SizedBox(width: 6),
                    _PillTab(
                      label: 'الصرف',
                      selected: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                    const SizedBox(width: 6),
                    _PillTab(
                      label: 'الإعراب',
                      selected: _tab == 2,
                      onTap: () => setState(() => _tab = 2),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: FutureBuilder<WordLinguisticAnalysis?>(
                      future: _activeLinguisticFuture,
                      builder: (ctx, snap) {
                        if (_tab == 0) {
                          return _buildMeaningAndTajweed(isDark, primary);
                        }
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CupertinoActivityIndicator()),
                          );
                        }
                        if (_tab == 1) {
                          return WordMorphologySection(
                            analysis: snap.data,
                            isDark: isDark,
                            primary: primary,
                            onJumpToAyah: widget.onJumpToAyah,
                          );
                        }
                        return WordIrabSection(
                          analysis: snap.data,
                          isDark: isDark,
                          primary: primary,
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primary,
                    side: BorderSide(color: primary.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onOpenFullAyahSheet();
                  },
                  icon: const Icon(CupertinoIcons.book_fill, size: 16),
                  label: const Text(
                    'فتح التفسير الكامل للآية',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMeaningAndTajweed(bool isDark, Color primary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WordGharibAndQiraatSection(
          surahNumber: widget.surahNumber,
          ayahNumber: widget.ayahNumber,
          displayWord: _activeDisplayWord,
          isDark: isDark,
          primary: primary,
          onJumpToAyah: widget.onJumpToAyah,
        ),
        if (_activeRules.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'لا توجد أحكام تجويدية خاصة بارزة في هذه الكلمة.',
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          )
        else ...[
          Text(
            'أحكام التجويد في الكلمة:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
          const SizedBox(height: 6),
          ..._activeRules.map(
            (lr) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TajweedRuleCard(rule: lr.rule, isDark: isDark),
            ),
          ),
        ],
        if (widget.wordMeanings.isNotEmpty) ...[
          const SizedBox(height: 6),
          ScholarCard(
            ctx: context,
            icon: CupertinoIcons.textformat_abc,
            title: 'معاني الكلمات في الآية',
            sourceLabel: 'القرآن تدبر وعمل',
            accentColor: primary,
            isDark: isDark,
            body: widget.wordMeanings.map((m) => '• $m').join('\n'),
          ),
        ],
      ],
    );
  }
}

class _PillTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PillTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: ChoiceChip(
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        label: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
