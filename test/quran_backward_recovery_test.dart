import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_tilawa_session_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';

PositionEvent _posEvt(int surah, int ayah, int word, {String state = 'locked'}) {
  final raw = jsonEncode({
    'type': 'position',
    'timeMs': 1500,
    'referenceVersion': 'ref-v3',
    'state': state,
    'observed': [
      {
        'word': {'surah': surah, 'ayah': ayah, 'word': word},
        'span': {
          'start': {'surah': surah, 'ayah': ayah, 'word': word},
          'end': {'surah': surah, 'ayah': ayah, 'word': word},
        },
        'confidence': 0.90,
        'cost': 0.3,
        'per': 0.03,
      },
    ],
    'hypotheses': <Object>[],
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

void main() {
  late QuranReviewController review;
  late QuranVoicePageState pageState;
  late QuranTilawaSessionHandler handler;

  setUp(() {
    review = QuranReviewController();
    pageState = QuranVoicePageState(notify: () {});
    pageState.loadPageContext(2); // Al-Baqarah 1..5
    pageState.onWordRecited = (s, a, r, t, l) {
      review.revealWordsProgress(
        s,
        a,
        revealedWordsCount: r,
        totalWordsInAyah: t,
        alsoRevealPrecedingOnPage: false,
        bypassMistakeHold: !pageState.strictHoldOnMistake,
      );
    };
    handler = QuranTilawaSessionHandler(state: pageState);
  });

  tearDown(() => review.dispose());

  test('TRK-03/04: Backward word/ayah & repeat preserve memorization progress and update live cursor', () {
    // Recite 2:2 words 1..5
    handler.handlePositionEvent(_posEvt(2, 2, 5));
    expect(review.revealedWordCount(2, 2), 5);
    expect(review.cursorWordIndex, 5);
    // Preceding ayah 2:1 was NOT auto-marked revealed
    expect(review.isAyahRevealed(2, 1), isFalse);

    // 1. Backtrack from word 5 to word 2 -> live cursor moves back, progress stays 5
    handler.handlePositionEvent(_posEvt(2, 2, 2));
    expect(review.cursorAyah, 2);
    expect(review.cursorWordIndex, 2);
    expect(review.revealedWordCount(2, 2), 5);

    // 2. Backtrack to start of ayah (word 1)
    handler.handlePositionEvent(_posEvt(2, 2, 1));
    expect(review.cursorWordIndex, 1);
    expect(review.revealedWordCount(2, 2), 5);

    // 3. Complete ayah 2:2, move to 2:3, then backtrack to previous ayah 2:2
    handler.handlePositionEvent(_posEvt(2, 2, 7));
    expect(review.isAyahRevealed(2, 2), isTrue);
    handler.handlePositionEvent(_posEvt(2, 3, 2));
    handler.handlePositionEvent(_posEvt(2, 2, 1));
    expect(review.cursorAyah, 2);
    expect(review.cursorWordIndex, 1);
    expect(review.isAyahRevealed(2, 2), isTrue);

    // 4 & 5. Repeat word / completed ayah -> live highlight updates on revealed ayah
    final highlights = review.buildWordHighlights(
      settings: const QuranReaderSettings(reviewMode: QuranReviewMode.revealWithUserVoice),
      paper: MushafPaperTheme.parchment,
      currentPage: 2,
      currentSurah: 2,
    );
    expect(highlights.any((h) => h.surah == 2 && h.verseNumber == 2 && h.wordIndex == 0), isTrue);
  });

  test('TRK-01/02: Strict mistake hold allows backward re-recitation without clearing mistake until rectified', () async {
    pageState.strictHoldOnMistake = true;
    final mistake = QuranRecitationMistake(
      surah: 2,
      ayah: 3,
      wordIndex: 3, // word 4 (1-based)
      expectedText: 'وَيُقِيمُونَ',
      spokenText: 'وَيُقِيمُوا',
      createdAt: DateTime.now().subtract(const Duration(seconds: 2)),
    );
    // Inject strict lock via CheckerEvent-equivalent path + controller
    review.reportMistake(mistake, rollBackProgress: true);
    expect(review.currentMistake, isNotNull);
    expect(review.sessionMistakesCount, 1);

    // Attempting to skip AFTER mistake (word 5) is blocked
    review.revealWordsProgress(2, 3, revealedWordsCount: 5, totalWordsInAyah: 8);
    expect(review.cursorWordIndex, 3);

    // Returning to start of ayah (word 1) or earlier ayah (2:2) is ALLOWED
    review.revealWordsProgress(2, 3, revealedWordsCount: 1, totalWordsInAyah: 8);
    expect(review.cursorAyah, 3);
    expect(review.cursorWordIndex, 1);
    // Mistake history & currentMistake MUST NOT be cleared just by going backward
    expect(review.currentMistake, isNotNull);
    expect(review.sessionMistakesCount, 1);
    expect(review.getMistakeAt(2, 3, 3), isNotNull);

    // Rectifying at mistaken word (word 4) clears lock & allows continuing to word 5
    review.revealWordsProgress(2, 3, revealedWordsCount: 4, totalWordsInAyah: 8);
    expect(review.currentMistake, isNull);
    expect(review.sessionMistakesCount, 1); // history preserved
    review.revealWordsProgress(2, 3, revealedWordsCount: 5, totalWordsInAyah: 8);
    expect(review.cursorWordIndex, 5);
  });
}
