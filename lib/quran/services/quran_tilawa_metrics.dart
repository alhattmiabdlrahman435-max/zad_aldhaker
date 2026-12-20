import 'package:flutter/foundation.dart';

/// Per-event Dart-side latency & inter-event cadence breakdown for voice
/// recitation tracking. Does not fabricate native capture/recognition timings
/// that are not exposed by the underlying SDK.
class TrackingLatencySample {
  final int sessionGeneration;
  final int sequenceId;
  final double audioTimeMs;
  final int interEventDeltaUs;
  final int dartHandleUs;
  final int resolveUs;
  final int snapshotUs;
  final int uiHandlerUs;
  final int? audioToDartLagUs;

  const TrackingLatencySample({
    required this.sessionGeneration,
    required this.sequenceId,
    required this.audioTimeMs,
    required this.interEventDeltaUs,
    required this.dartHandleUs,
    required this.resolveUs,
    required this.snapshotUs,
    required this.uiHandlerUs,
    this.audioToDartLagUs,
  });

  // Compatibility getters for existing tests; map to true Dart-side fields.
  int get positionResolutionUs => resolveUs;
  int get snapshotUpdateUs => snapshotUs;
  int get uiHighlightUs => uiHandlerUs;
  int get endToEndUs => dartHandleUs;
}

/// Single diagnostic log entry recorded only when Debug Diagnostics is enabled.
class TrackingDiagEntry {
  final DateTime timestamp;
  final int sessionGeneration;
  final int sequenceId;
  final String category;
  final String detail;

  const TrackingDiagEntry({
    required this.timestamp,
    required this.sessionGeneration,
    required this.sequenceId,
    required this.category,
    required this.detail,
  });

  String formatLine() =>
      '[${timestamp.toIso8601String()}] gen=$sessionGeneration seq=$sequenceId '
      '$category: $detail';
}

/// Debug-only, zero-overhead-when-off diagnostics state & log exporter.
class QuranTrackingDiagnostics {
  final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> revisionNotifier = ValueNotifier<int>(0);

  String lastTilawaState = 'idle';
  String lastPositionSummary = '—';
  String lastCheckerSummary = '—';
  String lastRejectionReason = '—';

  final List<TrackingDiagEntry> _entries = <TrackingDiagEntry>[];
  static const int _maxEntries = 150;

  bool get enabled => kDebugMode && enabledNotifier.value;
  List<TrackingDiagEntry> get entries => List.unmodifiable(_entries);

  void setEnabled(bool value) {
    if (!kDebugMode) return;
    if (enabledNotifier.value == value) return;
    enabledNotifier.value = value;
    _bump();
  }

  void recordPosition({
    required int sessionGen,
    required int seqId,
    required String rawState,
    required String summary,
  }) {
    if (!enabled) return;
    lastTilawaState = rawState;
    lastPositionSummary = summary;
    _push(sessionGen, seqId, 'POS', '$rawState $summary');
  }

  void recordPositionAccepted({
    required int sessionGen,
    required int seqId,
    required String summary,
  }) {
    if (!enabled) return;
    _push(sessionGen, seqId, 'POS(ACCEPTED)', summary);
  }

  void recordChecker({
    required int sessionGen,
    required String summary,
  }) {
    if (!enabled) return;
    lastCheckerSummary = summary;
    _push(sessionGen, -1, 'CHK', summary);
  }

  void recordCheckerAccepted({
    required int sessionGen,
    required String summary,
  }) {
    if (!enabled) return;
    _push(sessionGen, -1, 'CHK(ACCEPTED)', summary);
  }

  void recordRejection({
    required int sessionGen,
    required int seqId,
    required String reason,
    required String detail,
  }) {
    if (!enabled) return;
    lastRejectionReason = reason;
    _push(sessionGen, seqId, 'REJ($reason)', detail);
  }

  void clear() {
    lastTilawaState = 'idle';
    lastPositionSummary = '—';
    lastCheckerSummary = '—';
    lastRejectionReason = '—';
    _entries.clear();
    _bump();
  }

  String exportLogText({TrackingLatencySample? latestLatency}) {
    final buf = StringBuffer()
      ..writeln('=== Zad Al-Dhaker Recitation Tracking Diagnostics (DEBUG) ===')
      ..writeln('Generated: ${DateTime.now().toIso8601String()}')
      ..writeln('Last Tilawa State: $lastTilawaState')
      ..writeln('Last PositionEvent: $lastPositionSummary')
      ..writeln('Last CheckerEvent: $lastCheckerSummary')
      ..writeln('Last Rejection: $lastRejectionReason');
    if (latestLatency != null) {
      final lagPart = latestLatency.audioToDartLagUs != null
          ? ', audioLag=${latestLatency.audioToDartLagUs}'
          : '';
      buf.writeln(
        'Latest Dart Metrics (us): delta=${latestLatency.interEventDeltaUs}, '
        'dart=${latestLatency.dartHandleUs}, '
        'resolve=${latestLatency.resolveUs}, '
        'snap=${latestLatency.snapshotUs}, '
        'ui=${latestLatency.uiHandlerUs}$lagPart',
      );
    }
    buf.writeln('--- Events (${_entries.length}) ---');
    for (final e in _entries) {
      buf.writeln(e.formatLine());
    }
    return buf.toString();
  }

  void _push(int gen, int seq, String cat, String detail) {
    if (_entries.length >= _maxEntries) _entries.removeAt(0);
    _entries.add(
      TrackingDiagEntry(
        timestamp: DateTime.now(),
        sessionGeneration: gen,
        sequenceId: seq,
        category: cat,
        detail: detail,
      ),
    );
    _bump();
  }

  void _bump() => revisionNotifier.value = revisionNotifier.value + 1;
}

/// Lightweight ring-buffer collector for Batch 4 tracking performance metrics.
class QuranTilawaMetrics {
  final QuranTrackingDiagnostics diagnostics = QuranTrackingDiagnostics();
  final List<TrackingLatencySample> _samples = <TrackingLatencySample>[];
  static const int _maxSamples = 40;

  List<TrackingLatencySample> get samples => List.unmodifiable(_samples);
  TrackingLatencySample? get latest => _samples.isEmpty ? null : _samples.last;

  void record(TrackingLatencySample sample) {
    if (_samples.length >= _maxSamples) {
      _samples.removeAt(0);
    }
    _samples.add(sample);
    if (diagnostics.enabled) {
      diagnostics.revisionNotifier.value = diagnostics.revisionNotifier.value + 1;
    }
  }

  void clear() {
    _samples.clear();
    diagnostics.clear();
  }
}
