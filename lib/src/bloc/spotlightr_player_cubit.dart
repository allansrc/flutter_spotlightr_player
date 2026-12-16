import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_player_state.dart';

/// Asks the page whether the video is there. [strict] requires a player, not
/// only a loaded page.
typedef SpotlightrVideoProbe = Future<bool> Function({required bool strict});

/// How long the page may take to answer the [SpotlightrVideoProbe].
const spotlightrProbeTimeout = Duration(seconds: 5);

/// State of the Spotlightr player: loading, errors, fullscreen and pausing.
///
/// The widget keeps what needs the WebView and the navigator, and hands the
/// cubit callbacks for it, so the rules here do not depend on either.
class SpotlightrPlayerCubit extends Cubit<SpotlightrPlayerState> {
  SpotlightrPlayerCubit({
    required Uri embedUri,
    required Duration timeout,
    required SpotlightrVideoProbe probe,
    required void Function() reload,
    required Future<void> Function() pausePlayer,
    required Future<void> Function() exitPlayerFullscreen,
  }) : _embedUri = embedUri,
       _timeout = timeout,
       _probe = probe,
       _reload = reload,
       _pausePlayer = pausePlayer,
       _exitPlayerFullscreen = exitPlayerFullscreen,
       super(const SpotlightrPlayerState());

  Uri _embedUri;
  final Duration _timeout;
  final SpotlightrVideoProbe _probe;
  final void Function() _reload;
  final Future<void> Function() _pausePlayer;
  final Future<void> Function() _exitPlayerFullscreen;
  Timer? _timer;
  // Tells a probe started for an earlier load from one for the current load.
  var _load = 0;
  var _hasUnknownHttpError = false;
  var _hasRestarted = false;

  /// Starts the load timeout. Call it each time the page starts loading.
  void started() {
    _load++;
    _hasUnknownHttpError = false;
    _timer?.cancel();
    _timer = Timer(_timeout, () => unawaited(_check(failIfMissing: true)));
  }

  /// Only the video page itself counts: the player also loads trackers and
  /// other resources whose failure does not stop the video.
  void onLoadError(String? url) {
    final uri = Uri.tryParse(url ?? '');
    if (uri?.host == _embedUri.host && uri?.path == _embedUri.path) {
      _fail();
    }
  }

  void onHttpError(Uri? url) {
    if (url != null) {
      onLoadError(url.toString());
      return;
    }
    // iOS sends no URL, and the error may come from a frame inside the
    // player, so it only counts if no video shows up.
    _hasUnknownHttpError = true;
  }

  Future<void> onPageFinished() => _check(failIfMissing: _hasUnknownHttpError);

  void onReady() {
    if (isClosed || !state.isLoading) return;
    _timer?.cancel();
    // A later crash deserves a new reload.
    _hasRestarted = false;
    _set(state.copyWith(status: SpotlightrPlayerStatus.ready));
  }

  /// The system killed the web page, for instance to free memory, which leaves
  /// a black box. Loads it once more, and gives up if it dies again before
  /// the video shows.
  void onProcessTerminated() {
    if (isClosed || state.hasError) return;
    final closing = _closingFullscreen();
    if (_hasRestarted) {
      _timer?.cancel();
      _set(
        state.copyWith(
          status: SpotlightrPlayerStatus.error,
          fullscreen: closing,
        ),
      );
      return;
    }
    _hasRestarted = true;
    _set(
      state.copyWith(
        status: SpotlightrPlayerStatus.loading,
        fullscreen: closing,
      ),
    );
    _reload();
  }

  /// Retries loading the current video after an error.
  void retry() {
    if (isClosed || !state.hasError) return;
    _timer?.cancel();
    _hasRestarted = false;
    _set(state.copyWith(status: SpotlightrPlayerStatus.loading));
    _reload();
  }

  /// Switches to [embedUri] and reloads the player.
  void updateEmbedUri(Uri embedUri) {
    if (isClosed || embedUri == _embedUri) return;
    _embedUri = embedUri;
    _timer?.cancel();
    _hasRestarted = false;
    _set(
      state.copyWith(
        status: SpotlightrPlayerStatus.loading,
        fullscreen: _closingFullscreen(),
      ),
    );
    _reload();
  }

  /// The page asked for fullscreen.
  void onEnterFullscreenRequested() {
    if (isClosed || state.hasError || state.isFullscreen) return;
    // Spotlightr can ask for fullscreen when the phone rotates, even while
    // another screen is on top of this one.
    if (state.isCovered) {
      unawaited(_exitPlayerFullscreen());
      return;
    }
    _set(state.copyWith(fullscreen: SpotlightrFullscreen.open));
  }

  /// The page asked to leave fullscreen, or the route must go away.
  void onExitFullscreenRequested() {
    if (isClosed || state.hasError) return;
    _set(state.copyWith(fullscreen: _closingFullscreen()));
  }

  /// The fullscreen route is gone and the inline view may take the page back.
  void onFullscreenClosed() {
    if (isClosed) return;
    if (state.isFullscreen) {
      _set(state.copyWith(fullscreen: SpotlightrFullscreen.inline));
    }
    unawaited(_exitPlayerFullscreen());
  }

  /// A screen on top covers the player, unless that screen is its own
  /// fullscreen route.
  void setCovered({required bool isCovered}) {
    if (isClosed) return;
    final covered = isCovered && !state.isFullscreen;
    _set(state.copyWith(isCovered: covered));
    if (covered) pause();
  }

  void pause() {
    if (!isClosed) unawaited(_pausePlayer());
  }

  /// Cubit emits the first state even when it equals the initial one.
  void _set(SpotlightrPlayerState next) {
    if (next != state) emit(next);
  }

  SpotlightrFullscreen _closingFullscreen() =>
      state.fullscreen == SpotlightrFullscreen.open
      ? SpotlightrFullscreen.closing
      : state.fullscreen;

  Future<void> _check({required bool failIfMissing}) async {
    if (isClosed || !state.isLoading) return;
    final load = _load;
    final found = await _probeVideo();
    // The page may have been reloaded, or the player closed, in the meantime.
    if (isClosed || load != _load || !state.isLoading) return;
    if (found) {
      onReady();
    } else if (failIfMissing) {
      _fail();
    }
  }

  Future<bool> _probeVideo() async {
    try {
      return await _probe(
        strict: _hasUnknownHttpError,
      ).timeout(spotlightrProbeTimeout);
    } catch (_) {
      return false;
    }
  }

  void _fail() {
    if (isClosed || !state.isLoading) return;
    _timer?.cancel();
    _set(state.copyWith(status: SpotlightrPlayerStatus.error));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
