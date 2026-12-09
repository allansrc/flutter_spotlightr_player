import 'package:flutter/foundation.dart';

/// Texts of the player's controls, for tooltips, screen readers and panels.
@immutable
class SpotlightrPlayerLabels {
  const SpotlightrPlayerLabels({
    this.play = 'Play',
    this.pause = 'Pause',
    this.replay = 'Replay',
    this.skipBackward = 'Back 10 seconds',
    this.skipForward = 'Forward 10 seconds',
    this.enterFullscreen = 'Fullscreen',
    this.settings = 'Settings',
    this.chapters = 'Chapters',
    this.playbackSpeed = 'Playback speed',
    this.normalSpeed = 'Normal',
    this.close = 'Close',
  });

  final String play;
  final String pause;
  final String replay;
  final String skipBackward;
  final String skipForward;
  final String enterFullscreen;
  final String settings;
  final String chapters;
  final String playbackSpeed;

  /// Name of the 1x speed.
  final String normalSpeed;

  /// Label of the button that closes the chapters and settings panels.
  final String close;
}
