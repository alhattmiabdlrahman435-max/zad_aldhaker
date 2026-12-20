import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/recitation_tracking_snapshot.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_tilawa_session_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';

Map<String, Object?> _cand(int surah, int ayah, int word, double confidence) =>
    {
      'word': {'surah': surah, 'ayah': ayah, 'word': word},
      'span': {
        'start': {'surah': surah, 'ayah': ayah, 'word': word},
        'end': {'surah': surah, 'ayah': ayah, 'word': word},
      },
      'confidence': confidence,
      'cost': 0.5,
      'per': 0.05,
    };

PositionEvent _pos({
  required String state,
  int? surah,
  int? ayah,
  int? word,
  double confidence = 0.90,
  int timeMs = 2000,
}) {
  final observed = (surah != null && ayah != null && word != null)
      ? [_cand(surah, ayah, word, confidence)]
      : <Map<String, Object?>>[];
  final raw = jsonEncode({
    'type': 'position',
    'timeMs': timeMs,
    'referenceVersion': 'ref-v3',
    'state': state,
    'observed': observed,
    'hypotheses': <Object?>[],
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

CheckerEvent _chk({
  required String id,
  required int surah,
  required int ayah,
  required int word,
  String state = 'confirmed',
  String errorClass = 'wrong_word',
  double confidence = 0.88,
  int timeMs = 2100,
  bool due = false,
}) {
  final raw = jsonEncode({
    'type': 'checker',
    'id': id,
    'timeMs': timeMs,
    'state': state,
    'errorClass': errorClass,
    'location': {'surah': surah, 'ayah': ayah, 'word': word},
    'confidence': confidence,
    if (due) 'due': true,
  });
  return TilawaEvent.parse(raw) as CheckerEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranReviewController review;
  late QuranTilawaSessionHandler handler;
  late List<QuranRecitationMistake> mistakeHistorySink;

  setUp(() {
    mistakeHistorySink = [];
    review = QuranReviewController();
    pageState = QuranVoicePageState(notify: () {});
    pageState.loadPageContext(3); // Page 3 = Al-Baqarah 2:6..16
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
    pageState.onMistake = (mistake) {
      review.reportMistake(
        mistake,
        rollBackProgress: pageState.strictHoldOnMistake,
      );
      mistakeHistorySink.add(mistake);
    };
    pageState.onMistakeResolved = (s, a, w) {
      review.clearMistakeAt(s, a, w, notify: false);
    };
    handler = QuranTilawaSessionHandler(state: pageState);
    handler.metrics.diagnostics.setEnabled(true);
  });

  tearDown(() {
    review.dispose();
    pageState.dispose();
  });

  test('1. CheckerEvent from old sessionGeneration is rejected as Stale Session', () {
    final oldGen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 2),
      sessionGen: oldGen,
      seqId: 0,
    );

    // Start a new session generation
    pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.acquiring,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);

    handler.handleCheckerEvent(
      _chk(id: 'stale_1', surah: 2, ayah: 6, word: 3),
      sessionGen: oldGen,
    );

    expect(handler.metrics.diagnostics.lastRejectionReason, 'Stale Session');
    expect(review.sessionMistakesCount, 0);
    expect(mistakeHistorySink, isEmpty);
  });

  test('2. CheckerEvent from different surah than active passage is rejected as Passage Mismatch', () {
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 2),
      sessionGen: gen,
      seqId: 0,
    );

    handler.handleCheckerEvent(
      _chk(id: 'wrong_surah', surah: 69, ayah: 1, word: 1),
      sessionGen: gen,
    );

    expect(handler.metrics.diagnostics.lastRejectionReason, 'Passage Mismatch');
    expect(review.sessionMistakesCount, 0);
    expect(mistakeHistorySink, isEmpty);
  });

  test('3. CheckerEvent in active passage with valid tracking context is accepted into ReviewController', () {
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 2),
      sessionGen: gen,
      seqId: 0,
    );

    handler.handleCheckerEvent(
      _chk(id: 'valid_1', surah: 2, ayah: 6, word: 3),
      sessionGen: gen,
    );

    expect(review.sessionMistakesCount, 1);
    expect(review.getMistakeAt(2, 6, 2), isNotNull);
    expect(mistakeHistorySink.length, 1);
    expect(mistakeHistorySink.first.surah, 2);
    expect(mistakeHistorySink.first.ayah, 6);
  });

  test('4. CheckerEvent during acquiring WITHOUT trusted context is rejected', () {
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.acquiring,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    // Cold acquiring, no PositionEvent yet, event is off-cursor (ayah 2:7 while cursor is 2:6)
    handler.handleCheckerEvent(
      _chk(id: 'acq_untrusted', surah: 2, ayah: 7, word: 2, confidence: 0.90),
      sessionGen: gen,
    );

    expect(
      handler.metrics.diagnostics.lastRejectionReason,
      'Invalid Tracking Context',
    );
    expect(review.sessionMistakesCount, 0);
    expect(mistakeHistorySink, isEmpty);
  });

  test('5. CheckerEvent during acquiring WITH valid declared-passage onset or prior confirmed position is accepted', () {
    // 5a: Declared passage onset right at cursor ayah (2:6) with confirmed error >= 0.60
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.acquiring,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handleCheckerEvent(
      _chk(id: 'acq_onset', surah: 2, ayah: 6, word: 1, confidence: 0.85),
      sessionGen: gen,
    );
    expect(review.sessionMistakesCount, 1);
    expect(mistakeHistorySink.length, 1);

    // 5b: Confirmed tracking in 2:6, then brief dip to acquiring -> CheckerEvent on 2:7 w1 still accepted
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 5, timeMs: 3000),
      sessionGen: gen,
      seqId: 0,
    );
    handler.handlePositionEvent(
      _pos(state: 'acquiring', surah: 2, ayah: 6, word: 6, confidence: 0.55, timeMs: 3200),
      sessionGen: gen,
      seqId: 1,
    );
    handler.handleCheckerEvent(
      _chk(id: 'acq_after_lock', surah: 2, ayah: 7, word: 1, timeMs: 3300),
      sessionGen: gen,
    );
    expect(review.sessionMistakesCount, 2);
    expect(mistakeHistorySink.length, 2);
  });

  test('6 & 8. CheckerEvent after lost is rejected while preserving earlier valid mistake', () {
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 3, timeMs: 2000),
      sessionGen: gen,
      seqId: 0,
    );
    // Valid mistake before lost
    handler.handleCheckerEvent(
      _chk(id: 'before_lost', surah: 2, ayah: 6, word: 4, timeMs: 2100),
      sessionGen: gen,
    );
    expect(review.sessionMistakesCount, 1);
    expect(review.getMistakeAt(2, 6, 3), isNotNull);

    // Tracker enters lost state
    handler.handlePositionEvent(
      _pos(state: 'lost', timeMs: 2500),
      sessionGen: gen,
      seqId: 1,
    );

    // New CheckerEvent while lost -> rejected
    handler.handleCheckerEvent(
      _chk(id: 'during_lost', surah: 2, ayah: 6, word: 5, timeMs: 2600),
      sessionGen: gen,
    );

    expect(
      handler.metrics.diagnostics.lastRejectionReason,
      'Invalid Tracking Context',
    );
    // Earlier valid mistake MUST be preserved; no new mistake added
    expect(review.sessionMistakesCount, 1);
    expect(review.getMistakeAt(2, 6, 3), isNotNull);
    expect(review.getMistakeAt(2, 6, 4), isNull);
    expect(mistakeHistorySink.length, 1);
  });

  test('7. CheckerEvent arriving after session invalidation is rejected as Stale Session', () {
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 2),
      sessionGen: gen,
      seqId: 0,
    );

    pageState.invalidateSessionGeneration();

    // Even if called with current generation or old generation after invalidation
    handler.handleCheckerEvent(
      _chk(id: 'after_inv_1', surah: 2, ayah: 6, word: 3),
      sessionGen: gen,
    );
    handler.handleCheckerEvent(
      _chk(id: 'after_inv_2', surah: 2, ayah: 6, word: 3),
    );

    expect(handler.metrics.diagnostics.lastRejectionReason, 'Stale Session');
    expect(review.sessionMistakesCount, 0);
    expect(mistakeHistorySink, isEmpty);
  });

  test('9. Rejected CheckerEvent does NOT alter Memorization Progress or Mistake History', () {
    pageState.strictHoldOnMistake = true;
    final gen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 4),
      sessionGen: gen,
      seqId: 0,
    );
    expect(review.revealedWordCount(2, 6), 4);

    // Send rejected Passage Mismatch event (strictHoldOnMistake would roll back if accepted)
    handler.handleCheckerEvent(
      _chk(id: 'rej_progress', surah: 69, ayah: 1, word: 1),
      sessionGen: gen,
    );

    expect(review.revealedWordCount(2, 6), 4);
    expect(review.currentMistake, isNull);
    expect(review.sessionMistakesCount, 0);
    expect(mistakeHistorySink, isEmpty);
  });

  test('10. Field incident simulation: Al-Haqqah (69:x) and 68:52 CheckerEvents never pollute Al-Baqarah session', () {
    // User is on Page 3 (Al-Baqarah 2:6..16)
    final baqarahGen = pageState.beginNewSessionGeneration(
      state: RecitationTrackingState.tracking,
    );
    pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 7, word: 4, timeMs: 1000),
      sessionGen: baqarahGen,
      seqId: 0,
    );
    expect(review.revealedWordCount(2, 7), 4);

    // Stray low-confidence jump to 69:34 is blocked by RC-1
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 69, ayah: 34, word: 1, confidence: 0.22, timeMs: 1200),
      sessionGen: baqarahGen,
      seqId: 1,
    );
    expect(pageState.currentPage, 3);

    // Stray CheckerEvents from 69:1, 69:2, and 68:52 (current & prior gen)
    handler.handleCheckerEvent(
      _chk(id: 'f1', surah: 69, ayah: 1, word: 1, confidence: 0.90, timeMs: 1300),
      sessionGen: baqarahGen,
    );
    handler.handleCheckerEvent(
      _chk(id: 'f2', surah: 69, ayah: 2, word: 1, confidence: 0.92, timeMs: 1350),
      sessionGen: baqarahGen,
    );
    handler.handleCheckerEvent(
      _chk(id: 'f3', surah: 68, ayah: 52, word: 2, confidence: 0.91, timeMs: 1400),
      sessionGen: baqarahGen,
    );
    handler.handleCheckerEvent(
      _chk(id: 'f4', surah: 68, ayah: 52, word: 5, confidence: 0.91, timeMs: 1450),
      sessionGen: baqarahGen - 1,
    );

    expect(pageState.currentPage, 3);
    expect(review.sessionMistakesCount, 0);
    expect(review.currentMistake, isNull);
    expect(review.revealedWordCount(2, 7), 4);
    expect(mistakeHistorySink, isEmpty);
  });
}
