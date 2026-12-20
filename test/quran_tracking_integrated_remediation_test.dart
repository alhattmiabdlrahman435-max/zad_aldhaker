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
  int timeMs = 1000,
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
  double confidence = 0.90,
  int timeMs = 2000,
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
  late List<QuranRecitationMistake> mistakeHistory;

  setUp(() {
    mistakeHistory = [];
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
      mistakeHistory.add(mistake);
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

  test(
    'Phase B: Delayed confirmation on recently visited ayah preserves tajweed mistake WITHOUT rolling back current cursor/progress',
    () {
      pageState.strictHoldOnMistake = true;
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);

      // Recite end of 2:12 at t=10000ms, then immediately open 2:13 w1 at t=11200ms
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 12, word: 5, timeMs: 10000),
        sessionGen: gen,
        seqId: 0,
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 13, word: 1, timeMs: 11200),
        sessionGen: gen,
        seqId: 1,
      );
      expect(review.revealedWordCount(2, 13), 1);

      // Immediate next-word confirmation for tail of 2:12 (w5) arrives at t=11400ms
      handler.handleCheckerEvent(
        _chk(
          id: 'delayed_shadda',
          surah: 2,
          ayah: 12,
          word: 5,
          errorClass: 'missing_shadda',
          confidence: 0.96,
          timeMs: 11400,
        ),
        sessionGen: gen,
      );

      // Accepted into mistake history & red highlight on 2:12
      expect(mistakeHistory.length, 1);
      expect(mistakeHistory.first.isDelayedConfirmation, isTrue);
      expect(review.getMistakeAt(2, 12, 4), isNotNull);
      // MUST NOT roll back newer ayah 2:13 or lock current position!
      expect(review.revealedWordCount(2, 13), 1);
      expect(review.currentMistake, isNull);

      // Once user advances past opening words of 2:13 (w3), retroactive mistakes on 2:12 are REJECTED!
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 13, word: 3, timeMs: 12200),
        sessionGen: gen,
        seqId: 2,
      );
      expect(review.revealedWordCount(2, 13), 3);
      handler.handleCheckerEvent(
        _chk(
          id: 'retro_completed_ayah',
          surah: 2,
          ayah: 12,
          word: 2,
          errorClass: 'wrong_word',
          confidence: 0.95,
          timeMs: 12400,
        ),
        sessionGen: gen,
      );
      expect(handler.metrics.diagnostics.lastRejectionReason, 'Stale Position');
      expect(mistakeHistory.length, 1);
      expect(review.getMistakeAt(2, 12, 1), isNull);
    },
  );

  test(
    'Phase B: CheckerEvent from UNVISITED or STALE (>2 ayahs / >15s) verse is rejected and never reaches onMistake',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);

      // Start directly at 2:10 (2:6..2:9 were NEVER visited)
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 10, word: 3, timeMs: 5000),
        sessionGen: gen,
        seqId: 0,
      );

      // Unvisited 2:9 -> rejected as Unvisited Position
      handler.handleCheckerEvent(
        _chk(id: 'unvis_1', surah: 2, ayah: 9, word: 2, timeMs: 5100),
        sessionGen: gen,
      );
      expect(
        handler.metrics.diagnostics.lastRejectionReason,
        'Unvisited Position',
      );
      expect(mistakeHistory, isEmpty);

      // Advance to 2:14 (>2 ayahs ahead of 2:10, and >15s audio age)
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 14, word: 2, timeMs: 25000),
        sessionGen: gen,
        seqId: 1,
      );
      handler.handleCheckerEvent(
        _chk(id: 'stale_1', surah: 2, ayah: 10, word: 2, timeMs: 25100),
        sessionGen: gen,
      );
      expect(
        handler.metrics.diagnostics.lastRejectionReason,
        'Stale Position',
      );
      expect(mistakeHistory, isEmpty);
    },
  );

  test(
    'Phase C: Performance metrics separate interEventDeltaUs from dartHandleUs and never claim recog/e2e',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 6, word: 1, timeMs: 1000),
        sessionGen: gen,
        seqId: 0,
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 6, word: 2, timeMs: 1500),
        sessionGen: gen,
        seqId: 1,
      );

      final sample = handler.metrics.latest!;
      expect(sample.interEventDeltaUs, greaterThanOrEqualTo(0));
      expect(sample.dartHandleUs, greaterThanOrEqualTo(0));
      expect(
        sample.dartHandleUs,
        greaterThanOrEqualTo(
          sample.resolveUs + sample.snapshotUs + sample.uiHandlerUs,
        ),
      );
      expect(sample.audioToDartLagUs, isNull);

      final exported = handler.metrics.diagnostics.exportLogText(
        latestLatency: sample,
      );
      expect(exported, contains('Latest Dart Metrics (us): delta='));
      expect(exported, contains('dart='));
      expect(exported, isNot(contains('recog=')));
      expect(exported, isNot(contains('e2e=')));
    },
  );

  test(
    'Phase D: Suspected working-state events are classified accurately and accepted vs rejected events are distinguishable',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);

      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 9, word: 6, timeMs: 3000),
        sessionGen: gen,
        seqId: 0,
      );

      // Working-state suspected event with high confidence (0.89)
      handler.handleCheckerEvent(
        _chk(
          id: 'susp_1',
          surah: 2,
          ayah: 9,
          word: 6,
          state: 'suspected',
          confidence: 0.89,
          timeMs: 3100,
        ),
        sessionGen: gen,
      );
      expect(
        handler.metrics.diagnostics.lastRejectionReason,
        'Working State (Suspected)',
      );
      expect(mistakeHistory, isEmpty);

      // Confirmed event -> CHK(ACCEPTED) logged
      handler.handleCheckerEvent(
        _chk(
          id: 'conf_1',
          surah: 2,
          ayah: 9,
          word: 6,
          state: 'confirmed',
          confidence: 0.89,
          timeMs: 3200,
        ),
        sessionGen: gen,
      );
      expect(mistakeHistory.length, 1);

      final categories =
          handler.metrics.diagnostics.entries.map((e) => e.category).toList();
      expect(categories, contains('POS(ACCEPTED)'));
      expect(categories, contains('REJ(Working State (Suspected))'));
      expect(categories, contains('CHK(ACCEPTED)'));
    },
  );

  test(
    'Phase E: Long pause (lost) + resumption + repeated verse + passage boundary stay clean',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      pageState.setActivePassage(surah: 2, fromAyah: 1, toAyah: 286);

      // Slow recitation (near-cursor acquiring) -> accepted
      handler.handlePositionEvent(
        _pos(
          state: 'acquiring',
          surah: 2,
          ayah: 6,
          word: 2,
          confidence: 0.45,
          timeMs: 2000,
        ),
        sessionGen: gen,
        seqId: 0,
      );
      expect(review.revealedWordCount(2, 6), 2);

      // Long pause -> lost; CheckerEvent during lost is rejected
      handler.handlePositionEvent(
        _pos(state: 'lost', timeMs: 6000),
        sessionGen: gen,
        seqId: 1,
      );
      handler.handleCheckerEvent(
        _chk(id: 'lost_chk', surah: 2, ayah: 6, word: 3, timeMs: 6100),
        sessionGen: gen,
      );
      expect(
        handler.metrics.diagnostics.lastRejectionReason,
        'Invalid Tracking Context',
      );

      // Resume & repeat 2:6 w1..w3
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 6, word: 1, timeMs: 7000),
        sessionGen: gen,
        seqId: 2,
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 6, word: 3, timeMs: 7500),
        sessionGen: gen,
        seqId: 3,
      );
      expect(review.revealedWordCount(2, 6), 3);

      // Passage boundary violation (Surah 3) -> Passage Mismatch
      handler.handleCheckerEvent(
        _chk(id: 'pass_err', surah: 3, ayah: 1, word: 1, timeMs: 7600),
        sessionGen: gen,
      );
      expect(
        handler.metrics.diagnostics.lastRejectionReason,
        'Passage Mismatch',
      );
      expect(mistakeHistory, isEmpty);
    },
  );

  test(
    'Phase E: Smooth ayah-to-ayah transition and backward ayah recovery under strict mistake hold',
    () {
      pageState.strictHoldOnMistake = true;
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      pageState.setActivePassage(surah: 2, fromAyah: 6, toAyah: 16);

      // Recite past half of 2:10 (word 9 of 12), then open 2:11 w1 at moderate conf=0.22
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 10, word: 9, confidence: 0.90, timeMs: 2000),
        sessionGen: gen,
        seqId: 0,
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 11, word: 1, confidence: 0.22, timeMs: 2600),
        sessionGen: gen,
        seqId: 1,
      );
      // 2:10 completed and tracking transitioned smoothly to 2:11 w1 on 1 hit
      expect(review.isAyahRevealed(2, 10), isTrue);
      expect(pageState.trackingSnapshotNotifier.value.ayah, 11);

      // Lock a strict mistake on 2:11 w3, then backtrack to previous ayah 2:10 -> MUST NOT freeze
      handler.handleCheckerEvent(
        _chk(id: 'lock_11', surah: 2, ayah: 11, word: 3, timeMs: 2700),
        sessionGen: gen,
      );
      expect(review.currentMistake, isNotNull);

      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 10, word: 1, confidence: 0.85, timeMs: 3200),
        sessionGen: gen,
        seqId: 2,
      );
      expect(pageState.trackingSnapshotNotifier.value.ayah, 10);
      // Forward jump past mistake (2:12) remains blocked while mistake is locked
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 12, word: 1, confidence: 0.90, timeMs: 3500),
        sessionGen: gen,
        seqId: 3,
      );
      expect(pageState.trackingSnapshotNotifier.value.ayah, 10);
    },
  );
}
