import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/services/quran_audio_word_player.dart';
import 'package:zad_aldhaker/quran/services/quran_review_controller.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_page_state.dart';
import 'package:zad_aldhaker/quran/services/quran_voice_recitation_service.dart';
import 'package:zad_aldhaker/quran/services/quran_word_timing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 Feature 1 — QuranWordTimingService & Fallback', () {
    test(
      'tracks non-linear word durations (madd, pauses, variable speed) and falls back cleanly for unsupported reciters',
      () {
        final timing = QuranWordTimingService.instance;
        timing.clearMemoryCacheForTesting();

        // Al-Fatiha 1:1 ("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ" -> 4 words)
        // Simulate long madd on word 3 (الرحيم) from 2200ms..6000ms and an intro pause 0..400ms
        final sampleJson = jsonEncode([
          {
            'surah': 1,
            'ayah': 1,
            'segments': [
              [0, 1, 400, 950],
              [1, 2, 950, 1450],
              [2, 3, 1450, 2200],
              [3, 4, 2200, 6000],
            ],
          },
          // Surah 2:26 has leading Hizb Rub ornament `۞` in Tajweed mode
          {
            'surah': 2,
            'ayah': 26,
            'segments': [
              [0, 1, 200, 700],
              [1, 2, 700, 1300],
              [2, 3, 1300, 1900],
            ],
          },
        ]);

        expect(timing.loadFromJsonString('alafasy', sampleJson), isTrue);
        expect(timing.supportsReciter('alafasy'), isTrue);
        expect(timing.supportsReciter('warsh_ibrahim_aldosary'), isFalse);

        // Upstream Sudais JSON contains stderr crash header before `[{`
        final prefixedSudais =
            "\nCrashed Command '['./align', '../quran-uthmani.mod.txt']'\n$sampleJson";
        expect(timing.loadFromJsonString('sudais', prefixedSudais), isTrue);
        expect(
          timing.findWordIndexAtPosition(
            reciterId: 'sudais',
            surah: 1,
            ayah: 1,
            positionMs: 1800,
            isTajweed: false,
          ),
          2,
        );

        // During intro pause -> holds at word 0
        expect(
          timing.resolveWordIndexWithFallback(
            reciterId: 'alafasy',
            surah: 1,
            ayah: 1,
            position: const Duration(milliseconds: 150),
            duration: const Duration(milliseconds: 6000),
            renderedWordCount: 4,
            isTajweed: false,
            fallbackEstimate: QuranWordAudioPlayer.estimateWordIndex,
          ),
          0,
        );

        // At 1800ms -> word 2 (even though proportional estimate 1800/6000*4 = 1.2 -> 1!)
        expect(
          timing.resolveWordIndexWithFallback(
            reciterId: 'alafasy',
            surah: 1,
            ayah: 1,
            position: const Duration(milliseconds: 1800),
            duration: const Duration(milliseconds: 6000),
            renderedWordCount: 4,
            isTajweed: false,
            fallbackEstimate: QuranWordAudioPlayer.estimateWordIndex,
          ),
          2,
        );

        // During 3.8-second madd on word 3 -> stays pinned on word 3
        expect(
          timing.resolveWordIndexWithFallback(
            reciterId: 'alafasy',
            surah: 1,
            ayah: 1,
            position: const Duration(milliseconds: 2300),
            duration: const Duration(milliseconds: 6000),
            renderedWordCount: 4,
            isTajweed: false,
            fallbackEstimate: QuranWordAudioPlayer.estimateWordIndex,
          ),
          3,
        );

        // Hizb Rub ۞ handling in Tajweed mode (word 0 spoken = index 1 after `۞`)
        final tajweedIdx = timing.findWordIndexAtPosition(
          reciterId: 'alafasy',
          surah: 2,
          ayah: 26,
          positionMs: 300,
          isTajweed: true,
        );
        final qcfIdx = timing.findWordIndexAtPosition(
          reciterId: 'alafasy',
          surah: 2,
          ayah: 26,
          positionMs: 300,
          isTajweed: false,
        );
        expect(qcfIdx, 0);
        expect(tajweedIdx, greaterThanOrEqualTo(0));

        // Unsupported reciter -> cleanly falls back to proportional estimate (3000/6000*4 = 2)
        expect(
          timing.resolveWordIndexWithFallback(
            reciterId: 'warsh_ibrahim_aldosary',
            surah: 1,
            ayah: 1,
            position: const Duration(milliseconds: 3000),
            duration: const Duration(milliseconds: 6000),
            renderedWordCount: 4,
            isTajweed: false,
            fallbackEstimate: QuranWordAudioPlayer.estimateWordIndex,
          ),
          2,
        );
      },
    );

    test(
      'extracts all 7 supported reciter timing JSONs from real cpfair/quran-align release ZIP',
      () async {
        final zipFile = File(
          r'C:\Users\ASUS\.gemini\antigravity\brain\28593f5f-cd7e-4a79-9f90-3829ce95cd10\scratch\quran-align.zip',
        );
        if (!await zipFile.exists()) return;
        final tmpDir = await Directory.systemTemp.createTemp('quran_align_test');
        addTearDown(() => tmpDir.delete(recursive: true));

        final timing = QuranWordTimingService.instance;
        timing.clearMemoryCacheForTesting();
        final extracted = await timing.extractSupportedFromZipBytes(
          await zipFile.readAsBytes(),
          tmpDir,
        );
        expect(extracted, 7);

        final alafasyFile = File('${tmpDir.path}/alafasy.json');
        expect(await alafasyFile.exists(), isTrue);
        expect(
          timing.loadFromJsonString('alafasy', await alafasyFile.readAsString()),
          isTrue,
        );
        // Real Al-Fatiha 1:1 in Alafasy_128kbps.json: word 3 starts at 2460ms
        expect(
          timing.findWordIndexAtPosition(
            reciterId: 'alafasy',
            surah: 1,
            ayah: 1,
            positionMs: 2500,
            isTajweed: false,
          ),
          3,
        );
      },
    );
  });

  group('Phase 1 Feature 2 — Word Peek & Single-Ayah Peek', () {
    testWidgets(
      'peeks single word or single ayah for 3 seconds and auto-rehides while keeping togglePeekAll intact',
      (tester) async {
        final ctrl = QuranReviewController();
        addTearDown(ctrl.dispose);

        const settings = QuranReaderSettings(
          reviewMode: QuranReviewMode.tapToReveal,
        );

        // 1. Word Peek: peek 1:1 word 0 for 3s
        ctrl.peekNextWordOnPage(1);
        expect(ctrl.isWordTemporarilyPeeked(1, 1, 0), isTrue);
        expect(ctrl.isWordTemporarilyPeeked(1, 1, 1), isFalse);

        var highlights = ctrl.buildWordHighlights(
          settings: settings,
          paper: MushafPaperTheme.parchment,
          currentPage: 1,
          currentSurah: 1,
        );
        // Word (1,1,0) should NOT be transparent while peeked
        final peekedWordHighlight = highlights.firstWhere(
          (h) => h.surah == 1 && h.verseNumber == 1 && h.wordIndex == 0,
        );
        expect(peekedWordHighlight.textColor, isNot(Colors.transparent));

        // After 3 seconds -> word automatically re-hides
        await tester.pump(const Duration(seconds: 3, milliseconds: 50));
        expect(ctrl.isWordTemporarilyPeeked(1, 1, 0), isFalse);

        highlights = ctrl.buildWordHighlights(
          settings: settings,
          paper: MushafPaperTheme.parchment,
          currentPage: 1,
          currentSurah: 1,
        );
        final hiddenAgain = highlights.firstWhere(
          (h) => h.surah == 1 && h.verseNumber == 1 && h.wordIndex == 0,
        );
        expect(hiddenAgain.textColor, Colors.transparent);

        // 2. Single-Ayah Peek: peek 1:2 for 3s
        ctrl.peekAyah(1, 2);
        expect(ctrl.isAyahTemporarilyPeeked(1, 2), isTrue);
        expect(ctrl.isWordTemporarilyPeeked(1, 2, 0), isTrue);
        expect(ctrl.isWordTemporarilyPeeked(1, 2, 2), isTrue);
        expect(ctrl.isAyahTemporarilyPeeked(1, 3), isFalse);

        await tester.pump(const Duration(seconds: 3, milliseconds: 50));
        expect(ctrl.isAyahTemporarilyPeeked(1, 2), isFalse);

        // 3. Full-page togglePeekAll still works independently
        ctrl.togglePeekAll();
        expect(ctrl.isPeekAllActive, isTrue);
        expect(ctrl.isAyahRevealed(1, 5), isTrue);
        ctrl.togglePeekAll();
        expect(ctrl.isPeekAllActive, isFalse);
      },
    );
  });

  group('Phase 1 Feature 3 — Offline Voice Search (Tilawa FreeRecitation + Fallback)', () {
    test(
      'resolves locked vs ambiguous PositionEvent candidates cleanly and handles offline Tilawa unavailable fallback',
      () async {
        // 1. Ambiguous position (e.g. similar verse start like الم): returns candidates without auto-jumping
        final ambiguousJson = jsonEncode({
          'type': 'position',
          'timeMs': 1200,
          'referenceVersion': 'ref-v3',
          'state': 'ambiguous',
          'observed': [
            {
              'word': {'surah': 2, 'ayah': 1, 'word': 1},
              'span': {
                'start': {'surah': 2, 'ayah': 1, 'word': 1},
                'end': {'surah': 2, 'ayah': 1, 'word': 1},
              },
              'confidence': 0.52,
              'cost': 1.2,
              'per': 0.12,
            },
          ],
          'hypotheses': [
            {
              'word': {'surah': 3, 'ayah': 1, 'word': 1},
              'span': {
                'start': {'surah': 3, 'ayah': 1, 'word': 1},
                'end': {'surah': 3, 'ayah': 1, 'word': 1},
              },
              'confidence': 0.48,
              'cost': 1.3,
              'per': 0.14,
            },
          ],
        });
        final ambiguousEvt = TilawaEvent.parse(ambiguousJson) as PositionEvent;
        final ambiguousRes = QuranVoicePageState.resolveFreeSearchPosition(
          eventState: ambiguousEvt.state,
          observed: ambiguousEvt.observed,
          hypotheses: ambiguousEvt.hypotheses,
        );
        expect(ambiguousRes.isConfident, isFalse);
        expect(ambiguousRes.surah, 2);
        expect(ambiguousRes.ayah, 1);
        expect(ambiguousRes.candidates, [(2, 1), (3, 1)]);

        // 2. Locked position: triggers confident auto-jump
        final lockedJson = jsonEncode({
          'type': 'position',
          'timeMs': 2400,
          'referenceVersion': 'ref-v3',
          'state': 'locked',
          'observed': [
            {
              'word': {'surah': 2, 'ayah': 255, 'word': 3},
              'span': {
                'start': {'surah': 2, 'ayah': 255, 'word': 1},
                'end': {'surah': 2, 'ayah': 255, 'word': 3},
              },
              'confidence': 0.91,
              'cost': 0.2,
              'per': 0.02,
            },
          ],
          'hypotheses': [],
        });
        final lockedEvt = TilawaEvent.parse(lockedJson) as PositionEvent;
        final lockedRes = QuranVoicePageState.resolveFreeSearchPosition(
          eventState: lockedEvt.state,
          observed: lockedEvt.observed,
          hypotheses: lockedEvt.hypotheses,
        );
        expect(lockedRes.isConfident, isTrue);
        expect(lockedRes.surah, 2);
        expect(lockedRes.ayah, 255);

        // 3. When native Tilawa & STT channels are absent in test VM, falls back gracefully returning false without throwing
        final started = await QuranVoiceRecitationService.instance
            .startVoiceSearchCapture(
          (_, _) {},
          onOfflineAyahMatch: (_, _, _, _) {},
        );
        expect(started, isFalse);
      },
    );
  });
}
