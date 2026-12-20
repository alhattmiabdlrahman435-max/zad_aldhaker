import '../services/quran_review_controller.dart';

/// Lifecycle & tracking state of the live Quran voice recitation session.
enum RecitationTrackingState {
  idle,
  initializing,
  acquiring,
  tracking,
  ambiguousHold,
  mistakeHold,
  paused,
  stopped,
  error,
}

/// Immutable coordinate inside the 604-page Mushaf.
class RecitationPosition {
  final int page;
  final int surah;
  final int ayah;
  final int wordIndex;

  const RecitationPosition({
    required this.page,
    required this.surah,
    required this.ayah,
    required this.wordIndex,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecitationPosition &&
          page == other.page &&
          surah == other.surah &&
          ayah == other.ayah &&
          wordIndex == other.wordIndex;

  @override
  int get hashCode => Object.hash(page, surah, ayah, wordIndex);
}

/// Single Source of Truth snapshot for live recitation tracking.
/// Independent from historical memorization/mastery persistence.
class RecitationTrackingSnapshot {
  final int sessionGeneration;
  final int sequenceId;
  final RecitationTrackingState trackingState;
  final int currentPage;
  final int surah;
  final int ayah;
  final int wordIndex;
  final double confidence;
  final QuranRecitationMistake? activeMistake;
  final RecitationPosition? lastConfirmedPosition;

  const RecitationTrackingSnapshot({
    required this.sessionGeneration,
    required this.sequenceId,
    required this.trackingState,
    required this.currentPage,
    required this.surah,
    required this.ayah,
    required this.wordIndex,
    required this.confidence,
    this.activeMistake,
    this.lastConfirmedPosition,
  });

  static const RecitationTrackingSnapshot initial = RecitationTrackingSnapshot(
    sessionGeneration: 0,
    sequenceId: 0,
    trackingState: RecitationTrackingState.idle,
    currentPage: 1,
    surah: 1,
    ayah: 1,
    wordIndex: 0,
    confidence: 0.0,
  );

  RecitationTrackingSnapshot copyWith({
    int? sessionGeneration,
    int? sequenceId,
    RecitationTrackingState? trackingState,
    int? currentPage,
    int? surah,
    int? ayah,
    int? wordIndex,
    double? confidence,
    QuranRecitationMistake? activeMistake,
    bool clearActiveMistake = false,
    RecitationPosition? lastConfirmedPosition,
    bool clearLastConfirmedPosition = false,
  }) {
    return RecitationTrackingSnapshot(
      sessionGeneration: sessionGeneration ?? this.sessionGeneration,
      sequenceId: sequenceId ?? this.sequenceId,
      trackingState: trackingState ?? this.trackingState,
      currentPage: currentPage ?? this.currentPage,
      surah: surah ?? this.surah,
      ayah: ayah ?? this.ayah,
      wordIndex: wordIndex ?? this.wordIndex,
      confidence: confidence ?? this.confidence,
      activeMistake:
          clearActiveMistake ? null : (activeMistake ?? this.activeMistake),
      lastConfirmedPosition: clearLastConfirmedPosition
          ? null
          : (lastConfirmedPosition ?? this.lastConfirmedPosition),
    );
  }
}
