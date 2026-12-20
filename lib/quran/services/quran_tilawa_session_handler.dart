import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart' show getVerseCount;
import 'package:tilawa_sdk/tilawa_sdk.dart';
import '../models/recitation_tracking_snapshot.dart';
import 'quran_tilawa_event_router.dart';
import 'quran_tilawa_metrics.dart';
import 'quran_voice_page_state.dart';

/// Manages the on-device ONNX [Tilawa] streaming session lifecycle and delegates
/// event routing & instrumentation to [QuranTilawaEventRouter].
class QuranTilawaSessionHandler {
  final QuranVoicePageState state;
  late final QuranTilawaEventRouter _router = QuranTilawaEventRouter(
    state: state,
    onRestartSessionRequested: startSessionForCurrentCursor,
  );

  Tilawa? _tilawa;
  Future<Tilawa?>? _warmUpFuture;
  TilawaSession? _tilawaSession;
  Microphone? _tilawaMic;
  StreamSubscription<TilawaEvent>? _tilawaEventSub;

  QuranTilawaSessionHandler({required this.state});

  bool get isSessionActive => _tilawaSession != null;
  int get lastHandleLatencyUs => _router.lastHandleLatencyUs;
  QuranTilawaMetrics get metrics => _router.metrics;

  void clearLocks() => _router.clearLocks();

  @visibleForTesting
  void handlePositionEvent(PositionEvent p, {int? sessionGen, int? seqId}) =>
      _router.handlePositionEvent(p, sessionGen: sessionGen, seqId: seqId);

  @visibleForTesting
  void handleCheckerEvent(CheckerEvent m, {int? sessionGen}) =>
      _router.handleCheckerEvent(m, sessionGen: sessionGen);

  static bool isTajweedOrMaddErrorClass(String errorClass) =>
      QuranTilawaEventRouter.isTajweedOrMaddErrorClass(errorClass);

  Future<void> resetModelForTierSwitch() async {
    await stopSessionOnly();
    final old = _tilawa;
    _tilawa = null;
    _warmUpFuture = null;
    if (old != null) {
      unawaited(old.dispose());
    }
  }

  void dispose() {
    unawaited(stopSessionOnly());
    unawaited(_tilawa?.dispose() ?? Future.value());
  }

  /// Starts offline free-recitation voice search (`Tilawa.startFreeRecitation`).
  /// Returns `false` if Tilawa is unavailable so the caller can fall back to STT.
  Future<bool> startFreeRecitationSearch(
    void Function(int surah, int ayah, bool isConfident, List<(int, int)> candidates) onMatch,
  ) async {
    try {
      _tilawa ??= await ensureInitialized(silent: false);
      if (_tilawa == null || !state.shouldKeepListening) return false;
      await stopSessionOnly();
      final sessionGen = state.beginNewSessionGeneration();
      final sess = await _tilawa!.startFreeRecitation();
      if (sessionGen != state.sessionGeneration || !state.shouldKeepListening) {
        try { await sess.dispose(); } catch (_) {}
        return false;
      }
      _tilawaSession = sess;
      _tilawaEventSub = sess.events.listen((event) {
        final seq = state.allocateSequenceId(sessionGen);
        if (seq == null || event is! PositionEvent) return;
        if (state.isStaleOrOutOfOrder(eventGen: sessionGen, seqId: seq)) return;
        state.markSequenceApplied(sessionGen, seq);
        final res = QuranVoicePageState.resolveFreeSearchPosition(
          eventState: event.state, observed: event.observed, hypotheses: event.hypotheses,
        );
        if (res.surah != null && res.ayah != null) {
          onMatch(res.surah!, res.ayah!, res.isConfident, res.candidates);
        }
      });
      _tilawaMic = await sess.listen();
      state.usingTilawa = true;
      state.isAvailable = true;
      state.isInitializing = false;
      state.isListening = true;
      state.transcriptNotifier.value = 'استمع الآن (بدون نت)... اقرأ أي آية';
      state.notify();
      return true;
    } on TilawaException catch (e) {
      if (e.name == 'MicrophoneError' && e.detail == 'denied') {
        state.errorMessage = 'يرجى السماح بصلاحية الميكروفون للبحث الصوتي.';
      }
      await stopSessionOnly();
      return false;
    } catch (_) {
      await stopSessionOnly();
      return false;
    }
  }

  Future<Tilawa?> ensureInitialized({bool silent = false}) {
    if (_tilawa != null) return Future.value(_tilawa);
    if (_warmUpFuture != null) return _warmUpFuture!;

    final tier = state.useHighAccuracyModel ? TilawaTier.full : TilawaTier.lite;
    final threads = state.useHighAccuracyModel ? 4 : 2;
    final future = () async {
      try {
        final instance = await Tilawa.create(
          TilawaOptions(
            tier: tier,
            threads: threads,
            telemetry: false,
            onProgress: silent
                ? null
                : (p) {
                    final pct = (p.fraction * 100).clamp(0, 100).round();
                    final stageLabel = p.stage == 'model'
                        ? (state.useHighAccuracyModel
                              ? 'تحميل نموذج الدقة العالية'
                              : 'تحميل نموذج التلاوة السريع')
                        : 'تجهيز فهرس القرآن';
                    state.transcriptNotifier.value = '$stageLabel ($pct%)...';
                  },
          ),
        );
        _tilawa = instance;
        return instance;
      } on TilawaException catch (e) {
        debugPrint('Tilawa init (${e.name}): ${e.message}');
        rethrow;
      } catch (e) {
        debugPrint('Tilawa init error: $e');
        return null;
      } finally {
        _warmUpFuture = null;
      }
    }();

    _warmUpFuture = future;
    return future;
  }

  Future<bool> tryStart() async {
    try {
      _tilawa ??= await ensureInitialized(silent: false);
      if (_tilawa == null) {
        state.transcriptNotifier.value = '';
        return false;
      }
      if (!state.shouldKeepListening) {
        state.isInitializing = false;
        state.notify();
        return true;
      }
      state.usingTilawa = true;
      state.isAvailable = true;
      state.isInitializing = false;
      state.transcriptNotifier.value = 'استمع الآن — ابدأ القراءة...';
      await startSessionForCurrentCursor();
      return true;
    } on TilawaException catch (e) {
      debugPrint('Tilawa unavailable (${e.name}: ${e.message}), falling back.');
      state.transcriptNotifier.value = '';
      return false;
    } catch (e) {
      debugPrint('Tilawa init error: $e, falling back.');
      state.transcriptNotifier.value = '';
      return false;
    }
  }

  Future<void> stopSessionOnly({
    RecitationTrackingState nextState = RecitationTrackingState.stopped,
  }) async {
    state.invalidateSessionGeneration(state: nextState);
    final mic = _tilawaMic;
    final sub = _tilawaEventSub;
    final sess = _tilawaSession;
    _tilawaMic = null;
    _tilawaEventSub = null;
    _tilawaSession = null;
    _router.clearLocks();
    try { await mic?.stop(); } catch (_) {}
    await sub?.cancel();
    try { await sess?.dispose(); } catch (_) {}
  }

  Future<void> startSessionForCurrentCursor() async {
    final tilawa = _tilawa;
    if (tilawa == null || !state.shouldKeepListening || state.pageAyahs.isEmpty) return;

    await stopSessionOnly(nextState: RecitationTrackingState.initializing);
    final sessionGen = state.beginNewSessionGeneration();

    final safeIdx = state.cursorAyahIdx.clamp(0, state.pageAyahs.length - 1);
    final startSurah = state.pageAyahs[safeIdx].$1;
    final startAyah = state.pageAyahs[safeIdx].$2;

    final TilawaSession session;
    if (state.trackingOnlyNoMistakes) {
      state.clearActivePassage();
      session = await tilawa.startFreeRecitation();
    } else {
      final surahAyahsOnPage = state.pageAyahs
          .where((e) => e.$1 == startSurah)
          .map((e) => e.$2);
      final fromAyah = state.singleAyahVoiceGate
          ? startAyah
          : (surahAyahsOnPage.isNotEmpty ? surahAyahsOnPage.first : startAyah);
      final toAyah = state.singleAyahVoiceGate
          ? startAyah
          : (surahAyahsOnPage.isNotEmpty
              ? surahAyahsOnPage.last
              : getVerseCount(startSurah));
      state.setActivePassage(
        surah: startSurah,
        fromAyah: fromAyah,
        toAyah: toAyah,
      );
      final pronunciationPolicy = state.strictHoldOnMistake
          ? Pronunciation.all
          : const Pronunciation.only(['wrong_word', 'short_vowel', 'missing_shadda']);
      session = await tilawa.startMemorization(
        Passage(surah: startSurah, fromAyah: fromAyah, toAyah: toAyah),
        policy: SessionPolicy(
          confirm: Confirm.nextWord, minConfidence: 0.6,
          countSelfCorrections: false, pronunciation: pronunciationPolicy,
        ),
      );
    }
    if (sessionGen != state.sessionGeneration || !state.shouldKeepListening) {
      try { await session.dispose(); } catch (_) {}
      return;
    }
    _tilawaSession = session;
    _tilawaEventSub = session.events.listen(
      (event) {
        final seq = state.allocateSequenceId(sessionGen);
        if (seq == null) return;
        _router.handleEvent(event, sessionGen: sessionGen, seqId: seq);
      },
      onError: (Object err) {
        if (sessionGen != state.sessionGeneration || !state.shouldKeepListening) return;
        state.isListening = false;
        state.errorMessage = err is TilawaException
            ? err.message
            : 'توقف محرك التلاوة مؤقتاً — أعد المحاولة.';
        state.updateTrackingSnapshot(
          state.trackingSnapshotNotifier.value.copyWith(
            trackingState: RecitationTrackingState.error,
          ),
        );
        state.notify();
      },
    );

    final mic = await session.listen();
    if (sessionGen != state.sessionGeneration || !state.shouldKeepListening) {
      try { await mic.stop(); } catch (_) {}
      return;
    }
    _tilawaMic = mic;
    state.isListening = true;
    state.errorMessage = null;
    state.soundLevelNotifier.value = 0.45;
    state.updateTrackingSnapshot(
      state.trackingSnapshotNotifier.value.copyWith(
        sessionGeneration: sessionGen,
        trackingState: RecitationTrackingState.acquiring,
      ),
    );
    state.notify();
  }
}
