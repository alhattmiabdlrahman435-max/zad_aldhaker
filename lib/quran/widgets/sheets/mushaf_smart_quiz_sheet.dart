import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getPageData;
import '../../../theme/app_colors.dart';
import '../../models/quran_surah_metadata.dart';
import '../../services/quran_hifz_analytics_store.dart';
import '../../services/quran_review_controller.dart';
import '../../services/quran_riwayah_mushaf_store.dart';
import '../../services/quran_smart_quiz_generator.dart';
import '../../services/quran_storage_service.dart';
import '../sanaa_mushaf_chrome.dart' show toArabicIndicDigits;

/// Interactive Smart Review Quiz (`الاختبار الذكي`) supporting current page,
/// error/SRS priority spots, and Mutashabihat without spoiling the answer
/// before the user's attempt.
Future<void> showMushafSmartQuizSheet({
  required BuildContext context,
  required int currentPage,
  SmartQuizScope initialScope = SmartQuizScope.currentPage,
  required void Function(int surah, int ayah, int page) onJumpToLocation,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SmartQuizSheetBody(
      currentPage: currentPage,
      initialScope: initialScope,
      onJumpToLocation: onJumpToLocation,
    ),
  );
}

class _SmartQuizSheetBody extends StatefulWidget {
  final int currentPage;
  final SmartQuizScope initialScope;
  final void Function(int surah, int ayah, int page) onJumpToLocation;

  const _SmartQuizSheetBody({
    required this.currentPage,
    required this.initialScope,
    required this.onJumpToLocation,
  });

  @override
  State<_SmartQuizSheetBody> createState() => _SmartQuizSheetBodyState();
}

class _SmartQuizSheetBodyState extends State<_SmartQuizSheetBody> {
  late SmartQuizScope _scope;
  List<SmartQuizQuestion> _questions = const [];
  bool _loading = true;
  int _index = 0;
  int? _selectedChoice;
  bool _selfRecallRevealed = false;
  int _correctCount = 0;
  int _mistakesCount = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
    _loadQuestions();
  }

  int get _activeRiwayahId =>
      QuranRiwayahMushafStore.instance.activeMeta?.mushafId ?? 0;

  Future<void> _loadQuestions() async {
    setState(() {
      _loading = true; _index = 0; _selectedChoice = null;
      _selfRecallRevealed = false; _correctCount = 0;
      _mistakesCount = 0; _finished = false;
    });
    final qs = await QuranSmartQuizGenerator.generate(
      scope: _scope,
      currentPage: widget.currentPage,
      riwayahId: _activeRiwayahId,
    );
    if (!mounted) return;
    setState(() { _questions = qs; _loading = false; });
  }

  Future<void> _recordQuizMistake(SmartQuizQuestion q, String spoken) async {
    await QuranHifzAnalyticsStore.instance.recordMistake(
      QuranRecitationMistake(
        surah: q.surah, ayah: q.ayah, wordIndex: 0,
        expectedText: q.hiddenContinuation, spokenText: spoken,
        errorTitle: 'خطأ في الاختبار الذكي',
      ),
      riwayahId: _activeRiwayahId,
      pageNumberOverride: q.pageNumber,
    );
  }

  bool get _hasAttempted => _selectedChoice != null || _selfRecallRevealed;

  Future<void> _submitChoice(int choiceIdx) async {
    if (_hasAttempted || _index >= _questions.length) return;
    final q = _questions[_index];
    final isCorrect = choiceIdx == q.correctChoiceIndex;
    setState(() {
      _selectedChoice = choiceIdx;
      if (isCorrect) { _correctCount++; } else { _mistakesCount++; }
    });
    await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
      cardType: 'ayah', pageNumber: q.pageNumber, surah: q.surah, ayah: q.ayah,
      riwayahId: _activeRiwayahId,
      accuracyPct: isCorrect ? 100 : 40, mistakesCount: isCorrect ? 0 : 1,
      explicitQuality: isCorrect ? 4 : 0,
    );
    if (!isCorrect) await _recordQuizMistake(q, q.choices[choiceIdx]);
  }

  Future<void> _gradeSelfRecall(bool knewIt) async {
    if (!_selfRecallRevealed || _index >= _questions.length) return;
    final q = _questions[_index];
    setState(() { if (knewIt) { _correctCount++; } else { _mistakesCount++; } });
    await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
      cardType: 'ayah', pageNumber: q.pageNumber, surah: q.surah, ayah: q.ayah,
      riwayahId: _activeRiwayahId,
      accuracyPct: knewIt ? 95 : 45, mistakesCount: knewIt ? 0 : 1,
      explicitQuality: knewIt ? 5 : 0,
    );
    if (!knewIt) await _recordQuizMistake(q, 'تسميع غيبي غير مكتمل');
    await _advance();
  }

  Future<void> _advance() async {
    if (_index + 1 < _questions.length) {
      setState(() { _index++; _selectedChoice = null; _selfRecallRevealed = false; });
      return;
    }

    final total = _questions.length;
    final pct = total == 0 ? 0 : ((_correctCount / total) * 100).round();
    if (_scope == SmartQuizScope.currentPage) {
      final pageData = getPageData(widget.currentPage);
      final totalOnPage = pageData.fold<int>(
        0, (s, e) => s + ((e['end'] as num).toInt() - (e['start'] as num).toInt() + 1),
      );
      await QuranStorageService.recordPageMasterySession(
        pageNumber: widget.currentPage,
        revealedAyahs: ((pct / 100) * totalOnPage).round().clamp(0, totalOnPage),
        totalAyahs: totalOnPage,
        mistakesCount: _mistakesCount,
        riwayahId: _activeRiwayahId,
      );
      final firstSeg = pageData.isNotEmpty ? pageData.first : null;
      await QuranHifzAnalyticsStore.instance.recordReviewOutcome(
        cardType: 'page', pageNumber: widget.currentPage,
        surah: firstSeg != null ? (firstSeg['surah'] as num).toInt() : 1,
        ayah: firstSeg != null ? (firstSeg['start'] as num).toInt() : 1,
        riwayahId: _activeRiwayahId, accuracyPct: pct, mistakesCount: _mistakesCount,
      );
    }
    if (!mounted) return;
    setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.background;
    final cardBg = isDark ? const Color(0xFF212E29) : Colors.white;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.sparkles, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'الاختبار الذكي للحفظ',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  _scopeChip(SmartQuizScope.currentPage, 'الصفحة الحالية'),
                  const SizedBox(width: 8),
                  _scopeChip(SmartQuizScope.errorAndDuePriority, 'الأخطاء والمستحق'),
                  const SizedBox(width: 8),
                  _scopeChip(SmartQuizScope.mutashabihat, 'المتشابهات'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _questions.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'لا توجد أسئلة متاحة لهذا النطاق حالياً.\nجرّب صفحة أخرى أو اختر "الصفحة الحالية".',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : _finished
                          ? _buildSummary(cardBg)
                          : _buildQuestionView(cardBg),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scopeChip(SmartQuizScope scope, String label) {
    final active = _scope == scope;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: active ? Colors.white : null,
        ),
      ),
      selected: active,
      selectedColor: AppColors.primary,
      onSelected: (_) {
        if (_scope == scope) return;
        _scope = scope;
        _loadQuestions();
      },
    );
  }

  Widget _buildQuestionView(Color cardBg) {
    final q = _questions[_index];
    final answered = _selectedChoice != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'سؤال ${toArabicIndicDigits(_index + 1)} / ${toArabicIndicDigits(_questions.length)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${q.sourceTag} • آية ${toArabicIndicDigits(q.ayah)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'أكمل الآية من حفظك:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _hasAttempted
                      ? q.fullAyahText
                      : '${q.promptSnippet}  ـــــــــــــ  ؟',
                  style: const TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: 20,
                    height: 1.8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!_selfRecallRevealed) ...[
            for (int i = 0; i < q.choices.length; i++) ...[
              _choiceTile(q, i, cardBg, answered),
              const SizedBox(height: 8),
            ],
            if (!answered)
              TextButton.icon(
                onPressed: () => setState(() => _selfRecallRevealed = true),
                icon: const Icon(CupertinoIcons.eye, size: 17),
                label: const Text('أتممت التسميع غيباً — اكشف الإجابة للتقييم'),
              ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: () => _gradeSelfRecall(true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('أصبت (تثبيت)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
                    onPressed: () => _gradeSelfRecall(false),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('أخطأت (إعادة قريبة)'),
                  ),
                ),
              ],
            ),
          ],
          if (answered) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _advance,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(
                _index + 1 < _questions.length
                    ? 'السؤال التالي'
                    : 'عرض النتيجة وتحديث خريطة الإتقان',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _choiceTile(
    SmartQuizQuestion q,
    int i,
    Color cardBg,
    bool answered,
  ) {
    final isSelected = _selectedChoice == i;
    final isRight = i == q.correctChoiceIndex;
    Color borderColor = AppColors.accent.withValues(alpha: 0.25);
    Color fillColor = cardBg;
    if (answered) {
      if (isRight) {
        borderColor = AppColors.primary;
        fillColor = AppColors.primary.withValues(alpha: 0.12);
      } else if (isSelected) {
        borderColor = Colors.redAccent;
        fillColor = Colors.redAccent.withValues(alpha: 0.12);
      }
    }

    return InkWell(
      onTap: answered ? null : () => _submitChoice(i),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: answered && isRight ? 1.6 : 1),
        ),
        child: Text(
          q.choices[i],
          style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 17, height: 1.65),
        ),
      ),
    );
  }

  Widget _buildSummary(Color cardBg) {
    final total = _questions.length;
    final pct = total == 0 ? 0 : ((_correctCount / total) * 100).round();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Text(
                  '${toArabicIndicDigits(pct)}%',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'أصبت في ${toArabicIndicDigits(_correctCount)} من ${toArabicIndicDigits(total)} أسئلة • تم تحديث جدول التكرار المتباعد وخريطة الإتقان',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                  onPressed: _loadQuestions,
                  icon: const Icon(CupertinoIcons.refresh, size: 17),
                  label: const Text('اختبار جديد'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    final q = _questions.first;
                    Navigator.pop(context);
                    widget.onJumpToLocation(q.surah, q.ayah, q.pageNumber);
                  },
                  child: Text(
                    'الانتقال إلى ${QuranSurahMetadata.nameAr(_questions.first.surah)}',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
