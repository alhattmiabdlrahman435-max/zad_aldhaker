import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/recitation_tracking_snapshot.dart';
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
  required int surah,
  required int ayah,
  required int word,
  required double confidence,
  String state = 'locked',
  int timeMs = 1000,
}) {
  final raw = jsonEncode({
    'type': 'position',
    'timeMs': timeMs,
    'referenceVersion': 'ref-v3',
    'state': state,
    'observed': [_cand(surah, ayah, word, confidence)],
    'hypotheses': <Object?>[],
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranTilawaSessionHandler handler;
  late List<(int surah, int ayah, int revealed, int total, bool last)> recited;

  setUp(() {
    recited = [];
    pageState = QuranVoicePageState(notify: () {});
    pageState.onWordRecited = (s, a, r, t, l) => recited.add((s, a, r, t, l));
    pageState.loadPageContext(3); // Page 3 = Al-Baqarah 2:6..16
    handler = QuranTilawaSessionHandler(state: pageState);
    handler.metrics.diagnostics.setEnabled(true);
  });

  tearDown(() {
    pageState.dispose();
  });

  test(
    'RC-4.1 field incident: locked 0.00-0.06 DP drift on another ayah does NOT jump cursor or overwrite lastConfirmedPosition',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 15, word: 1, confidence: 0.85),
        sessionGen: gen,
        seqId: 0,
      );
      final confirmedBefore =
          pageState.trackingSnapshotNotifier.value.lastConfirmedPosition;
      expect(confirmedBefore, isNotNull);
      expect(confirmedBefore!.ayah, 15);
      expect(confirmedBefore.wordIndex, 0);

      // Simulate exact field DP-drift sequence on 2:13 w5..w9 (conf 0.06 -> 0.00)
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 13, word: 5, confidence: 0.06),
        sessionGen: gen,
        seqId: 1,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 13, word: 6, confidence: 0.03),
        sessionGen: gen,
        seqId: 2,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 13, word: 7, confidence: 0.00),
        sessionGen: gen,
        seqId: 3,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 13, word: 9, confidence: 0.00),
        sessionGen: gen,
        seqId: 4,
      );

      expect(handler.metrics.diagnostics.lastRejectionReason, 'Low Confidence');
      expect(pageState.trackingSnapshotNotifier.value.ayah, 15);
      expect(
        pageState.trackingSnapshotNotifier.value.lastConfirmedPosition,
        confirmedBefore,
      );
      expect(recited.length, 1);
    },
  );

  test(
    'RC-4.1: 1-hit low-confidence locked cross-ayah glitch (0.18) is blocked',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 12, word: 1, confidence: 0.80),
        sessionGen: gen,
        seqId: 0,
      );
      // 1-hit regression to 2:10 w12 (conf=0.18) -> held pending 2nd hit
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 10, word: 12, confidence: 0.18),
        sessionGen: gen,
        seqId: 1,
      );

      expect(pageState.trackingSnapshotNotifier.value.ayah, 12);
      expect(recited.length, 1);
    },
  );

  test(
    'RC-4.1: legitimate backward navigation to previous ayah succeeds (high conf 1-hit or 2 consecutive hits)',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 15, word: 2, confidence: 0.88),
        sessionGen: gen,
        seqId: 0,
      );

      // 1-hit clear backtrack to 2:13 w1 (conf=0.80)
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 13, word: 1, confidence: 0.80),
        sessionGen: gen,
        seqId: 1,
      );
      expect(pageState.trackingSnapshotNotifier.value.ayah, 13);
      expect(
        pageState.trackingSnapshotNotifier.value.lastConfirmedPosition?.ayah,
        13,
      );

      // 2-hit moderate-confidence backtrack to 2:11 w1..w2 (conf=0.20, 0.22)
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 11, word: 1, confidence: 0.20),
        sessionGen: gen,
        seqId: 2,
      );
      expect(pageState.trackingSnapshotNotifier.value.ayah, 13);
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 11, word: 2, confidence: 0.22),
        sessionGen: gen,
        seqId: 3,
      );
      expect(pageState.trackingSnapshotNotifier.value.ayah, 11);
      // lastConfirmedPosition stays at reliable 2:13 until conf >= 0.25
      expect(
        pageState.trackingSnapshotNotifier.value.lastConfirmedPosition?.ayah,
        13,
      );
    },
  );

  test(
    'RC-4.1: within-ayah progression stays smooth at 0.00-0.14 locked confidence while preserving lastConfirmedPosition',
    () {
      final gen = pageState.beginNewSessionGeneration(
        state: RecitationTrackingState.tracking,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 12, word: 3, confidence: 0.85),
        sessionGen: gen,
        seqId: 0,
      );
      final reliablePos =
          pageState.trackingSnapshotNotifier.value.lastConfirmedPosition;
      expect(reliablePos?.wordIndex, 2);

      // Continue same ayah 2:12 with low locked confidence (0.00 -> 0.12 -> 0.14)
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 12, word: 4, confidence: 0.00),
        sessionGen: gen,
        seqId: 1,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 12, word: 5, confidence: 0.12),
        sessionGen: gen,
        seqId: 2,
      );
      handler.handlePositionEvent(
        _pos(surah: 2, ayah: 12, word: 6, confidence: 0.14),
        sessionGen: gen,
        seqId: 3,
      );

      expect(pageState.trackingSnapshotNotifier.value.ayah, 12);
      expect(pageState.trackingSnapshotNotifier.value.wordIndex, 5);
      expect(recited.length, 4);
      expect(recited.last.$3, 6);
      // lastConfirmedPosition was NOT overwritten by 0.00-0.14 frames
      expect(
        pageState.trackingSnapshotNotifier.value.lastConfirmedPosition,
        reliablePos,
      );
    },
  );
}
