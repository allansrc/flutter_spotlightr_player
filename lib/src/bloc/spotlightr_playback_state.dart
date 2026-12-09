import 'package:equatable/equatable.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';

/// What the app's controls show. Empty until the page reports a player, and
/// then the controls replace Spotlightr's own.
class SpotlightrPlaybackState extends Equatable {
  const SpotlightrPlaybackState({
    this.hasControls = false,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.rate = 1,
    this.chapters = const [],
  });

  /// Whether the page reported a player, so the app draws the controls.
  final bool hasControls;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final double rate;

  /// Sorted by start. Empty when the video has none, or until they are read.
  final List<SpotlightrChapter> chapters;

  /// Played to the end, so the play button starts over.
  bool get hasEnded =>
      !isPlaying &&
      duration > Duration.zero &&
      position >= duration - const Duration(milliseconds: 500);

  /// Index in [chapters] of the chapter being played, or `null`.
  int? get chapterIndex {
    int? index;
    for (var i = 0; i < chapters.length; i++) {
      if (chapters[i].start <= position) index = i;
    }
    return index ?? (chapters.isEmpty ? null : 0);
  }

  SpotlightrChapter? get chapter {
    final index = chapterIndex;
    return index == null ? null : chapters[index];
  }

  SpotlightrPlaybackState copyWith({
    bool? hasControls,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    double? rate,
    List<SpotlightrChapter>? chapters,
  }) => SpotlightrPlaybackState(
    hasControls: hasControls ?? this.hasControls,
    isPlaying: isPlaying ?? this.isPlaying,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    rate: rate ?? this.rate,
    chapters: chapters ?? this.chapters,
  );

  @override
  List<Object> get props => [
    hasControls,
    isPlaying,
    position,
    duration,
    rate,
    chapters,
  ];
}
