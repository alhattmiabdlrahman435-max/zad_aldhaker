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
  required int surah,
  required int ayah,
  required int word,
  double confidence = 0.90,
  List<Map<String, Object?>> extraHypotheses = const [],
}) {
  final raw = jsonEncode({
    'type': 'position',
    'timeMs': 1000,
    'referenceVersion': 'ref-v3',
    'state': state,
    'observed': [_cand(surah, ayah, word, confidence)],
    'hypotheses': extraHypotheses,
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranTilawaSessionHandler handler;
  late List<(int surah, int ayah, int revealed, int total, bool last)> recited;
  late List<(int page, int surah, int ayah)> outsideJumps;

  setUp(() {
    recited = [];
    outsideJumps = [];
    pageState = QuranVoicePageState(notify: () {});
    pageState.onWordRecited = (s, a, r, t, l) => recited.add((s, a, r, t, l));
    pageState.onLocationChangedOutsidePage =
        (p, s, a) => outsideJumps.add((p, s, a));
    pageState.loadPageContext(2); // Page 2 = Al-Baqarah 1..5
    handler = QuranTilawaSessionHandler(state: pageState);
  });

  test('1. Start from beginning of page (Al-Baqarah 2:1)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 1, word: 1),
    );
    expect(recited.last.$1, 2);
    expect(recited.last.$2, 1);
    expect(recited.last.$3, 1);
  });

  test('2. Start from middle of page (Al-Baqarah 2:3 directly)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 3, word: 1),
    );
    expect(recited.last.$1, 2);
    expect(recited.last.$2, 3);
    expect(pageState.cursorAyahIdx, 2);
  });

  test('3. Start from random ayah on page (Al-Baqarah 2:5)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 5, word: 1),
    );
    expect(recited.last.$1, 2);
    expect(recited.last.$2, 5);
  });

  test('4. Start from middle of an ayah (Al-Baqarah 2:4 word 5)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 4, word: 5),
    );
    expect(recited.last.$1, 2);
    expect(recited.last.$2, 4);
    expect(recited.last.$3, 5);
    expect(pageState.cursorWordIdx, 5);
  });

  test('5. Start from outside open page -> updates page & cursor (Al-Baqarah 2:255, page 42)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 255, word: 1),
    );
    expect(outsideJumps, [(42, 2, 255)]);
    expect(pageState.currentPage, 42);
    expect(recited.last.$1, 2);
    expect(recited.last.$2, 255);
  });

  test('6. Skip an ayah while reciting (2:2 -> 2:4)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 2, word: 2),
    );
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 4, word: 1),
    );
    expect(recited.last.$2, 4);
    expect(pageState.cursorAyahIdx, 3);
  });

  test('7. Repeat the same ayah (2:3 word 4 -> back to 2:3 word 1)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 3, word: 4),
    );
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 3, word: 1),
    );
    expect(recited.last.$2, 3);
    expect(recited.last.$3, 1);
  });

  test('8. Page-to-page transition (2:5 last ayah on page 2 -> 2:6 on page 3)', () {
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 5, word: 2),
    );
    handler.handlePositionEvent(
      _pos(state: 'locked', surah: 2, ayah: 6, word: 1),
    );
    expect(outsideJumps.last, (3, 2, 6));
    expect(pageState.currentPage, 3);
    expect(recited.last.$2, 6);
  });

  test('9. Ambiguous PositionEvent surfaces candidates without jumping', () {
    final beforePage = pageState.currentPage;
    handler.handlePositionEvent(
      _pos(
        state: 'ambiguous',
        surah: 2,
        ayah: 255,
        word: 1,
        confidence: 0.48,
        extraHypotheses: [_cand(3, 2, 1, 0.45)],
      ),
    );
    expect(pageState.currentPage, beforePage);
    expect(outsideJumps, isEmpty);
    expect(pageState.ambiguousCandidatesNotifier.value, [(2, 255), (3, 2)]);
    expect(pageState.transcriptNotifier.value, isNot(contains('تشابه')));
  });
}
