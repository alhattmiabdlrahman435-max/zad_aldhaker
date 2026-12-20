import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zad_aldhaker/quran/models/quran_models.dart';
import 'package:zad_aldhaker/quran/models/quran_riwayah_mushaf_models.dart';
import 'package:zad_aldhaker/quran/services/quran_riwayah_tasmee_checkpoint.dart';
import 'package:zad_aldhaker/quran/services/quran_riwayah_tasmee_controller.dart';
import 'package:zad_aldhaker/quran/widgets/reader/mushaf_riwayah_text_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final warshMeta = riwayahMushafById(4)!;
  final sousiMeta = riwayahMushafById(10)!;
  final sampleAyahs = <RiwayahAyah>[
    const RiwayahAyah(
      surah: 1,
      number: 1,
      pageNumber: 1,
      juz: 1,
      hizb: 1,
      text: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
      marker: '١',
      hafsAyahNumbers: [1],
    ),
    const RiwayahAyah(
      surah: 1,
      number: 2,
      pageNumber: 1,
      juz: 1,
      hizb: 1,
      text: 'ٱلۡحَمۡدُ لِلَّهِ ۖ رَبِّ ٱلۡعَٰلَمِينَ',
      marker: '٢',
      hafsAyahNumbers: [2],
    ),
  ];

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('RiwayahAyahWordAligner keeps readable & normalized 1-to-1 with standalone waqf marks', () {
    final aligned = RiwayahAyahWordAligner.align(
      'ٱلۡحَمۡدُ لِلَّهِ ۖ رَبِّ ٱلۡعَٰلَمِينَ',
    );
    expect(aligned.readable.length, aligned.normalized.length);
    expect(aligned.readable.length, 4);
    expect(aligned.readable[1], contains('ۖ'));
  });

  test('Progressive ayah visibility: masked modes reveal recited/peeked words without leaking tail', () {
    final ctrl = QuranRiwayahTasmeeController();
    addTearDown(ctrl.dispose);

    ctrl.bindPage(
      warshMeta,
      1,
      hideAyahs: true,
      mode: QuranReviewMode.revealWithUserVoice,
      ayahsOverride: sampleAyahs,
      persistCheckpoint: false,
    );

    expect(ctrl.visibleWordCountInActiveAyah, 0);
    expect(ctrl.peekNextWord(), isNotNull);
    expect(ctrl.visibleWordCountInActiveAyah, 1);

    ctrl.processTranscript('بسم الله', confidence: 0.90);
    expect(ctrl.cursorWordIndex, 2);
    expect(ctrl.visibleWordCountInActiveAyah, 2);
    expect(ctrl.revealedAyahKeys.contains('1:1'), isFalse);

    ctrl.processTranscript('بسم الله الرحمن الرحيم', confidence: 0.90);
    expect(ctrl.revealedAyahKeys.contains('1:1'), isTrue);
    expect(ctrl.activeCursorAyah, (surah: 1, ayah: 2));
  });

  test('STT partial revision & utterance reset re-evaluates revised tail token', () {
    final ctrl = QuranRiwayahTasmeeController();
    addTearDown(ctrl.dispose);

    ctrl.bindPage(
      warshMeta,
      1,
      hideAyahs: true,
      mode: QuranReviewMode.revealWithUserVoice,
      ayahsOverride: sampleAyahs,
      persistCheckpoint: false,
    );

    // Unstable partial mishearing followed by corrected tail
    ctrl.processTranscript('شيء', confidence: 0.50);
    expect(ctrl.cursorWordIndex, 0);
    expect(ctrl.mistakesCount, 0);

    ctrl.processTranscript('بسم', confidence: 0.90);
    expect(ctrl.cursorWordIndex, 1);
  });

  test('voiceFollowOnly shows full ayah words and never flags mistakes', () {
    final ctrl = QuranRiwayahTasmeeController();
    addTearDown(ctrl.dispose);

    ctrl.bindPage(
      sousiMeta,
      1,
      hideAyahs: false,
      mode: QuranReviewMode.voiceFollowOnly,
      ayahsOverride: sampleAyahs,
      persistCheckpoint: false,
    );

    expect(ctrl.visibleWordCountInActiveAyah, 4);
    ctrl.processTranscript('كلمة خاطئة تماما', confidence: 0.95);
    expect(ctrl.mistakesCount, 0);
    expect(ctrl.mistakenIndicesInAyah, isEmpty);
  });

  test('testBeforeAudio pauses after ayah completion for reciter audio and resumes to next ayah', () async {
    final ctrl = QuranRiwayahTasmeeController();
    addTearDown(ctrl.dispose);

    RiwayahAyah? playedAyah;
    ctrl.onTestAyahCompletedForAudio = (a) => playedAyah = a;
    ctrl.bindPage(
      warshMeta,
      1,
      hideAyahs: true,
      mode: QuranReviewMode.testBeforeAudio,
      ayahsOverride: sampleAyahs,
      persistCheckpoint: false,
    );

    ctrl.processTranscript('بسم الله الرحمن الرحيم', confidence: 0.92);
    expect(playedAyah?.number, 1);
    expect(ctrl.awaitingTestAudio, isTrue);
    expect(ctrl.revealedAyahKeys.contains('1:1'), isTrue);

    await ctrl.resumeAfterTestAudio();
    expect(ctrl.awaitingTestAudio, isFalse);
    expect(ctrl.activeCursorAyah, (surah: 1, ayah: 2));
  });

  test('revealWithAudio & tapToReveal sync cursor, bump stateVersion, and isolate session exit', () async {
    final ctrl = QuranRiwayahTasmeeController();
    addTearDown(ctrl.dispose);

    ctrl.bindPage(
      warshMeta,
      1,
      hideAyahs: true,
      mode: QuranReviewMode.revealWithAudio,
      ayahsOverride: sampleAyahs,
      persistCheckpoint: false,
    );
    final v0 = ctrl.stateVersion;
    ctrl.revealSpecificAyah(1, 2, moveCursor: true);
    expect(ctrl.stateVersion, greaterThan(v0));
    expect(ctrl.activeCursorAyah, (surah: 1, ayah: 2));
    expect(ctrl.visibleWordCountInActiveAyah, 4);

    await ctrl.finishAndSaveSession();
    expect(ctrl.isActive, isFalse);
    expect(ctrl.reviewMode, QuranReviewMode.off);
    expect(ctrl.revealedAyahKeys, isEmpty);
  });

  testWidgets('RiwayahAyahRunText masks unrevealed ayahs and progressively reveals active words', (tester) async {
    RiwayahAyah? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: RiwayahAyahRunText(
              ayahs: sampleAyahs,
              fontFamily: sousiMeta.fontFamily,
              fontSize: 20,
              paper: MushafPaperTheme.parchment,
              selectedAyah: null,
              activeTasmeeAyah: (surah: 1, ayah: 1),
              maskForMemorization: true,
              revealedAyahKeys: const {},
              activeVisibleWordCount: 2,
              onTapAyah: (a) => tapped = a,
            ),
          ),
        ),
      ),
    );

    final rich = tester.widget<Text>(find.byType(Text));
    final rootSpan = rich.textSpan! as TextSpan;
    final children = rootSpan.children!.cast<TextSpan>();

    // First span is visible 2-word prefix (no transparent color), second span is masked tail (transparent)
    expect(children.first.text, contains('بِسۡمِ'));
    expect(children.first.style?.color, isNull);
    expect(children[1].style?.color, Colors.transparent);
    expect(tapped, isNull);
  });
}
