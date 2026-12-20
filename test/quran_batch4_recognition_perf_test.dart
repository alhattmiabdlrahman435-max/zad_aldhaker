import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/recitation_tracking_snapshot.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_tilawa_session_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';

PositionEvent _pos({
  required String state,
  required int surah,
  required int ayah,
  required int word,
  double confidence = 0.90,
  int timeMs = 1000,
}) {
  return TilawaEvent.parse(
    jsonEncode({
      'type': 'position',
      'timeMs': timeMs,
      'referenceVersion': 'ref-v3',
      'state': state,
      'observed': [
        {
          'word': {'surah': surah, 'ayah': ayah, 'word': word},
          'span': {
            'start': {'surah': surah, 'ayah': ayah, 'word': word},
            'end': {'surah': surah, 'ayah': ayah, 'word': word},
          },
          'confidence': confidence,
          'cost': 0.3,
          'per': 0.03,
        },
      ],
      'hypotheses': <Object>[],
    }),
  ) as PositionEvent;
}

CheckerEvent _uncertainWordErr(int surah, int ayah, int word, double conf) {
  return TilawaEvent.parse(
    jsonEncode({
      'type': 'checker',
      'id': 'u1',
      'timeMs': 1100,
      'referenceVersion': 'ref-v3',
      'state': 'uncertain',
      'due': false,
      'errorClass': 'wrong_word',
      'location': {'surah': surah, 'ayah': ayah, 'word': word},
      'expected': 'الْكِتَابُ',
      'observed': 'الْكِتَابِ',
      'confidence': conf,
    }),
  ) as CheckerEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranReviewController review;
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

  tearDown(() {
    review.dispose();
    pageState.dispose();
  });

  test('TRK-08: Fast reading word skips reveal cleanly without false uncertain mistakes', () {
    final mistakes = <QuranRecitationMistake>[];
    pageState.onMistake = mistakes.add;
    pageState.strictHoldOnMistake = false; // Fast Review mode
    final gen = pageState.beginNewSessionGeneration();

    handler.handlePositionEvent(_pos(state: 'locked', surah: 2, ayah: 2, word: 1), sessionGen: gen, seqId: 0);
    handler.handlePositionEvent(_pos(state: 'locked', surah: 2, ayah: 2, word: 4), sessionGen: gen, seqId: 1);
    handler.handlePositionEvent(_pos(state: 'locked', surah: 2, ayah: 2, word: 7), sessionGen: gen, seqId: 2);

    expect(review.isAyahRevealed(2, 2), isTrue);
    // Uncertain wrong_word during fast reading must NOT produce a false mistake in Fast Review
    handler.handleCheckerEvent(_uncertainWordErr(2, 2, 3, 0.48), sessionGen: gen);
    expect(mistakes, isEmpty);
  });

  test('TRK-09: Slow acquiring (<0.60) works near cursor but blocks distant false jumps', () {
    final gen = pageState.beginNewSessionGeneration();
    // Distant ayah 2:5 at low acquiring conf (0.42) while cursor is at 2:1 -> blocked as ambiguousHold
    handler.handlePositionEvent(
      _pos(state: 'acquiring', surah: 2, ayah: 5, word: 1, confidence: 0.42),
      sessionGen: gen,
      seqId: 0,
    );
    expect(pageState.trackingSnapshotNotifier.value.trackingState, RecitationTrackingState.ambiguousHold);
    expect(review.cursorAyah, isNot(5));

    // Adjacent ayah 2:2 at 0.42 -> accepted immediately for slow reading
    handler.handlePositionEvent(
      _pos(state: 'acquiring', surah: 2, ayah: 2, word: 1, confidence: 0.42),
      sessionGen: gen,
      seqId: 1,
    );
    expect(review.cursorAyah, 2);
    expect(review.cursorWordIndex, 1);
  });

  test('TRK-10 & 7-stage metrics: Adjacent jump succeeds on 1 hit and metrics record all stages', () {
    final gen = pageState.beginNewSessionGeneration();
    handler.handlePositionEvent(_pos(state: 'locked', surah: 2, ayah: 1, word: 1, timeMs: 500), sessionGen: gen, seqId: 0);
    handler.handlePositionEvent(_pos(state: 'acquiring', surah: 2, ayah: 2, word: 1, confidence: 0.48, timeMs: 820), sessionGen: gen, seqId: 1);

    expect(review.cursorAyah, 2);
    final sample = handler.metrics.latest;
    expect(sample, isNotNull);
    expect(sample!.sessionGeneration, gen);
    expect(sample.sequenceId, 1);
    expect(sample.positionResolutionUs, greaterThanOrEqualTo(0));
    expect(sample.snapshotUpdateUs, greaterThanOrEqualTo(0));
    expect(sample.uiHighlightUs, greaterThanOrEqualTo(0));
    expect(sample.endToEndUs, greaterThanOrEqualTo(0));
  });
}
