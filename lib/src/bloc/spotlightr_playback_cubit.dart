import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_state.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';

/// How far the skip buttons move the video, as Spotlightr's own do.
const spotlightrSkipStep = Duration(seconds: 10);

/// Speeds offered in the settings, the same as Spotlightr's.
const spotlightrPlaybackRates = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

/// Runs a script in the player's page.
typedef SpotlightrScriptRunner = Future<void> Function(String script);

/// Playback state for the app's controls, and the commands they send.
///
/// Commands update the state at once, so the controls answer before the page
/// confirms; the page's next report has the last word.
class SpotlightrPlaybackCubit extends Cubit<SpotlightrPlaybackState> {
  SpotlightrPlaybackCubit({required SpotlightrScriptRunner runScript})
    : _runScript = runScript,
      super(const SpotlightrPlaybackState());

  final SpotlightrScriptRunner _runScript;

  /// A new page is loading: the controls wait for its player.
  void reset() {
    if (!isClosed) emit(const SpotlightrPlaybackState());
  }

  void onReport(SpotlightrPlaybackReport report) {
    if (isClosed) return;
    emit(
      state.copyWith(
        hasControls: true,
        isPlaying: report.isPlaying,
        position: report.position,
        duration: report.duration,
        rate: report.rate,
      ),
    );
  }

  void onChapters(List<SpotlightrChapter> chapters) {
    if (isClosed) return;
    emit(state.copyWith(chapters: chapters));
  }

  void play() {
    if (isClosed) return;
    emit(
      state.copyWith(
        isPlaying: true,
        position: state.hasEnded ? Duration.zero : null,
      ),
    );
    unawaited(_runScript(spotlightrPlayScript));
  }

  void pause() {
    if (isClosed) return;
    emit(state.copyWith(isPlaying: false));
    unawaited(_runScript(spotlightrPauseScript));
  }

  void togglePlay() => state.isPlaying ? pause() : play();

  void seekTo(Duration position) {
    if (isClosed) return;
    final target = _clamp(position);
    emit(state.copyWith(position: target));
    unawaited(
      _runScript(
        spotlightrSeekScript(
          target.inMicroseconds / Duration.microsecondsPerSecond,
        ),
      ),
    );
  }

  void skipForward() => seekTo(state.position + spotlightrSkipStep);

  void skipBackward() => seekTo(state.position - spotlightrSkipStep);

  void setRate(double rate) {
    if (isClosed) return;
    emit(state.copyWith(rate: rate));
    unawaited(_runScript(spotlightrRateScript(rate)));
  }

  Duration _clamp(Duration position) {
    if (position < Duration.zero) return Duration.zero;
    if (state.duration > Duration.zero && position > state.duration) {
      return state.duration;
    }
    return position;
  }
}
