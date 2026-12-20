import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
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
  List<Map<String, Object?>> extraHypotheses = const [],
}) {
  final observed = (surah != null && ayah != null && word != null)
      ? [_cand(surah, ayah, word, confidence)]
      : <Map<String, Object?>>[];
  final raw = jsonEncode({
    'type': 'position',
    'timeMs': 1000,
    'referenceVersion': 'ref-v3',
    'state': state,
    'observed': observed,
    'hypotheses': extraHypotheses,
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranTilawaSessionHandler handler;
  late List<(int surah, int ayah, int revealed, int total, bool last)> recited;
  late List<(int page, int surah, int ayah)> outsideJumps;
  late List<(int surah, int ayah, int word)> cursorMoves;

  setUp(() {
    recited = [];
    outsideJumps = [];
    cursorMoves = [];
    pageState = QuranVoicePageState(notify: () {});
    pageState.onWordRecited = (s, a, r, t, l) => recited.add((s, a, r, t, l));
    pageState.onLocationChangedOutsidePage =
        (p, s, a) => outsideJumps.add((p, s, a));
    pageState.onCursorMoved = (s, a, w) => cursorMoves.add((s, a, w));
    pageState.loadPageContext(3); // Page 3 = Al-Baqarah 2:6..16
    handler = QuranTilawaSessionHandler(state: pageState);
    handler.metrics.diagnostics.enabledNotifier.value = true;
  });

  tearDown(() {
    pageState.dispose();
  });

  test(
    'RC-1 field incident: locked 69:34 w1 conf=0.22 on Page 3 is rejected as Low Confidence',
    () {
      final initialGen = pageState.sessionGeneration;

      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 69, ayah: 34, word: 1, confidence: 0.22),
      );

      expect(handler.metrics.diagnostics.lastRejectionReason, 'Low Confidence');
      expect(pageState.currentPage, 3);
      expect(outsideJumps, isEmpty);
      expect(recited, isEmpty);
      expect(pageState.sessionGeneration, initialGen);
    },
  );

  test(
    'RC-1 boundary: locked outside-page jump with conf=0.71 is rejected',
    () {
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 69, ayah: 34, word: 1, confidence: 0.71),
      );

      expect(handler.metrics.diagnostics.lastRejectionReason, 'Low Confidence');
      expect(pageState.currentPage, 3);
      expect(outsideJumps, isEmpty);
    },
  );

  test(
    'RC-1 valid jump: outside-page jump with conf >= 0.72 is accepted',
    () {
      // Al-Baqarah 2:17 is on Page 4.
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 17, word: 1, confidence: 0.85),
      );

      expect(pageState.currentPage, 4);
      expect(outsideJumps, [(4, 2, 17)]);
      expect(recited, isNotEmpty);
      expect(recited.last.$1, 2);
      expect(recited.last.$2, 17);
      expect(recited.last.$3, 1);
    },
  );

  test(
    'RC-1 boundary: outside-page jump at exact 0.72 threshold is accepted',
    () {
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 17, word: 1, confidence: 0.72),
      );

      expect(pageState.currentPage, 4);
      expect(outsideJumps, [(4, 2, 17)]);
    },
  );

  test(
    'RC-1 within-page forward tracking remains allowed even at low locked confidence',
    () {
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 7, word: 1, confidence: 0.22),
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 7, word: 2, confidence: 0.15),
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 7, word: 3, confidence: 0.20),
      );

      expect(pageState.currentPage, 3);
      expect(outsideJumps, isEmpty);
      expect(recited.length, 3);
      expect(recited.last.$1, 2);
      expect(recited.last.$2, 7);
      expect(recited.last.$3, 3);
    },
  );

  test(
    'RC-1 within-page backward movement to previous word and ayah remains allowed',
    () {
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 7, word: 5, confidence: 0.85),
      );
      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 7, word: 2, confidence: 0.80),
      );
      expect(pageState.trackingSnapshotNotifier.value.surah, 2);
      expect(pageState.trackingSnapshotNotifier.value.ayah, 7);
      expect(pageState.trackingSnapshotNotifier.value.wordIndex, 1);

      handler.handlePositionEvent(
        _pos(state: 'locked', surah: 2, ayah: 6, word: 1, confidence: 0.80),
      );

      expect(pageState.currentPage, 3);
      expect(outsideJumps, isEmpty);
      expect(pageState.trackingSnapshotNotifier.value.surah, 2);
      expect(pageState.trackingSnapshotNotifier.value.ayah, 6);
      expect(pageState.trackingSnapshotNotifier.value.wordIndex, 0);
      expect(recited.last.$1, 2);
      expect(recited.last.$2, 6);
      expect(recited.last.$3, 1);
    },
  );

  test(
    'RC-1 lost state preserves existing behavior and stays on Page 3',
    () {
      handler.handlePositionEvent(_pos(state: 'lost'));

      expect(handler.metrics.diagnostics.lastRejectionReason, 'Invalid Position');
      expect(pageState.currentPage, 3);
      expect(outsideJumps, isEmpty);
      expect(recited, isEmpty);
    },
  );
}
