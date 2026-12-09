import 'package:flutter/widgets.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// In-memory WebView: records what the widget asks for and lets a test play the
/// part of the page. It does not run HTML or JavaScript.
class FakeWebViewPlatform extends WebViewPlatform {
  final controllers = <FakeWebViewController>[];

  /// Parameters of the last WebView widget that was built.
  PlatformWebViewWidgetCreationParams? lastWidgetParams;

  /// Applied to controllers created from now on.
  bool failsToLoad = false;

  static FakeWebViewPlatform install() {
    final platform = FakeWebViewPlatform();
    WebViewPlatform.instance = platform;
    return platform;
  }

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final controller = FakeWebViewController(params, failsToLoad: failsToLoad);
    controllers.add(controller);
    return controller;
  }

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) {
    lastWidgetParams = params;
    return _FakeWebViewWidget(params);
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => FakeNavigationDelegate(params);
}

class FakeWebViewController extends PlatformWebViewController {
  FakeWebViewController(super.params, {required this.failsToLoad})
    : super.implementation();

  final bool failsToLoad;
  final scripts = <String>[];
  final requests = <Uri>[];
  final _channels = <String, void Function(JavaScriptMessage)>{};
  String? html;
  String? baseUrl;
  late FakeNavigationDelegate navigation;

  /// What the wrapper page answers about its iframe.
  bool isFrameLoaded = true;
  bool hasVideo = true;

  /// Makes every later call into the page throw, as a dead page does.
  bool isPageGone = false;

  final questions = <String>[];
  JavaScriptMode? javaScriptMode;
  Color? backgroundColor;
  var htmlLoads = 0;

  void sendMessage(String channel, String message) =>
      _channels[channel]!(JavaScriptMessage(message: message));

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {
    this.javaScriptMode = javaScriptMode;
  }

  @override
  Future<void> setBackgroundColor(Color color) async {
    backgroundColor = color;
  }

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async {
    _channels[params.name] = params.onMessageReceived;
  }

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {
    navigation = handler as FakeNavigationDelegate;
  }

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {
    if (failsToLoad) throw StateError('load failed');
    htmlLoads++;
    this.html = html;
    this.baseUrl = baseUrl;
  }

  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    if (isPageGone) throw StateError('gone');
    requests.add(params.uri);
  }

  @override
  Future<void> runJavaScript(String javaScript) async {
    if (isPageGone) throw StateError('gone');
    scripts.add(javaScript);
  }

  @override
  Future<Object> runJavaScriptReturningResult(String javaScript) async {
    if (isPageGone) throw StateError('gone');
    questions.add(javaScript);
    return switch (javaScript) {
      spotlightrFrameLoadedScript => isFrameLoaded ? 1 : 0,
      spotlightrHasVideoScript => hasVideo ? 1 : 0,
      _ => throw ArgumentError(javaScript),
    };
  }
}

class FakeNavigationDelegate extends PlatformNavigationDelegate {
  FakeNavigationDelegate(super.params) : super.implementation();

  late NavigationRequestCallback onNavigationRequest;
  late PageEventCallback onPageFinished;
  late WebResourceErrorCallback onWebResourceError;
  late HttpResponseErrorCallback onHttpError;

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback onNavigationRequest,
  ) async => this.onNavigationRequest = onNavigationRequest;

  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async =>
      this.onPageFinished = onPageFinished;

  @override
  Future<void> setOnWebResourceError(
    WebResourceErrorCallback onWebResourceError,
  ) async => this.onWebResourceError = onWebResourceError;

  @override
  Future<void> setOnHttpError(HttpResponseErrorCallback onHttpError) async =>
      this.onHttpError = onHttpError;
}

class _FakeWebViewWidget extends PlatformWebViewWidget {
  _FakeWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.expand(key: Key('fake-webview'));
}
