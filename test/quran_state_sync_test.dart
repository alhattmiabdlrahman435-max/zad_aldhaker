import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/recitation_tracking_snapshot.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_speech_fallback_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_tilawa_session_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';

PositionEvent _posEvt(int surah, int ayah, int word, {int timeMs = 1500}) {
  return TilawaEvent.parse(
    jsonEncode({
      'type': 'position',
      'timeMs': timeMs,
      'referenceVersion': 'ref-v3',
      'state': 'locked',
      'observed': [
        {
          'word': {'surah': surah, 'ayah': ayah, 'word': word},
          'span': {
            'start': {'surah': surah, 'ayah': ayah, 'word': word},
            'end': {'surah': surah, 'ayah': ayah, 'word': word},
          },
          'confidence': 0.92,
          'cost': 0.2,
          'per': 0.02,
        },
      ],
      'hypotheses': <Object>[],
    }),
  ) as PositionEvent;
}

CheckerEvent _chkEvt({
  required String id,
  required int surah,
  required int ayah,
  required int word,
  int timeMs = 1500,
  String state = 'confirmed',
  String errorClass = 'wrong_word',
}) {
  return TilawaEvent.parse(
    jsonEncode({
      'type': 'checker',
      'id': id,
      'timeMs': timeMs,
      'referenceVersion': 'ref-v3',
      'state': state,
      'due': true,
      'errorClass': errorClass,
      'location': {'surah': surah, 'ayah': ayah, 'word': word},
      'expected': 'وَيُقِيمُونَ',
      'observed': 'وَيُقِيمُوا',
      'confidence': 0.88,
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
    pageState.trackingSnapshotNotifier.addListener(() {
      review.syncFromTrackingSnapshot(pageState.trackingSnapshotNotifier.value);
    });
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

  test('TRK-05 / TRK-12: Unified snapshot syncs across pages, surah/page boundaries, and completion', () {
    final gen = pageState.beginNewSessionGeneration();
    // Complete last ayah on page 2 (2:5, 13 words) -> cursor stays at (2, 5), does NOT guess 2:6
    handler.handlePositionEvent(_posEvt(2, 5, 13), sessionGen: gen, seqId: 0);
    expect(pageState.trackingSnapshotNotifier.value.surah, 2);
    expect(pageState.trackingSnapshotNotifier.value.ayah, 5);
    expect(review.cursorSurah, 2);
    expect(review.cursorAyah, 5);

    // Cross-page jump to 2:255 (page 42) -> all indicators sync to page 42, 2:255
    handler.handlePositionEvent(_posEvt(2, 255, 1), sessionGen: gen, seqId: 1);
    final snap = pageState.trackingSnapshotNotifier.value;
    expect(snap.currentPage, 42);
    expect(snap.surah, 2);
    expect(snap.ayah, 255);
    expect(review.cursorSurah, 2);
    expect(review.cursorAyah, 255);

    // Cross-surah jump to Al-Imran 3:1 (page 50)
    handler.handlePositionEvent(_posEvt(3, 1, 1), sessionGen: gen, seqId: 2);
    expect(pageState.trackingSnapshotNotifier.value.currentPage, 50);
    expect(pageState.trackingSnapshotNotifier.value.surah, 3);
    expect(review.cursorSurah, 3);
    expect(review.cursorAyah, 1);
  });

  test('TRK-13: CheckerEvent before PositionEvent on opening of next ayah is accepted; stale error rejected', () {
    final mistakes = <QuranRecitationMistake>[];
    pageState.onMistake = mistakes.add;
    final gen = pageState.beginNewSessionGeneration();

    // Position is at 2:2 (cursorAyahIdx = 1); CheckerEvent arrives for 2:3 word 1 BEFORE PositionEvent
    handler.handlePositionEvent(_posEvt(2, 2, 7, timeMs: 3000), sessionGen: gen, seqId: 0);
    handler.handleCheckerEvent(
      _chkEvt(id: 'm1', surah: 2, ayah: 3, word: 1, timeMs: 3100),
      sessionGen: gen,
    );
    expect(mistakes.length, 1);
    expect(mistakes.first.ayah, 3);
    expect(mistakes.first.wordIndex, 0);

    // Stale CheckerEvent from earlier timeMs (< 3000 - 1500 = 1500) -> rejected
    handler.handleCheckerEvent(
      _chkEvt(id: 'm_old', surah: 2, ayah: 2, word: 2, timeMs: 1000),
      sessionGen: gen,
    );
    expect(mistakes.length, 1);
  });

  test('TRK-05: SpeechFallbackHandler updates RecitationTrackingSnapshot without diverging', () {
    final gen = pageState.beginNewSessionGeneration();
    final speech = QuranSpeechFallbackHandler(state: pageState);
    pageState.loadPageContext(1, startAyahIdx: 1); // Al-Fatiha ayah 2
    speech.processTranscriptForTest('الحمد لله رب العالمين', isFinal: true);
    expect(pageState.trackingSnapshotNotifier.value.sessionGeneration, gen);
    expect(pageState.trackingSnapshotNotifier.value.trackingState, RecitationTrackingState.tracking);
    expect(review.cursorSurah, 1);
    expect(review.cursorAyah, 2);
  });
}
