import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_state.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_player_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_player_state.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_controls.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_panels.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_fullscreen_page.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_labels.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_theme.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// How long the video page may take to load before an error is shown.
const spotlightrLoadTimeout = Duration(seconds: 15);

/// Without inline playback, iPhone hands the video to the native player. The
/// app's play button runs a script, not a tap in the page, so playback must
/// not wait for one.
@visibleForTesting
PlatformWebViewControllerCreationParams spotlightrControllerParams({
  required bool isWebKit,
}) => isWebKit
    ? WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const {},
      )
    : const PlatformWebViewControllerCreationParams();

/// Spotlightr's web player hosted in a WebView, with the app's controls drawn
/// over it. If the page's player cannot be reached, Spotlightr's own controls
/// stay instead.
///
/// Changing [embedUri] reloads the WebView automatically. Use
/// [spotlightrEmbedUriFrom] to build an embed URI from a watch link.
class SpotlightrPlayer extends StatefulWidget {
  const SpotlightrPlayer({
    super.key,
    required this.embedUri,
    @Deprecated('Use SpotlightrPlayerLabels.errorMessage instead.')
    this.errorMessage,
    @Deprecated('Use SpotlightrPlayerLabels.exitFullscreen instead.')
    this.exitFullscreenTooltip,
    this.labels = const SpotlightrPlayerLabels(),
    this.theme = const SpotlightrPlayerTheme(),
  });

  final Uri embedUri;

  /// Shown when the video cannot be loaded.
  @Deprecated('Use SpotlightrPlayerLabels.errorMessage instead.')
  final String? errorMessage;

  /// Label of the button that leaves fullscreen.
  @Deprecated('Use SpotlightrPlayerLabels.exitFullscreen instead.')
  final String? exitFullscreenTooltip;

  /// Texts of the controls.
  final SpotlightrPlayerLabels labels;

  final SpotlightrPlayerTheme theme;

  @override
  State<SpotlightrPlayer> createState() => _SpotlightrPlayerState();
}

class _SpotlightrPlayerState extends State<SpotlightrPlayer>
    with AutomaticKeepAliveClientMixin {
  /// Horizontal drags scrub the video; vertical ones still scroll the screen.
  static final _inlineGestures = <Factory<OneSequenceGestureRecognizer>>{
    Factory<OneSequenceGestureRecognizer>(HorizontalDragGestureRecognizer.new),
  };

  late final WebViewController _controller;
  // Created here, not by a BlocProvider: it needs this state's WebView.
  late final SpotlightrPlayerCubit _playerCubit;
  late final SpotlightrPlaybackCubit _playbackCubit;
  late final AppLifecycleListener _lifecycleListener;
  TransitionRoute<void>? _fullscreenRoute;
  // Chapters or settings: on top of this screen, but not covering the video.
  ModalBottomSheetRoute<void>? _panelRoute;

  // Both screens put the player in a list, which would otherwise dispose it on
  // scroll or on the relayout caused by rotation.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    _playbackCubit = SpotlightrPlaybackCubit(runScript: _runScript);
    _playerCubit = SpotlightrPlayerCubit(
      embedUri: widget.embedUri,
      timeout: spotlightrLoadTimeout,
      probe: _isVideoLoaded,
      reload: _startLoading,
      pausePlayer: () => _runScript(spotlightrPauseScript),
      exitPlayerFullscreen: () => _runScript(spotlightrExitFullscreenScript),
    );
    // The app can play audio in the background, so the video must be paused.
    _lifecycleListener = AppLifecycleListener(onPause: _playerCubit.pause);
    _startLoading();
  }

  // ignore: deprecated_member_use_from_same_package
  String get _errorMessage => widget.errorMessage ?? widget.labels.errorMessage;

  // ignore: deprecated_member_use_from_same_package
  String get _exitFullscreenTooltip =>
      // ignore: deprecated_member_use_from_same_package
      widget.exitFullscreenTooltip ?? widget.labels.exitFullscreen;

  @override
  void didUpdateWidget(covariant SpotlightrPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.embedUri != widget.embedUri) {
      _playerCubit.updateEmbedUri(widget.embedUri);
    }
    if (oldWidget.theme.backgroundColor != widget.theme.backgroundColor &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      unawaited(_controller.setBackgroundColor(widget.theme.backgroundColor));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateCovered();
  }

  void _updateCovered() {
    final isCurrent =
        (ModalRoute.isCurrentOf(context) ?? true) ||
        (_panelRoute?.isCurrent ?? false);
    final isTicking = TickerMode.valuesOf(context).enabled;
    _playerCubit.setCovered(isCovered: !isCurrent || !isTicking);
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    final route = _fullscreenRoute;
    if (route != null) {
      // The navigator cannot change while the tree is being torn down.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    unawaited(_release());
    super.dispose();
  }

  WebViewController _createController() {
    final controller =
        WebViewController.fromPlatformCreationParams(
            spotlightrControllerParams(
              isWebKit: WebViewPlatform.instance is WebKitWebViewPlatform,
            ),
          )
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..addJavaScriptChannel(
            spotlightrChannelName,
            onMessageReceived: _onBridgeMessage,
          )
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (_) => unawaited(_playerCubit.onPageFinished()),
              onWebResourceError: _onWebResourceError,
              onHttpError: (error) => _playerCubit.onHttpError(
                error.request?.uri ?? error.response?.uri,
              ),
              onNavigationRequest: (request) =>
                  isAllowedSpotlightrNavigation(request.url, widget.embedUri)
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent,
            ),
          );
    // webview_flutter_wkwebview does not implement setBackgroundColor on macOS.
    if (defaultTargetPlatform != TargetPlatform.macOS) {
      unawaited(controller.setBackgroundColor(widget.theme.backgroundColor));
    }
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setMediaPlaybackRequiresUserGesture(false));
    }
    return controller;
  }

  void _startLoading() {
    _playbackCubit.reset();
    _playerCubit.started();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await _controller.loadHtmlString(
        buildSpotlightrEmbedHtml(widget.embedUri),
        baseUrl: 'https://${widget.embedUri.host}/',
      );
    } catch (_) {
      _playerCubit.onLoadError(widget.embedUri.toString());
    }
  }

  void _onWebResourceError(WebResourceError error) {
    if (error.errorType == WebResourceErrorType.webContentProcessTerminated) {
      _playerCubit.onProcessTerminated();
    } else {
      _playerCubit.onLoadError(error.url);
    }
  }

  void _onBridgeMessage(JavaScriptMessage message) {
    final text = message.message;
    if (SpotlightrPlaybackReport.parse(text) case final report?) {
      _playbackCubit.onReport(report);
      return;
    }
    if (parseSpotlightrChapters(text) case final chapters?) {
      _playbackCubit.onChapters(chapters);
      return;
    }
    switch (SpotlightrBridgeMessage.parse(text)) {
      case SpotlightrBridgeMessage.ready:
        _playerCubit.onReady();
      case SpotlightrBridgeMessage.enterFullscreen:
        _playerCubit.onEnterFullscreenRequested();
      case SpotlightrBridgeMessage.exitFullscreen:
        _playerCubit.onExitFullscreenRequested();
      case null:
        break;
    }
  }

  Future<bool> _isVideoLoaded({required bool strict}) async {
    try {
      final result = await _controller.runJavaScriptReturningResult(
        strict ? spotlightrHasVideoScript : spotlightrFrameLoadedScript,
      );
      return result == 1 || result == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> _openFullscreen() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final route = MaterialPageRoute<void>(
      builder: (_) => SpotlightrFullscreenPage(
        returnsToPortrait: isPortrait,
        onCovered: _playerCubit.pause,
        exitTooltip: _exitFullscreenTooltip,
        playback: _playbackCubit,
        labels: widget.labels,
        theme: widget.theme,
        child: WebViewWidget(controller: _controller),
      ),
    );
    _fullscreenRoute = route;
    // The inline view must be gone before the same WebView is attached again.
    await WidgetsBinding.instance.endOfFrame;
    // Closed, or closed and opened again, while waiting for the frame.
    if (!identical(_fullscreenRoute, route)) return;
    if (!mounted ||
        _playerCubit.state.fullscreen != SpotlightrFullscreen.open) {
      _fullscreenRoute = null;
      return;
    }
    unawaited(navigator.push(route));
    // Completes after the exit transition, when the WebView is free again.
    await route.completed;
    if (identical(_fullscreenRoute, route)) _fullscreenRoute = null;
    if (!mounted) return;
    _playerCubit.onFullscreenClosed();
    // Another screen may have been on top of fullscreen when it was removed.
    // Checked after a frame, once this route's tickers are back on.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) _updateCovered();
  }

  void _closeFullscreen() {
    final route = _fullscreenRoute;
    final navigator = route?.navigator;
    if (route == null) return;
    if (navigator == null) {
      // Not pushed yet.
      _fullscreenRoute = null;
      _playerCubit.onFullscreenClosed();
    } else if (route.isCurrent) {
      navigator.pop();
    } else if (route.isActive) {
      navigator.removeRoute(route);
    }
  }

  Future<void> _openPanel(SpotlightrPanel panel) async {
    if (_panelRoute != null) return;
    final navigator = Navigator.of(context);
    final route = ModalBottomSheetRoute<void>(
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      builder: (sheetContext) =>
          BlocBuilder<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
            bloc: _playbackCubit,
            builder: (_, state) => SpotlightrPanelView(
              panel: panel,
              state: state,
              cubit: _playbackCubit,
              labels: widget.labels,
              closesOnChapter: true,
              onClose: () => Navigator.of(sheetContext).pop(),
            ),
          ),
    );
    _panelRoute = route;
    await navigator.push(route);
    if (identical(_panelRoute, route)) _panelRoute = null;
  }

  Future<void> _runScript(String script) async {
    try {
      await _controller.runJavaScript(script);
    } catch (_) {
      // The page may not be there yet, or any more.
    }
  }

  /// Stops all audio: the platform view can outlive the widget.
  Future<void> _release() async {
    _playerCubit.pause();
    unawaited(_playerCubit.close());
    unawaited(_playbackCubit.close());
    try {
      await _controller.loadRequest(Uri.parse('about:blank'));
    } catch (_) {
      // Nothing left to stop.
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocListener<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      bloc: _playerCubit,
      listenWhen: (previous, current) =>
          previous.fullscreen != current.fullscreen,
      listener: (_, state) {
        switch (state.fullscreen) {
          case SpotlightrFullscreen.open:
            unawaited(_openFullscreen());
          case SpotlightrFullscreen.closing:
            _closeFullscreen();
          case SpotlightrFullscreen.inline:
            break;
        }
      },
      child: BlocBuilder<SpotlightrPlayerCubit, SpotlightrPlayerState>(
        bloc: _playerCubit,
        builder: (context, state) {
          if (state.hasError) {
            return widget.theme.buildError(
              context,
              _errorMessage,
              onRetry: _playerCubit.retry,
              retryLabel: widget.labels.retry,
            );
          }
          if (state.isFullscreen) {
            return ColoredBox(color: widget.theme.backgroundColor);
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              WebViewWidget(
                controller: _controller,
                gestureRecognizers: _inlineGestures,
              ),
              if (!state.isLoading)
                BlocSelector<
                  SpotlightrPlaybackCubit,
                  SpotlightrPlaybackState,
                  bool
                >(
                  bloc: _playbackCubit,
                  selector: (playback) => playback.hasControls,
                  builder: (context, hasControls) => hasControls
                      ? SpotlightrControls(
                          cubit: _playbackCubit,
                          labels: widget.labels,
                          theme: widget.theme,
                          isFullscreen: false,
                          fullscreenTooltip: widget.labels.enterFullscreen,
                          onFullscreenPressed:
                              _playerCubit.onEnterFullscreenRequested,
                          onChaptersPressed: () =>
                              unawaited(_openPanel(SpotlightrPanel.chapters)),
                          onSettingsPressed: () =>
                              unawaited(_openPanel(SpotlightrPanel.settings)),
                        )
                      : const SizedBox.shrink(),
                ),
              if (state.isLoading)
                ColoredBox(
                  color: widget.theme.backgroundColor,
                  child: widget.theme.buildLoading(context),
                ),
            ],
          );
        },
      ),
    );
  }
}
