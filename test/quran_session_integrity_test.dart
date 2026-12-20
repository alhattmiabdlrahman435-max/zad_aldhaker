import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/recitation_tracking_snapshot.dart';
import 'package:zad_aldhaker/quran/services/quran_tilawa_session_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_recitation_service.dart';

PositionEvent _evt({
  required String state,
  required int surah,
  required int ayah,
  required int word,
  int timeMs = 1000,
  double confidence = 0.90,
}) {
  final raw = jsonEncode({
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
        'cost': 0.4,
        'per': 0.04,
      },
    ],
    'hypotheses': <Object>[],
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranTilawaSessionHandler handler;
  late List<(int surah, int ayah, int word)> recited;

  setUp(() {
    recited = [];
    pageState = QuranVoicePageState(notify: () {});
    pageState.onWordRecited = (s, a, r, t, l) => recited.add((s, a, r));
    pageState.loadPageContext(2);
    handler = QuranTilawaSessionHandler(state: pageState);
  });

  test('TRK-06: Events from previous sessionGeneration are ignored after restart/stop', () async {
    final gen1 = pageState.beginNewSessionGeneration();
    final seq0 = pageState.allocateSequenceId(gen1)!;
    handler.handlePositionEvent(
      _evt(state: 'locked', surah: 2, ayah: 2, word: 2),
      sessionGen: gen1,
      seqId: seq0,
    );
    expect(recited.last, (2, 2, 2));
    final countAfterValid = recited.length;
    expect(pageState.trackingSnapshotNotifier.value.sessionGeneration, gen1);
    expect(pageState.trackingSnapshotNotifier.value.trackingState, RecitationTrackingState.tracking);

    // Restart session -> gen2
    final gen2 = pageState.beginNewSessionGeneration();
    expect(gen2, greaterThan(gen1));

    // Late event from gen1 arrives -> MUST be dropped
    handler.handlePositionEvent(
      _evt(state: 'locked', surah: 2, ayah: 5, word: 3, timeMs: 99999),
      sessionGen: gen1,
      seqId: 1,
    );
    expect(recited.length, countAfterValid);
    expect(pageState.trackingSnapshotNotifier.value.sessionGeneration, gen2);

    // Stop session -> stopped state & further gen2 events rejected
    await handler.stopSessionOnly(nextState: RecitationTrackingState.stopped);
    expect(pageState.trackingSnapshotNotifier.value.trackingState, RecitationTrackingState.stopped);
    handler.handlePositionEvent(
      _evt(state: 'locked', surah: 2, ayah: 3, word: 1),
      sessionGen: gen2,
      seqId: 0,
    );
    expect(recited.length, countAfterValid);
  });

  test('TRK-14: Out-of-order and duplicate sequenceIds are rejected regardless of timestamp', () {
    final gen = pageState.beginNewSessionGeneration();
    final seq0 = pageState.allocateSequenceId(gen)!; // 0
    final seq1 = pageState.allocateSequenceId(gen)!; // 1

    // Newer seq1 arrives first
    handler.handlePositionEvent(
      _evt(state: 'locked', surah: 2, ayah: 2, word: 4, timeMs: 2000),
      sessionGen: gen,
      seqId: seq1,
    );
    expect(recited.last, (2, 2, 4));
    final countAfterValid = recited.length;
    expect(pageState.trackingSnapshotNotifier.value.sequenceId, seq1);

    // Older seq0 arrives late (even with larger timestamp) -> rejected
    handler.handlePositionEvent(
      _evt(state: 'locked', surah: 2, ayah: 2, word: 1, timeMs: 5000),
      sessionGen: gen,
      seqId: seq0,
    );
    expect(recited.length, countAfterValid);

    // Duplicate seq1 -> rejected
    handler.handlePositionEvent(
      _evt(state: 'locked', surah: 2, ayah: 2, word: 4, timeMs: 6000),
      sessionGen: gen,
      seqId: seq1,
    );
    expect(recited.length, countAfterValid);
  });

  test('Pause / Stop lifecycle updates trackingSnapshotNotifier cleanly', () async {
    final svc = QuranVoiceRecitationService.instance;
    await svc.pauseListening();
    expect(svc.trackingSnapshotNotifier.value.trackingState, RecitationTrackingState.paused);
    await svc.stopListening();
    expect(svc.trackingSnapshotNotifier.value.trackingState, RecitationTrackingState.stopped);
  });
}
