import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran_lite/qcf_quran_lite.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:tilawa_sdk/tilawa_sdk.dart';
import '../models/quran_surah_metadata.dart';
import 'quran_audio_service.dart';
import 'quran_review_controller.dart';

/// Result of evaluating a newly spoken word (or merged pair) against the cursor.
sealed class RecitationStepOutcome {
  const RecitationStepOutcome();
}

class RecitationWordMatched extends RecitationStepOutcome {
  final int ayahIdx;
  final int newWordIdx; // 1-based revealed count (next expected word index)
  final bool ayahCompleted;
  final int consumedSpokenCount; // 1 for single word, 2 if two STT words merged

  const RecitationWordMatched({
    required this.ayahIdx,
    required this.newWordIdx,
    required this.ayahCompleted,
    this.consumedSpokenCount = 1,
  });
}

class RecitationMistakeDetected extends RecitationStepOutcome {
  final int ayahIdx;
  final int wordIdx;
  final String expectedText;
  final String spokenText;
  final bool isAyahStartError;

  const RecitationMistakeDetected({
    required this.ayahIdx,
    required this.wordIdx,
    required this.expectedText,
    required this.spokenText,
    required this.isAyahStartError,
  });
}

/// Flexible Arabic recitation matcher modeled on Tarteel-style sliding-window
/// alignment:
/// - Normalizes Uthmani & Imla'i spellings (`باسم`/`بسم`, `الرحمان`/`الرحمن`,
///   `الصلوة`/`الصلاة`, alef/hamza/taa-marbuta/alef-maqsura).
/// - Supports 2-to-1 STT word merging (e.g. `"يا ايها"` -> `"ياأيها"`).
/// - Uses a 3-word lookahead in the current ayah + next-ayah start detection so
///   the cursor never gets stuck if STT drops or merges a word.
class QuranRecitationMatcher {
  static final RegExp _nonArabicSpaceRegex = RegExp(r'[^\u0621-\u064A0-9\s]+');

  static String normalizeArabic(String input) {
    final base = QuranSurahMetadata.normalizeArabicForSearch(input);
    return base
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(_nonArabicSpaceRegex, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> tokenize(String input) {
    final norm = normalizeArabic(input);
    if (norm.isEmpty) return const [];
    return norm.split(' ').where((w) => w.isNotEmpty).toList(growable: false);
  }

  static int editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    if ((a.length - b.length).abs() > 3) return 4;

    final prev = List<int>.generate(b.length + 1, (j) => j);
    final curr = List<int>.filled(b.length + 1, 0);

    for (int i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (int j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      for (int j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  /// Strips silent/phonetic alef & common STT prefixes (`ال`, `و`, `ب`, `ف`, `ل`)
  /// when comparing Arabic words from speech recognition.
  static String _phoneticCore(String w) {
    var s = w.replaceAll('ا', '');
    if (s.startsWith('و') && s.length >= 4) s = s.substring(1);
    return s;
  }

  static bool wordsMatch(String spoken, String target) {
    if (spoken.isEmpty || target.isEmpty) return false;
    if (spoken == target) return true;

    // Handle `بسم` vs `باسم`, `الرحمن` vs `الرحمان`, `ملك` vs `مالك`
    final sNoAlef = spoken.replaceAll('ا', '');
    final tNoAlef = target.replaceAll('ا', '');
    if (sNoAlef.isNotEmpty && sNoAlef == tNoAlef) return true;

    final sCore = _phoneticCore(spoken);
    final tCore = _phoneticCore(target);
    if (sCore.isNotEmpty && sCore == tCore) return true;

    if (target.length >= 4 && spoken.length >= 4) {
      return editDistance(spoken, target) <= 1 ||
          editDistance(sNoAlef, tNoAlef) <= 1;
    }
    if (target.length >= 3 && spoken.length >= 3) {
      return editDistance(spoken, target) <= 1;
    }
    // 2-letter words like `من`, `في`, `ما`, `لا`, `قل`, `هم`: allow exact or 1-char alef diff
    return sNoAlef == tNoAlef && sNoAlef.isNotEmpty;
  }

  /// Evaluates [spokenWord] (and optional [nextSpokenWord] for 2-to-1 merging
  /// like `"يا ايها"` -> `"ياأيها"`) against `(cursorAyahIdx, cursorWordIdx)`.
  static RecitationStepOutcome? evaluateWord({
    required String spokenWord,
    String? nextSpokenWord,
    required List<List<String>> pageNormalizedAyahWords,
    required List<List<String>> pageReadableAyahWords,
    required int cursorAyahIdx,
    required int cursorWordIdx,
    bool allowMistakeReport = true,
  }) {
    if (spokenWord.isEmpty ||
        cursorAyahIdx < 0 ||
        cursorAyahIdx >= pageNormalizedAyahWords.length) {
      return null;
    }

    final ayahWords = pageNormalizedAyahWords[cursorAyahIdx];
    if (cursorWordIdx < 0 || cursorWordIdx >= ayahWords.length) {
      return null;
    }

    final mergedPair = nextSpokenWord != null
        ? '$spokenWord$nextSpokenWord'
        : null;

    // 1. Direct match on expected word (single or merged 2-to-1)
    if (wordsMatch(spokenWord, ayahWords[cursorWordIdx])) {
      final nextWord = cursorWordIdx + 1;
      return RecitationWordMatched(
        ayahIdx: cursorAyahIdx,
        newWordIdx: nextWord,
        ayahCompleted: nextWord >= ayahWords.length,
        consumedSpokenCount: 1,
      );
    }
    if (mergedPair != null &&
        wordsMatch(mergedPair, ayahWords[cursorWordIdx])) {
      final nextWord = cursorWordIdx + 1;
      return RecitationWordMatched(
        ayahIdx: cursorAyahIdx,
        newWordIdx: nextWord,
        ayahCompleted: nextWord >= ayahWords.length,
        consumedSpokenCount: 2,
      );
    }

    // 2. Sliding lookahead (up to +3 words in current ayah) so STT drops never freeze cursor
    final maxLookahead = (cursorWordIdx + 3).clamp(0, ayahWords.length - 1);
    for (int j = cursorWordIdx + 1; j <= maxLookahead; j++) {
      if (wordsMatch(spokenWord, ayahWords[j])) {
        final nextWord = j + 1;
        return RecitationWordMatched(
          ayahIdx: cursorAyahIdx,
          newWordIdx: nextWord,
          ayahCompleted: nextWord >= ayahWords.length,
          consumedSpokenCount: 1,
        );
      }
      if (mergedPair != null && wordsMatch(mergedPair, ayahWords[j])) {
        final nextWord = j + 1;
        return RecitationWordMatched(
          ayahIdx: cursorAyahIdx,
          newWordIdx: nextWord,
          ayahCompleted: nextWord >= ayahWords.length,
          consumedSpokenCount: 2,
        );
      }
    }

    // 3. Lookahead into the start of the next 1-2 ayahs if near the end of current ayah
    if (cursorWordIdx >= ayahWords.length - 2) {
      final maxAyahLook = (cursorAyahIdx + 2).clamp(
        0,
        pageNormalizedAyahWords.length - 1,
      );
      for (int a = cursorAyahIdx + 1; a <= maxAyahLook; a++) {
        final nextAyah = pageNormalizedAyahWords[a];
        if (nextAyah.isNotEmpty && wordsMatch(spokenWord, nextAyah[0])) {
          return RecitationWordMatched(
            ayahIdx: a,
            newWordIdx: 1,
            ayahCompleted: 1 >= nextAyah.length,
            consumedSpokenCount: 1,
          );
        }
      }
    }

    if (!allowMistakeReport || spokenWord.length < 2) {
      return null;
    }

    final readableWords = pageReadableAyahWords[cursorAyahIdx];
    final isStartOfAyah = cursorWordIdx == 0;

    if (isStartOfAyah) {
      final previewCount = readableWords.length.clamp(1, 3);
      final expectedPreview = readableWords.take(previewCount).join(' ');
      return RecitationMistakeDetected(
        ayahIdx: cursorAyahIdx,
        wordIdx: 0,
        expectedText: expectedPreview,
        spokenText: spokenWord,
        isAyahStartError: true,
      );
    }

    final expectedWord = cursorWordIdx < readableWords.length
        ? readableWords[cursorWordIdx]
        : ayahWords[cursorWordIdx];

    return RecitationMistakeDetected(
      ayahIdx: cursorAyahIdx,
      wordIdx: cursorWordIdx,
      expectedText: expectedWord,
      spokenText: spokenWord,
      isAyahStartError: false,
    );
  }
}

/// Real-time, low-latency microphone listener for user-voice Quran recitation
/// tracking (`تسميع بصوتك — كلمة بكلمة مع تنبيه الأخطاء`).
class QuranVoiceRecitationService extends ChangeNotifier {
  QuranVoiceRecitationService._();

  static final QuranVoiceRecitationService instance =
      QuranVoiceRecitationService._();

  static const MethodChannel _androidSpeechChannel = MethodChannel(
    'com.zadaldhaker.app/quran_speech',
  );
  static const EventChannel _androidSpeechEvents = EventChannel(
    'com.zadaldhaker.app/quran_speech_events',
  );

  static bool get _useNativeAndroidBridge =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final SpeechToText _speech = SpeechToText();
  StreamSubscription<dynamic>? _androidEventSub;

  // Offline streaming Tilawa engine (on-device ONNX + 16kHz mic)
  Tilawa? _tilawa;
  Future<Tilawa?>? _warmUpFuture;
  TilawaSession? _tilawaSession;
  Microphone? _tilawaMic;
  StreamSubscription<TilawaEvent>? _tilawaEventSub;
  bool _usingTilawa = false;
  bool _useHighAccuracyModel = false;
  bool _strictHoldOnMistake = false;
  bool _singleAyahVoiceGate = false;
  bool _trackingOnlyNoMistakes = false;
  final Map<String, QuranRecitationMistake> _activeTilawaMistakes = {};
  final Map<String, DateTime> _redWordsAt = {};
  QuranRecitationMistake? _lockedMistake;
  DateTime? _lockedMistakeAt;
  int? _backtrackCandidateAyahIdx;
  int _backtrackHits = 0;

  /// Dedicated notifiers so `MushafReaderScreen` never rebuilds 604 pages on
  /// intermediate sound levels or raw partial transcripts.
  final ValueNotifier<double> soundLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<String> transcriptNotifier = ValueNotifier<String>('');

  bool _isAvailable = false;
  bool _isListening = false;
  bool _shouldKeepListening = false;
  bool _isInitializing = false;
  String? _selectedLocaleId;
  String? _errorMessage;

  int _currentPage = 1;
  bool _isTajweed = false;
  List<(int surah, int ayah)> _pageAyahs = const [];
  List<List<String>> _pageNormalizedWords = const [];
  List<List<String>> _pageReadableWords = const [];

  int _cursorAyahIdx = 0;
  int _cursorWordIdx = 0;
  int _processedWordsInPass = 0;
  int _consecutiveErrors = 0;
  int _consecutiveNoSpeech = 0;
  DateTime? _lastMismatchAt;
  String? _lastMismatchWord;
  Timer? _restartTimer;

  void Function(
    int surah,
    int ayah,
    int revealedWordsCount,
    int totalWordsInAyah,
    bool isLastOnPage,
  )?
  onWordRecited;

  void Function(QuranRecitationMistake mistake)? onMistake;
  void Function(int surah, int ayah, int wordIndex)? onMistakeResolved;
  void Function(int surah, int ayah, int wordIndex)? onCursorMoved;

  bool get isListening => _isListening;
  bool get isInitializing => _isInitializing;
  bool get isActive => _shouldKeepListening;
  String get lastTranscript => transcriptNotifier.value;
  String? get errorMessage => _errorMessage;

  /// Loads Imla'i normalized words (for accurate STT matching) and Uthmani
  /// readable words (for exact Mushaf word-index mapping & error display).
  void bindToPage(
    int pageNumber, {
    int startAyahIdx = 0,
    int startWordIdx = 0,
    bool isTajweed = false,
  }) {
    final clamped = pageNumber.clamp(1, totalPagesCount);
    _currentPage = clamped;
    _isTajweed = isTajweed;
    _pageAyahs = QuranAyahRange.forPage(clamped).expandAyahs();

    final normList = <List<String>>[];
    final readList = <List<String>>[];

    for (final (s, a) in _pageAyahs) {
      final readable = QuranWordTokenHelper.getReadableUthmaniWords(s, a);
      final emlaey = QuranWordTokenHelper.getEmlaeyWords(s, a);

      // Keep word-index alignment 1:1 with rendered Uthmani chunks whenever lengths match;
      // otherwise normalize each readable Uthmani word directly.
      final sourceForNorm = emlaey.length == readable.length
          ? emlaey
          : readable;
      final normalized = sourceForNorm
          .map(QuranRecitationMatcher.normalizeArabic)
          .toList(growable: false);

      readList.add(readable);
      normList.add(normalized);
    }

    _pageReadableWords = readList;
    _pageNormalizedWords = normList;
    _cursorAyahIdx = _pageAyahs.isEmpty
        ? 0
        : startAyahIdx.clamp(0, _pageAyahs.length - 1);
    _cursorWordIdx = startWordIdx.clamp(0, 500);
    _lastMismatchAt = null;
    _lastMismatchWord = null;
    notifyListeners();

    if (_shouldKeepListening && _usingTilawa && _tilawa != null) {
      unawaited(_startTilawaSessionForCurrentCursor());
    }
  }

  void syncCursorToAyah(int surah, int ayah, {int wordIdx = 0}) {
    final idx = _pageAyahs.indexWhere((e) => e.$1 == surah && e.$2 == ayah);
    if (idx < 0) return;
    _cursorAyahIdx = idx;
    _cursorWordIdx = wordIdx;
    _lockedMistake = null;
    _lockedMistakeAt = null;
    _lastMismatchAt = null;
    _lastMismatchWord = null;
  }

  Future<bool> startListening({
    required int pageNumber,
    int startAyahIdx = 0,
    int startWordIdx = 0,
    bool isTajweed = false,
  }) async {
    bindToPage(
      pageNumber,
      startAyahIdx: startAyahIdx,
      startWordIdx: startWordIdx,
      isTajweed: isTajweed,
    );
    _shouldKeepListening = true;
    _errorMessage = null;
    _consecutiveErrors = 0;
    _consecutiveNoSpeech = 0;
    transcriptNotifier.value = '';
    _isInitializing = true;
    notifyListeners();

    try {
      // 1) Primary path: Tilawa on-device streaming Quran engine (no system beep, ~70ms latency)
      final tilawaStarted = await _tryStartTilawa();
      if (tilawaStarted) {
        return true;
      }

      // 2) Fallback path: silent native Android SpeechRecognizer / speech_to_text
      _usingTilawa = false;
      if (_useNativeAndroidBridge) {
        _ensureAndroidEventSubscription();
        final ok =
            await _androidSpeechChannel.invokeMethod<bool>('initialize') ??
            false;
        _isAvailable = ok;
        if (!ok) {
          _isInitializing = false;
          _shouldKeepListening = false;
          _errorMessage =
              'تعذر تفعيل التعرف على الصوت — تأكد من منح صلاحية الميكروفون وتوفر خدمة الصوت على الجهاز.';
          notifyListeners();
          return false;
        }
        _isInitializing = false;
        await _beginListenPass();
        return true;
      }

      if (!_isAvailable) {
        _isAvailable = await _speech.initialize(
          onStatus: _handleStatus,
          onError: _handleError,
        );
      }

      if (!_isAvailable) {
        _isInitializing = false;
        _shouldKeepListening = false;
        _errorMessage =
            'تعذر تفعيل التعرف على الصوت — تأكد من منح صلاحية الميكروفون وتوفر خدمة الصوت على الجهاز.';
        notifyListeners();
        return false;
      }

      _selectedLocaleId ??= await _resolveArabicLocaleId();
      _isInitializing = false;
      await _beginListenPass();
      return true;
    } catch (_) {
      _isInitializing = false;
      _shouldKeepListening = false;
      _errorMessage = 'تعذر تشغيل الميكروفون للتسميع الصوتي.';
      notifyListeners();
      return false;
    }
  }

  Future<String> _resolveArabicLocaleId() async {
    try {
      final locales = await _speech.locales();
      for (final preferred in ['ar_SA', 'ar-SA', 'ar_EG', 'ar-EG', 'ar']) {
        final found = locales.where(
          (l) => l.localeId.toLowerCase().startsWith(preferred.toLowerCase()),
        );
        if (found.isNotEmpty) return found.first.localeId;
      }
      final anyAr = locales.where(
        (l) => l.localeId.toLowerCase().startsWith('ar'),
      );
      if (anyAr.isNotEmpty) return anyAr.first.localeId;
    } catch (_) {}
    return 'ar_SA';
  }

  Future<void> _beginListenPass() async {
    if (!_shouldKeepListening || !_isAvailable) return;
    _processedWordsInPass = 0;
    try {
      if (_useNativeAndroidBridge) {
        await _androidSpeechChannel.invokeMethod<bool>('startListening', {
          'locale': 'ar-SA',
          'preferOffline': false,
        });
        _isListening = true;
        _errorMessage = null;
        notifyListeners();
        return;
      }

      await _speech.listen(
        onResult: _handleResult,
        onSoundLevelChange: (lvl) {
          soundLevelNotifier.value = lvl;
        },
        listenOptions: SpeechListenOptions(
          localeId: _selectedLocaleId ?? 'ar_SA',
          listenFor: const Duration(minutes: 5),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
      _isListening = true;
      _errorMessage = null;
      notifyListeners();
    } catch (_) {
      _isListening = false;
      notifyListeners();
    }
  }

  void _ensureAndroidEventSubscription() {
    _androidEventSub ??= _androidSpeechEvents.receiveBroadcastStream().listen(
      _handleAndroidEvent,
      onError: (_) {},
    );
  }

  void _handleAndroidEvent(dynamic rawEvent) {
    if (rawEvent is! Map) return;
    final type = rawEvent['type']?.toString() ?? '';

    switch (type) {
      case 'ready':
        _consecutiveErrors = 0;
        _isListening = true;
        _errorMessage = null;
        notifyListeners();
        break;
      case 'rms':
        final db = (rawEvent['db'] as num?)?.toDouble() ?? 0.0;
        soundLevelNotifier.value = db;
        break;
      case 'partial':
        _consecutiveErrors = 0;
        _consecutiveNoSpeech = 0;
        final text = rawEvent['text']?.toString() ?? '';
        _processTranscript(text, isFinal: false);
        break;
      case 'final':
        _consecutiveErrors = 0;
        _consecutiveNoSpeech = 0;
        final text = rawEvent['text']?.toString() ?? '';
        _processTranscript(text, isFinal: true);
        break;
      case 'status':
        final status = rawEvent['status']?.toString() ?? '';
        if (status == 'listening') {
          _isListening = true;
          notifyListeners();
        } else if (status == 'stopped') {
          _isListening = false;
          notifyListeners();
          if (_shouldKeepListening) {
            _scheduleAutoRestart(delayMs: 120);
          }
        }
        break;
      case 'error':
        _isListening = false;
        final name = rawEvent['name']?.toString() ?? '';
        final permanent = rawEvent['permanent'] == true;
        _handleAndroidError(name, permanent: permanent);
        break;
    }
  }

  void _handleAndroidError(String name, {required bool permanent}) {
    if (!_shouldKeepListening) {
      notifyListeners();
      return;
    }

    if (name == 'error_insufficient_permissions') {
      _shouldKeepListening = false;
      _errorMessage = 'يرجى السماح بصلاحية الميكروفون من إعدادات التطبيق.';
      notifyListeners();
      return;
    }

    if (permanent ||
        name == 'error_language_not_supported' ||
        name == 'error_language_unavailable') {
      _shouldKeepListening = false;
      _errorMessage =
          'خدمة التعرف على الصوت بالعربية غير متاحة حالياً — تأكد من تفعيل تطبيق Google أو تنزيل اللغة العربية.';
      notifyListeners();
      return;
    }

    if (name == 'error_no_match' || name == 'error_speech_timeout') {
      _consecutiveNoSpeech++;
      final delayMs = _consecutiveNoSpeech <= 2
          ? 250
          : (_consecutiveNoSpeech <= 5 ? 600 : 1200);
      notifyListeners();
      _scheduleAutoRestart(delayMs: delayMs);
      return;
    }

    _consecutiveErrors++;
    if (_consecutiveErrors >= 3) {
      _shouldKeepListening = false;
      _errorMessage =
          (name == 'error_network' || name == 'error_network_timeout')
          ? 'تعذر الاتصال بخدمة التعرف على الصوت — تحقق من اتصال الإنترنت.'
          : 'توقف التعرف على الصوت مؤقتاً ($name) — أعد المحاولة.';
      notifyListeners();
      return;
    }

    notifyListeners();
    _scheduleAutoRestart(delayMs: 650 * _consecutiveErrors);
  }

  void _handleResult(SpeechRecognitionResult result) {
    _processTranscript(result.recognizedWords, isFinal: result.finalResult);
  }

  void _processTranscript(String rawText, {required bool isFinal}) {
    final raw = rawText.trim();
    if (raw.isEmpty) return;

    final tokens = QuranRecitationMatcher.tokenize(raw);
    if (tokens.isEmpty) return;

    // Update only the lightweight transcript notifier (no full Mushaf rebuild!)
    transcriptNotifier.value = tokens.length > 6
        ? tokens.sublist(tokens.length - 6).join(' ')
        : raw;

    if (tokens.length < _processedWordsInPass) {
      _processedWordsInPass = (tokens.length - 1).clamp(0, tokens.length);
    }

    int tIdx = _processedWordsInPass;
    while (tIdx < tokens.length) {
      if (_cursorAyahIdx >= _pageAyahs.length) break;

      final spokenWord = tokens[tIdx];
      final nextSpoken = (tIdx + 1 < tokens.length) ? tokens[tIdx + 1] : null;
      final isConfirmedToken = isFinal || tIdx < tokens.length - 1;

      // Require at least 2 confirmed mismatched words at ayah start (so we never
      // flash the first word of an ayah prematurely on a partial STT blip).
      final atAyahStart = _cursorWordIdx == 0;
      bool allowMistake = atAyahStart
          ? (isFinal || tIdx < tokens.length - 2)
          : isConfirmedToken;

      if (!allowMistake && !atAyahStart) {
        final now = DateTime.now();
        if (_lastMismatchWord == spokenWord &&
            _lastMismatchAt != null &&
            now.difference(_lastMismatchAt!).inMilliseconds >= 380) {
          allowMistake = true;
        } else if (_lastMismatchWord != spokenWord) {
          _lastMismatchWord = spokenWord;
          _lastMismatchAt = now;
        }
      }

      final outcome = QuranRecitationMatcher.evaluateWord(
        spokenWord: spokenWord,
        nextSpokenWord: nextSpoken,
        pageNormalizedAyahWords: _pageNormalizedWords,
        pageReadableAyahWords: _pageReadableWords,
        cursorAyahIdx: _cursorAyahIdx,
        cursorWordIdx: _cursorWordIdx,
        allowMistakeReport: allowMistake,
      );

      if (outcome is RecitationWordMatched) {
        _lastMismatchWord = null;
        _lastMismatchAt = null;
        _processedWordsInPass = tIdx + outcome.consumedSpokenCount;
        tIdx = _processedWordsInPass;

        final matchedPair = _pageAyahs[outcome.ayahIdx];
        final totalWords = _pageNormalizedWords[outcome.ayahIdx].length;
        final isLastOnPage =
            outcome.ayahCompleted && outcome.ayahIdx == _pageAyahs.length - 1;

        if (outcome.ayahCompleted && !_singleAyahVoiceGate) {
          _cursorAyahIdx = (outcome.ayahIdx + 1).clamp(0, _pageAyahs.length);
          _cursorWordIdx = 0;
        } else {
          _cursorAyahIdx = outcome.ayahIdx;
          _cursorWordIdx = outcome.ayahCompleted
              ? totalWords
              : outcome.newWordIdx;
        }

        onWordRecited?.call(
          matchedPair.$1,
          matchedPair.$2,
          outcome.newWordIdx,
          totalWords,
          isLastOnPage,
        );
      } else if (outcome is RecitationMistakeDetected) {
        _processedWordsInPass = tIdx + 1;
        tIdx = _processedWordsInPass;
        final pair = _pageAyahs[outcome.ayahIdx];
        if (_trackingOnlyNoMistakes) {
          final totalWords = _pageNormalizedWords[outcome.ayahIdx].length;
          final revealed = (outcome.wordIdx + 1).clamp(1, totalWords);
          final ayahCompleted = revealed >= totalWords;
          final isLastOnPage =
              ayahCompleted && outcome.ayahIdx == _pageAyahs.length - 1;
          if (ayahCompleted) {
            _cursorAyahIdx = (outcome.ayahIdx + 1).clamp(0, _pageAyahs.length);
            _cursorWordIdx = 0;
          } else {
            _cursorAyahIdx = outcome.ayahIdx;
            _cursorWordIdx = revealed;
          }
          onWordRecited?.call(
            pair.$1,
            pair.$2,
            revealed,
            totalWords,
            isLastOnPage,
          );
        } else {
          onMistake?.call(
            QuranRecitationMistake(
              surah: pair.$1,
              ayah: pair.$2,
              wordIndex: outcome.wordIdx,
              expectedText: outcome.expectedText,
              spokenText: outcome.spokenText,
              isAyahStartError: outcome.isAyahStartError,
            ),
          );
        }
      } else {
        // Non-confirmed partial token: wait for next partial/final update
        tIdx++;
      }
    }
  }

  void _handleStatus(String status) {
    if (status == 'listening') {
      _isListening = true;
      notifyListeners();
      return;
    }
    if (status == 'notListening' || status == 'done') {
      _isListening = false;
      notifyListeners();
      if (_shouldKeepListening) {
        _scheduleAutoRestart(delayMs: 80);
      }
    }
  }

  void _handleError(SpeechRecognitionError error) {
    _isListening = false;
    if (_shouldKeepListening && !error.permanent) {
      _scheduleAutoRestart(delayMs: 120);
      return;
    }
    if (error.errorMsg == 'error_permission') {
      _shouldKeepListening = false;
      _errorMessage = 'يرجى السماح بصلاحية الميكروفون من إعدادات التطبيق.';
    } else if (_shouldKeepListening) {
      _scheduleAutoRestart(delayMs: 350);
    }
    notifyListeners();
  }

  void _scheduleAutoRestart({int delayMs = 150}) {
    _restartTimer?.cancel();
    _restartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!_shouldKeepListening) return;
      if (_useNativeAndroidBridge) {
        if (!_isListening) {
          unawaited(_beginListenPass());
        }
      } else if (!_speech.isListening) {
        unawaited(_beginListenPass());
      }
    });
  }

  void setSingleAyahGate(bool enabled) {
    if (_singleAyahVoiceGate == enabled) return;
    _singleAyahVoiceGate = enabled;
    if (_shouldKeepListening && _usingTilawa) {
      unawaited(_startTilawaSessionForCurrentCursor());
    }
  }

  void setTrackingOnlyNoMistakes(bool enabled) {
    if (_trackingOnlyNoMistakes == enabled) return;
    _trackingOnlyNoMistakes = enabled;
    if (enabled) {
      _lockedMistake = null;
      _lockedMistakeAt = null;
      _activeTilawaMistakes.clear();
      _redWordsAt.clear();
    }
    if (_shouldKeepListening && _usingTilawa) {
      unawaited(_startTilawaSessionForCurrentCursor());
    }
  }

  void setStrictHoldOnMistake(bool strict) {
    final changed = _strictHoldOnMistake != strict;
    _strictHoldOnMistake = strict;
    if (!strict) {
      _lockedMistake = null;
      _lockedMistakeAt = null;
    }
    if (changed && _shouldKeepListening && _usingTilawa) {
      unawaited(_startTilawaSessionForCurrentCursor());
    }
  }

  /// Switches between the fast Lite (25 MB) and Full (68 MB) Tilawa model.
  Future<void> setHighAccuracyModel(bool highAccuracy) async {
    if (_useHighAccuracyModel == highAccuracy) return;
    _useHighAccuracyModel = highAccuracy;
    if (_shouldKeepListening && _usingTilawa) {
      await stopListening();
    }
    final old = _tilawa;
    _tilawa = null;
    _warmUpFuture = null;
    if (old != null) {
      try {
        await old.dispose();
      } catch (_) {}
    }
  }

  /// Pre-loads the offline Tilawa ONNX model & index in the background so
  /// tapping the mic starts listening immediately with zero cold-start delay.
  Future<void> warmUp({bool? highAccuracy}) async {
    if (highAccuracy != null && _useHighAccuracyModel != highAccuracy) {
      await setHighAccuracyModel(highAccuracy);
    }
    await _ensureTilawaInitialized(silent: true);
  }

  Future<Tilawa?> _ensureTilawaInitialized({bool silent = false}) {
    if (_tilawa != null) return Future.value(_tilawa);
    if (_warmUpFuture != null) return _warmUpFuture!;

    final tier = _useHighAccuracyModel ? TilawaTier.full : TilawaTier.lite;
    final threads = _useHighAccuracyModel ? 4 : 2;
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
                        ? (_useHighAccuracyModel
                              ? 'تحميل نموذج الدقة العالية'
                              : 'تحميل نموذج التلاوة السريع')
                        : 'تجهيز فهرس القرآن';
                    transcriptNotifier.value = '$stageLabel ($pct%)...';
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

  Future<bool> _tryStartTilawa() async {
    try {
      _tilawa ??= await _ensureTilawaInitialized(silent: false);
      if (_tilawa == null) {
        transcriptNotifier.value = '';
        return false;
      }
      if (!_shouldKeepListening) {
        _isInitializing = false;
        notifyListeners();
        return true;
      }
      _usingTilawa = true;
      _isAvailable = true;
      _isInitializing = false;
      transcriptNotifier.value = 'استمع الآن — ابدأ القراءة...';
      await _startTilawaSessionForCurrentCursor();
      return true;
    } on TilawaException catch (e) {
      debugPrint('Tilawa unavailable (${e.name}: ${e.message}), falling back.');
      if (e.name == 'MicrophoneError' && e.detail == 'denied') {
        _isInitializing = false;
        _shouldKeepListening = false;
        _errorMessage = 'يرجى السماح بصلاحية الميكروفون لبدء التسميع.';
        notifyListeners();
        return true;
      }
      transcriptNotifier.value = '';
      return false;
    } catch (e) {
      debugPrint('Tilawa init error: $e, falling back.');
      transcriptNotifier.value = '';
      return false;
    }
  }

  Future<void> _stopTilawaSessionOnly() async {
    final mic = _tilawaMic;
    final sub = _tilawaEventSub;
    final sess = _tilawaSession;
    _tilawaMic = null;
    _tilawaEventSub = null;
    _tilawaSession = null;
    _activeTilawaMistakes.clear();
    _redWordsAt.clear();
    _lockedMistake = null;
    _lockedMistakeAt = null;
    _backtrackCandidateAyahIdx = null;
    _backtrackHits = 0;
    try {
      await mic?.stop();
    } catch (_) {}
    await sub?.cancel();
    try {
      await sess?.dispose();
    } catch (_) {}
  }

  Future<void> _startTilawaSessionForCurrentCursor() async {
    final tilawa = _tilawa;
    if (tilawa == null || !_shouldKeepListening || _pageAyahs.isEmpty) return;

    await _stopTilawaSessionOnly();

    final safeIdx = _cursorAyahIdx.clamp(0, _pageAyahs.length - 1);
    final startSurah = _pageAyahs[safeIdx].$1;
    final startAyah = _pageAyahs[safeIdx].$2;
    int endAyah = startAyah;
    if (!_singleAyahVoiceGate) {
      for (int i = safeIdx; i < _pageAyahs.length; i++) {
        if (_pageAyahs[i].$1 != startSurah) break;
        endAyah = _pageAyahs[i].$2;
      }
    }

    // Keep one continuous session across the surah's ayahs on this page (zero
    // mic restart lag between ayahs), while our Dart cursor lock enforces strict
    // sequential ayah-by-ayah progression.
    // Tracking-only mode sets `pronunciation: null` for pure word tracking
    // without errors; Fast Review checks core word/harakat basics only.
    final Pronunciation? pronunciationPolicy = _trackingOnlyNoMistakes
        ? null
        : (_strictHoldOnMistake
              ? Pronunciation.all
              : const Pronunciation.only([
                  'wrong_word',
                  'short_vowel',
                  'missing_shadda',
                ]));
    final session = await tilawa.startMemorization(
      Passage(surah: startSurah, fromAyah: startAyah, toAyah: endAyah),
      policy: SessionPolicy(
        confirm: Confirm.nextWord,
        minConfidence: 0.6,
        countSelfCorrections: false,
        pronunciation: pronunciationPolicy,
      ),
    );
    _tilawaSession = session;
    _tilawaEventSub = session.events.listen(
      _handleTilawaEvent,
      onError: (Object err) {
        if (!_shouldKeepListening) return;
        _isListening = false;
        _errorMessage = err is TilawaException
            ? err.message
            : 'توقف محرك التلاوة مؤقتاً — أعد المحاولة.';
        notifyListeners();
      },
    );

    final mic = await session.listen();
    _tilawaMic = mic;
    _isListening = true;
    _errorMessage = null;
    soundLevelNotifier.value = 0.45;
    notifyListeners();
  }

  void _handleTilawaEvent(TilawaEvent event) {
    if (!_shouldKeepListening) return;

    switch (event) {
      case PositionEvent p:
        final wordRef = p.observed.firstOrNull?.word;
        if (wordRef == null) return;
        final ayahIdx = _pageAyahs.indexWhere(
          (e) => e.$1 == wordRef.surah && e.$2 == wordRef.ayah,
        );
        if (ayahIdx < 0) return;

        // 1) Navigation rule:
        //    - Forward: NEVER jump to future ayahs until the current ayah reaches its final word.
        //    - Backward: Allow smooth return to an earlier ayah when the reader starts
        //      at its opening (word <= 2) OR confirms 2 consecutive words in it (prevents
        //      accidental 1-word similarity jumps).
        if (ayahIdx > _cursorAyahIdx) {
          _backtrackCandidateAyahIdx = null;
          _backtrackHits = 0;
          final prevTotal = _pageReadableWords[_cursorAyahIdx].length;
          final atEndOfCurrentAyah =
              _cursorWordIdx >= (prevTotal - 1).clamp(0, prevTotal);
          final canAdvanceToNextAyah =
              !_singleAyahVoiceGate &&
              ayahIdx == _cursorAyahIdx + 1 &&
              atEndOfCurrentAyah &&
              (!_strictHoldOnMistake || _lockedMistake == null);
          if (!canAdvanceToNextAyah) {
            return;
          }
          // Ensure the final word of the completed ayah is revealed cleanly.
          if (_cursorWordIdx < prevTotal) {
            final prevPair = _pageAyahs[_cursorAyahIdx];
            onWordRecited?.call(
              prevPair.$1,
              prevPair.$2,
              prevTotal,
              prevTotal,
              false,
            );
          }
        } else if (ayahIdx < _cursorAyahIdx) {
          if (wordRef.word <= 2) {
            _backtrackCandidateAyahIdx = null;
            _backtrackHits = 0;
          } else {
            if (_backtrackCandidateAyahIdx == ayahIdx) {
              _backtrackHits++;
            } else {
              _backtrackCandidateAyahIdx = ayahIdx;
              _backtrackHits = 1;
            }
            if (_backtrackHits < 2) {
              return;
            }
            _backtrackCandidateAyahIdx = null;
            _backtrackHits = 0;
          }
        } else {
          _backtrackCandidateAyahIdx = null;
          _backtrackHits = 0;
        }

        // 2) Strict Correction Hold (only when _strictHoldOnMistake == true)
        if (_strictHoldOnMistake && _lockedMistake != null) {
          final lm = _lockedMistake!;
          final heldLongEnough =
              _lockedMistakeAt != null &&
              DateTime.now().difference(_lockedMistakeAt!).inMilliseconds >=
                  600;
          final isMistakenWordOrNext =
              wordRef.surah == lm.surah &&
              wordRef.ayah == lm.ayah &&
              (wordRef.word == lm.wordIndex + 1 ||
                  wordRef.word == lm.wordIndex + 2);
          if (!isMistakenWordOrNext || !heldLongEnough) {
            return;
          }
          _lockedMistake = null;
          _lockedMistakeAt = null;
          onMistakeResolved?.call(lm.surah, lm.ayah, lm.wordIndex);
        }

        final readableWords = _pageReadableWords[ayahIdx];
        final totalWords = readableWords.length;
        if (totalWords == 0) return;

        final wordIdx0 = (wordRef.word - 1).clamp(0, totalWords - 1);
        final redKey = '${wordRef.surah}:${wordRef.ayah}:$wordIdx0';
        final flaggedAt = _redWordsAt[redKey];
        final returnedToWord =
            ayahIdx < _cursorAyahIdx || wordIdx0 < _cursorWordIdx;
        if (flaggedAt != null &&
            returnedToWord &&
            DateTime.now().difference(flaggedAt).inMilliseconds >= 650) {
          _redWordsAt.remove(redKey);
          onMistakeResolved?.call(wordRef.surah, wordRef.ayah, wordIdx0);
        }

        final revealedCount = wordRef.word.clamp(1, totalWords);
        final ayahCompleted = revealedCount >= totalWords;
        final isLastOnPage = ayahCompleted && ayahIdx == _pageAyahs.length - 1;

        if (ayahCompleted && !_singleAyahVoiceGate) {
          _cursorAyahIdx = (ayahIdx + 1).clamp(0, _pageAyahs.length);
          _cursorWordIdx = 0;
        } else {
          _cursorAyahIdx = ayahIdx;
          _cursorWordIdx = ayahCompleted ? totalWords : revealedCount;
        }

        final startSlice = (revealedCount - 4).clamp(0, totalWords);
        transcriptNotifier.value = readableWords
            .sublist(startSlice, revealedCount)
            .join(' ');

        onWordRecited?.call(
          wordRef.surah,
          wordRef.ayah,
          revealedCount,
          totalWords,
          isLastOnPage,
        );

        // Only restart session if the page transitions into a DIFFERENT surah
        if (ayahCompleted &&
            !_singleAyahVoiceGate &&
            !isLastOnPage &&
            _cursorAyahIdx < _pageAyahs.length &&
            _pageAyahs[_cursorAyahIdx].$1 != wordRef.surah) {
          unawaited(_startTilawaSessionForCurrentCursor());
        }
        break;

      case CheckerEvent m:
        if (_trackingOnlyNoMistakes) return;
        if (m.state == 'resolved') {
          final removed = _activeTilawaMistakes.remove(m.id);
          if (removed != null) {
            if (_lockedMistake != null &&
                _lockedMistake!.surah == removed.surah &&
                _lockedMistake!.ayah == removed.ayah &&
                _lockedMistake!.wordIndex == removed.wordIndex) {
              _lockedMistake = null;
              _lockedMistakeAt = null;
            }
            onMistakeResolved?.call(
              removed.surah,
              removed.ayah,
              removed.wordIndex,
            );
          }
          return;
        }
        if (!_strictHoldOnMistake &&
            _isTajweedOrMaddErrorClass(m.errorClass)) {
          _activeTilawaMistakes.remove(m.id);
          return;
        }
        final isTashkeelClass =
            m.errorClass == 'short_vowel' || m.errorClass == 'missing_shadda';
        final acceptUncertainTashkeel =
            _strictHoldOnMistake &&
            isTashkeelClass &&
            m.state == 'uncertain' &&
            m.confidence >= 0.35;
        final acceptUncertainWrongWord =
            m.errorClass == 'wrong_word' &&
            m.state == 'uncertain' &&
            m.confidence >= 0.45;
        if (m.state == 'uncertain' &&
            !acceptUncertainTashkeel &&
            !acceptUncertainWrongWord) {
          _activeTilawaMistakes.remove(m.id);
          return;
        }
        if (m.state != 'confirmed' &&
            !m.due &&
            !acceptUncertainTashkeel &&
            !acceptUncertainWrongWord) {
          return;
        }

        final loc = m.location;
        if (_cursorAyahIdx < 0 || _cursorAyahIdx >= _pageAyahs.length) return;
        final locAyahIdx = _pageAyahs.indexWhere(
          (e) => e.$1 == loc.surah && e.$2 == loc.ayah,
        );
        // Never allow CheckerEvent from future unread ayahs; allow current or earlier ayahs.
        if (locAyahIdx < 0 || locAyahIdx > _cursorAyahIdx) return;

        final readable = QuranWordTokenHelper.getReadableUthmaniWords(
          loc.surah,
          loc.ayah,
        );
        if (readable.isEmpty) return;

        final wordIdx = (loc.word - 1).clamp(0, readable.length - 1);
        if (locAyahIdx == _cursorAyahIdx && wordIdx > _cursorWordIdx + 1) return;
        final expectedText = readable[wordIdx];
        final (errorTitle, spokenLabel, isPronunciation) = _describeTilawaError(
          m,
        );

        final mistake = QuranRecitationMistake(
          surah: loc.surah,
          ayah: loc.ayah,
          wordIndex: wordIdx,
          expectedText: expectedText,
          spokenText: spokenLabel,
          errorTitle: errorTitle,
          isPronunciationError: isPronunciation,
          isAyahStartError:
              wordIdx == 0 &&
              (m.errorClass == 'wrong_word' ||
                  m.errorClass == 'skipped_passage'),
        );
        _activeTilawaMistakes[m.id] = mistake;
        _redWordsAt['${loc.surah}:${loc.ayah}:$wordIdx'] = DateTime.now();
        if (_strictHoldOnMistake) {
          _lockedMistake = mistake;
          _lockedMistakeAt = DateTime.now();
        }
        onMistake?.call(mistake);
        break;

      default:
        break;
    }
  }

  static bool _isTajweedOrMaddErrorClass(String errorClass) {
    return errorClass == 'madd_natural' ||
        errorClass == 'ghunna' ||
        errorClass == 'qalqalah' ||
        errorClass == 'tafkheem' ||
        errorClass.startsWith('consonant_');
  }

  static String _formatArabicVowel(String? code) {
    return switch (code) {
      'a' => 'فتحة',
      'i' => 'كسرة',
      'u' => 'ضمة',
      'A' => 'ألف مد',
      'I' => 'ياء مد',
      'U' => 'واو مد',
      _ => code ?? '',
    };
  }

  static (String expVowel, String obsVowel)? _extractDifferingVowel(
    String? expected,
    String? observed,
  ) {
    if (expected == null || observed == null) return null;
    if (expected.length == observed.length) {
      for (int i = 0; i < expected.length; i++) {
        if (expected[i] != observed[i] &&
            'aiuAIU'.contains(expected[i]) &&
            'aiuAIU'.contains(observed[i])) {
          return (
            _formatArabicVowel(expected[i]),
            _formatArabicVowel(observed[i]),
          );
        }
      }
      return null;
    }
    // Different lengths: find first mismatched short-vowel slot from either end
    int i = 0;
    while (i < expected.length &&
        i < observed.length &&
        expected[i] == observed[i]) {
      i++;
    }
    if (i < expected.length &&
        i < observed.length &&
        'aiuAIU'.contains(expected[i]) &&
        'aiuAIU'.contains(observed[i])) {
      return (_formatArabicVowel(expected[i]), _formatArabicVowel(observed[i]));
    }
    return null;
  }

  (String title, String detail, bool isPronunciation) _describeTilawaError(
    CheckerEvent m,
  ) {
    final diffVowel = m.errorClass == 'short_vowel'
        ? _extractDifferingVowel(m.expected, m.observed)
        : null;
    return switch (m.errorClass) {
      'short_vowel' => (
        'خطأ في التشكيل (الحركة)',
        diffVowel != null
            ? 'المطلوب (${diffVowel.$1}) والمقروء (${diffVowel.$2})'
            : 'حركة غير صحيحة',
        true,
      ),
      'missing_shadda' => ('خطأ في التشكيل: الشدة', 'ترك تشديد الحرف', true),
      'madd_natural' => ('خطأ تجويد: المد', 'تقصير زمن المد', true),
      'ghunna' => ('خطأ تجويد: الغنة', 'نقص أو ترك الغنة', true),
      'qalqalah' => ('خطأ تجويد: القلقلة', 'ترك القلقلة', true),
      'tafkheem' => ('خطأ تجويد: التفخيم', 'ترقيق حرف مفخم', true),
      'consonant_h_ha' ||
      'consonant_ain_hamza' ||
      'consonant_sad_sin' ||
      'consonant_dad_dal' ||
      'consonant_ta_ta' ||
      'consonant_qaf_kaf' ||
      'consonant_dhal_zay' ||
      'consonant_tha_sin' => (
        'خطأ تجويد: مخرج الحرف',
        'التباس في مخرج الحرف',
        true,
      ),
      'omitted_word' => ('كلمة ناقصة', 'تم تجاوز الكلمة', false),
      'added_word' => ('كلمة زائدة', 'زيادة كلمة غير موجودة', false),
      'skipped_passage' => ('تجاوز موضع', 'تم تخطي آيات أو كلمات', false),
      'wrong_word' => ('كلمة غير مطابقة', 'نطق مختلف عن الكلمة الصحيحة', false),
      _ => ('تنبيه تلاوة', m.observed ?? m.errorClass, false),
    };
  }

  Future<void> triggerErrorVibration() async {
    if (_useNativeAndroidBridge) {
      try {
        await _androidSpeechChannel.invokeMethod<void>('vibrateError');
        return;
      } catch (_) {}
    }
    await HapticFeedback.heavyImpact();
  }

  Future<void> stopListening() async {
    _shouldKeepListening = false;
    _restartTimer?.cancel();
    _isListening = false;
    _isInitializing = false;
    soundLevelNotifier.value = 0.0;
    transcriptNotifier.value = '';
    try {
      if (_usingTilawa) {
        await _stopTilawaSessionOnly();
      } else if (_useNativeAndroidBridge) {
        await _androidSpeechChannel.invokeMethod<void>('stopListening');
      } else {
        await _speech.stop();
      }
    } catch (_) {}
    notifyListeners();
  }

  int get currentPage => _currentPage;
  bool get currentIsTajweed => _isTajweed;

  @override
  void dispose() {
    _restartTimer?.cancel();
    _androidEventSub?.cancel();
    unawaited(_stopTilawaSessionOnly());
    unawaited(_tilawa?.dispose() ?? Future.value());
    soundLevelNotifier.dispose();
    transcriptNotifier.dispose();
    if (_useNativeAndroidBridge) {
      unawaited(_androidSpeechChannel.invokeMethod<void>('cancel'));
    } else {
      _speech.cancel();
    }
    super.dispose();
  }
}
