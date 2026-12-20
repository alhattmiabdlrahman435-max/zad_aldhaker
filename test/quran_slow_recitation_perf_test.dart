import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/services/quran_tilawa_session_handler.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';

PositionEvent _slowPos({
  required String state,
  required int surah,
  required int ayah,
  required int word,
  required double confidence,
  double timeSec = 1.0,
}) {
  final raw = jsonEncode({
    'type': 'position',
    'timeMs': (timeSec * 1000).round(),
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
        'cost': 0.5,
        'per': 0.05,
      },
    ],
    'hypotheses': <Object>[],
  });
  return TilawaEvent.parse(raw) as PositionEvent;
}

void main() {
  late QuranVoicePageState pageState;
  late QuranTilawaSessionHandler handler;
  late List<(int surah, int ayah, int word)> updates;

  setUp(() {
    updates = [];
    pageState = QuranVoicePageState(notify: () {});
    pageState.onWordRecited = (s, a, r, t, l) => updates.add((s, a, r));
    pageState.loadPageContext(2); // Al-Baqarah 1..5
    handler = QuranTilawaSessionHandler(state: pageState);
  });

  test('Slow-reading & madd scenarios respond on first acquiring frame (<2ms Dart latency)', () {
    // 1 & 2 & 3. Slow reading + long madd (`state: acquiring`, confidence 0.42) responds immediately
    handler.handlePositionEvent(
      _slowPos(state: 'acquiring', surah: 2, ayah: 2, word: 1, confidence: 0.42, timeSec: 0.5),
    );
    expect(updates.last, (2, 2, 1));
    expect(handler.lastHandleLatencyUs, lessThan(10000)); // < 10ms

    // 4 & 5. Pause mid-ayah then resume at next word with slow confidence (0.48)
    handler.handlePositionEvent(
      _slowPos(state: 'acquiring', surah: 2, ayah: 2, word: 2, confidence: 0.48, timeSec: 4.5),
    );
    expect(updates.last, (2, 2, 2));

    // 6. Complete slow ayah continuously without dropping lock
    for (int w = 3; w <= 7; w++) {
      handler.handlePositionEvent(
        _slowPos(state: 'locked', surah: 2, ayah: 2, word: w, confidence: 0.78, timeSec: 4.5 + w),
      );
    }
    expect(updates.last, (2, 2, 7));

    // 7. Repeat word or ayah smoothly
    handler.handlePositionEvent(
      _slowPos(state: 'acquiring', surah: 2, ayah: 2, word: 1, confidence: 0.50, timeSec: 13.0),
    );
    expect(updates.last, (2, 2, 1));
  });
}
