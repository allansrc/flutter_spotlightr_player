import 'package:equatable/equatable.dart';

/// Texts of the player's controls, for tooltips, screen readers and panels.
class SpotlightrPlayerLabels extends Equatable {
  const SpotlightrPlayerLabels({
    this.play = 'Play',
    this.pause = 'Pause',
    this.replay = 'Replay',
    this.skipBackward = 'Back 10 seconds',
    this.skipForward = 'Forward 10 seconds',
    this.enterFullscreen = 'Fullscreen',
    this.exitFullscreen = 'Exit fullscreen',
    this.settings = 'Settings',
    this.chapters = 'Chapters',
    this.playbackSpeed = 'Playback speed',
    this.normalSpeed = 'Normal',
    this.close = 'Close',
    this.errorMessage = 'The video could not be loaded.',
    this.retry = 'Retry',
  });

  final String play;
  final String pause;
  final String replay;
  final String skipBackward;
  final String skipForward;
  final String enterFullscreen;
  final String exitFullscreen;
  final String settings;
  final String chapters;
  final String playbackSpeed;

  /// Name of the 1x speed.
  final String normalSpeed;

  /// Label of the button that closes the chapters and settings panels.
  final String close;

  /// Shown when the video cannot be loaded.
  final String errorMessage;

  /// Label of the retry button on the error view.
  final String retry;

  SpotlightrPlayerLabels copyWith({
    String? play,
    String? pause,
    String? replay,
    String? skipBackward,
    String? skipForward,
    String? enterFullscreen,
    String? exitFullscreen,
    String? settings,
    String? chapters,
    String? playbackSpeed,
    String? normalSpeed,
    String? close,
    String? errorMessage,
    String? retry,
  }) {
    return SpotlightrPlayerLabels(
      play: play ?? this.play,
      pause: pause ?? this.pause,
      replay: replay ?? this.replay,
      skipBackward: skipBackward ?? this.skipBackward,
      skipForward: skipForward ?? this.skipForward,
      enterFullscreen: enterFullscreen ?? this.enterFullscreen,
      exitFullscreen: exitFullscreen ?? this.exitFullscreen,
      settings: settings ?? this.settings,
      chapters: chapters ?? this.chapters,
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      normalSpeed: normalSpeed ?? this.normalSpeed,
      close: close ?? this.close,
      errorMessage: errorMessage ?? this.errorMessage,
      retry: retry ?? this.retry,
    );
  }

  @override
  List<Object> get props => [
    play,
    pause,
    replay,
    skipBackward,
    skipForward,
    enterFullscreen,
    exitFullscreen,
    settings,
    chapters,
    playbackSpeed,
    normalSpeed,
    close,
    errorMessage,
    retry,
  ];
}
