import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/spotlightr_player.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_controls.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_progress_bar.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
// The only way to build the WebKit parameters without a device.
// ignore: implementation_imports
import 'package:webview_flutter_wkwebview/src/common/web_kit.g.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../helpers/fake_webview_platform.dart';

final _embed = Uri.parse(
  'https://example.cdn.spotlightr.com/watch/MTIzNDU2Nw==',
);
const _loadError = 'The video could not be loaded.';
const _exitTooltip = 'Exit fullscreen';
const _landscape = [
  'DeviceOrientation.landscapeLeft',
  'DeviceOrientation.landscapeRight',
];

final _player = find.byType(SpotlightrPlayer);
final _webView = find.byKey(const Key('fake-webview'));
final _loader = find.byType(CircularProgressIndicator);
final _fullscreen = find.byType(SpotlightrFullscreenPage);

void main() {
  late FakeWebViewPlatform platform;
  late List<MethodCall> systemCalls;

  FakeWebViewController webView() => platform.controllers.single;

  List<Object?> orientationRequests() => [
    for (final call in systemCalls)
      if (call.method == 'SystemChrome.setPreferredOrientations')
        call.arguments,
  ];

  int runs(String script) =>
      webView().scripts.where((run) => run == script).length;

  Future<void> pumpApp(WidgetTester tester, {Widget? home}) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    systemCalls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        systemCalls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: home ?? Scaffold(body: _framedPlayer())),
    );
    await tester.pump();
  }

  Future<void> send(WidgetTester tester, String message) async {
    webView().sendMessage(spotlightrChannelName, message);
    await tester.pump();
  }

  /// The loader animates forever, so `ready` must come before settling.
  Future<void> pumpReadyApp(WidgetTester tester, {Widget? home}) async {
    await pumpApp(tester, home: home);
    await send(tester, 'ready');
  }

  Future<void> enterFullscreen(WidgetTester tester) async {
    await send(tester, 'enterFullscreen');
    await tester.pumpAndSettle();
  }

  setUp(() => platform = FakeWebViewPlatform.install());

  group('spotlightrControllerParams', () {
    test('turns inline playback on for WebKit, without waiting for a tap', () {
      PigeonOverrides.wKWebViewConfiguration_new = ({observeValue}) =>
          _FakeWebViewConfiguration();
      addTearDown(PigeonOverrides.pigeon_reset);

      final params = spotlightrControllerParams(isWebKit: true);

      expect(
        params,
        isA<WebKitWebViewControllerCreationParams>()
            .having(
              (p) => p.allowsInlineMediaPlayback,
              'allowsInlineMediaPlayback',
              isTrue,
            )
            .having(
              (p) => p.mediaTypesRequiringUserAction,
              'mediaTypesRequiringUserAction',
              isEmpty,
            ),
      );
    });

    test('uses the default parameters elsewhere', () {
      expect(
        spotlightrControllerParams(isWebKit: false),
        isNot(isA<WebKitWebViewControllerCreationParams>()),
      );
    });
  });

  group('loading', () {
    testWidgets('loads the wrapper page on the video host', (tester) async {
      await pumpApp(tester);

      expect(webView().html, buildSpotlightrEmbedHtml(_embed));
      expect(webView().baseUrl, 'https://example.cdn.spotlightr.com/');
      expect(_loader, findsOneWidget);
    });

    testWidgets('sets the WebView background color on Android', (tester) async {
      await pumpApp(tester);

      expect(webView().backgroundColor, Colors.black);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('skips setting the WebView background color on macOS', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(webView().backgroundColor, isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('hides the loader when the bridge is ready', (tester) async {
      await pumpReadyApp(tester);

      expect(_loader, findsNothing);
      expect(_webView, findsOneWidget);
    });

    testWidgets('hides the loader when the iframe loaded without a player', (
      tester,
    ) async {
      await pumpApp(tester);

      webView().navigation.onPageFinished('about:blank');
      await tester.pump();

      expect(_loader, findsNothing);
      expect(_webView, findsOneWidget);
    });

    testWidgets('keeps loading while only the wrapper has finished', (
      tester,
    ) async {
      await pumpApp(tester);
      webView().isFrameLoaded = false;

      webView().navigation.onPageFinished('about:blank');
      await tester.pump();

      expect(_loader, findsOneWidget);
    });

    testWidgets('shows an error when the iframe never loads', (tester) async {
      await pumpApp(tester);
      webView().isFrameLoaded = false;

      await tester.pump(spotlightrLoadTimeout);
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
      expect(_loader, findsNothing);
    });

    testWidgets('shows the player at the timeout if the iframe did load', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.pump(spotlightrLoadTimeout);
      await tester.pump();

      expect(find.text(_loadError), findsNothing);
      expect(_loader, findsNothing);
    });

    testWidgets('shows an error when the video page cannot be fetched', (
      tester,
    ) async {
      await pumpApp(tester);

      webView().navigation.onWebResourceError(
        WebResourceError(errorCode: -1009, description: '', url: '$_embed'),
      );
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
    });

    testWidgets('shows an error when the video page answers with an error', (
      tester,
    ) async {
      await pumpApp(tester);

      webView().navigation.onHttpError(
        HttpResponseError(
          response: WebResourceResponse(uri: _embed, statusCode: 404),
        ),
      );
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
    });

    testWidgets('ignores failures of other resources', (tester) async {
      await pumpApp(tester);

      webView().navigation.onWebResourceError(
        const WebResourceError(
          errorCode: -1,
          description: '',
          url: 'https://tracker.example.com/pixel',
        ),
      );
      await tester.pump();

      expect(find.text(_loadError), findsNothing);
      expect(_loader, findsOneWidget);
    });

    testWidgets('shows an error when the WebView refuses the page', (
      tester,
    ) async {
      platform.failsToLoad = true;

      await pumpApp(tester);
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
    });

    testWidgets('keeps CTAs and external links blocked', (tester) async {
      await pumpApp(tester);

      Future<NavigationDecision> decide(String url) async => webView()
          .navigation
          .onNavigationRequest(NavigationRequest(url: url, isMainFrame: true));

      expect(await decide('$_embed'), NavigationDecision.navigate);
      expect(
        await decide('https://example.com/checkout'),
        NavigationDecision.prevent,
      );
    });
  });

  group('load failures', () {
    const unknownHttpError = HttpResponseError(
      response: WebResourceResponse(uri: null, statusCode: 404),
    );
    const processTerminated = WebResourceError(
      errorCode: 2,
      description: '',
      errorType: WebResourceErrorType.webContentProcessTerminated,
      isForMainFrame: true,
    );

    Future<void> finishPage(WidgetTester tester) async {
      webView().navigation.onPageFinished('about:blank');
      await tester.pump();
    }

    testWidgets('shows an error for an iOS HTTP error with no video', (
      tester,
    ) async {
      await pumpApp(tester);
      webView().hasVideo = false;

      webView().navigation.onHttpError(unknownHttpError);
      await finishPage(tester);

      expect(find.text(_loadError), findsOneWidget);
      expect(webView().questions, [spotlightrHasVideoScript]);
    });

    testWidgets('ignores an iOS HTTP error when the video is there', (
      tester,
    ) async {
      await pumpApp(tester);

      webView().navigation.onHttpError(unknownHttpError);
      await finishPage(tester);

      expect(find.text(_loadError), findsNothing);
      expect(_loader, findsNothing);
    });

    testWidgets('asks only whether the page loaded without HTTP errors', (
      tester,
    ) async {
      await pumpApp(tester);

      await finishPage(tester);

      expect(webView().questions, [spotlightrFrameLoadedScript]);
    });

    testWidgets('shows an error when only the failed request is known', (
      tester,
    ) async {
      await pumpApp(tester);

      webView().navigation.onHttpError(
        HttpResponseError(request: WebResourceRequest(uri: _embed)),
      );
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
    });

    testWidgets('needs both the host and the path of the video page', (
      tester,
    ) async {
      await pumpApp(tester);

      for (final url in [
        'https://tracker.example.com${_embed.path}',
        'https://${_embed.host}/watch/poster.jpg',
      ]) {
        webView().navigation.onWebResourceError(
          WebResourceError(errorCode: -1, description: '', url: url),
        );
      }
      await tester.pump();

      expect(find.text(_loadError), findsNothing);
    });

    testWidgets('keeps the player when an error arrives after it loaded', (
      tester,
    ) async {
      await pumpReadyApp(tester);

      webView().navigation.onWebResourceError(
        WebResourceError(errorCode: -1, description: '', url: '$_embed'),
      );
      await tester.pump();

      expect(find.text(_loadError), findsNothing);
      expect(_webView, findsOneWidget);
    });

    testWidgets('ignores the bridge once it has failed', (tester) async {
      await pumpApp(tester);
      webView().isFrameLoaded = false;
      await tester.pump(spotlightrLoadTimeout);
      await tester.pump();

      await enterFullscreen(tester);

      expect(_fullscreen, findsNothing);
      expect(find.text(_loadError), findsOneWidget);
    });

    testWidgets('waits the whole timeout before giving up', (tester) async {
      await pumpApp(tester);
      webView().isFrameLoaded = false;

      await tester.pump(
        spotlightrLoadTimeout - const Duration(milliseconds: 100),
      );

      expect(_loader, findsOneWidget);
      expect(spotlightrLoadTimeout, const Duration(seconds: 15));
    });

    testWidgets('shows an error when the page cannot answer', (tester) async {
      await pumpApp(tester);
      webView().isPageGone = true;

      await tester.pump(spotlightrLoadTimeout);
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
    });

    testWidgets('reloads once when the web process is killed', (tester) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      webView().navigation.onWebResourceError(processTerminated);
      // The cubit's state reaches the widget a microtask later.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      // The route completes first; the inline player comes back a frame later.
      await tester.pump();
      await tester.pump();

      expect(_fullscreen, findsNothing);
      expect(webView().htmlLoads, 2);
      expect(_loader, findsOneWidget);

      await send(tester, 'ready');

      expect(_loader, findsNothing);
      expect(find.text(_loadError), findsNothing);
    });

    testWidgets('shows an error when the web process is killed again', (
      tester,
    ) async {
      await pumpReadyApp(tester);

      webView().navigation.onWebResourceError(processTerminated);
      await tester.pump();
      webView().navigation.onWebResourceError(processTerminated);
      await tester.pump();

      expect(webView().htmlLoads, 2);
      expect(find.text(_loadError), findsOneWidget);
    });
  });

  group('fullscreen', () {
    testWidgets('moves the same WebView to a landscape route', (tester) async {
      await pumpReadyApp(tester);

      await enterFullscreen(tester);

      expect(_fullscreen, findsOneWidget);
      expect(_webView, findsOneWidget);
      expect(find.descendant(of: _fullscreen, matching: _webView), findsOne);
      expect(platform.controllers, hasLength(1));
      expect(orientationRequests(), [_landscape]);
      expect(
        systemCalls.map((call) => call.arguments),
        contains('SystemUiMode.immersiveSticky'),
      );
    });

    testWidgets('covers navigation around the player, as a tab bar', (
      tester,
    ) async {
      await pumpReadyApp(
        tester,
        home: Scaffold(
          body: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => Material(child: _framedPlayer()),
            ),
          ),
          bottomNavigationBar: const SizedBox(key: Key('tabs'), height: 50),
        ),
      );

      await enterFullscreen(tester);

      expect(find.byKey(const Key('tabs')).hitTestable(), findsNothing);
      expect(tester.getSize(_fullscreen), const Size(400, 800));
    });

    testWidgets('does not pause the video when it opens', (tester) async {
      await pumpReadyApp(tester);

      await enterFullscreen(tester);

      expect(runs(spotlightrPauseScript), 0);
    });

    testWidgets(
      'opens one route when asked, closed and asked again in a frame',
      (tester) async {
        await pumpReadyApp(tester);

        // No frame between the messages: the first route was never pushed.
        for (final message in [
          'enterFullscreen',
          'exitFullscreen',
          'enterFullscreen',
        ]) {
          webView().sendMessage(spotlightrChannelName, message);
          await tester.idle();
        }
        await tester.pumpAndSettle();

        expect(_fullscreen, findsOneWidget);
        await tester.tap(find.byTooltip(_exitTooltip));
        await tester.pumpAndSettle();
        expect(_fullscreen, findsNothing);
      },
    );

    testWidgets('ignores a repeated request while open', (tester) async {
      await pumpReadyApp(tester);

      webView().sendMessage(spotlightrChannelName, 'enterFullscreen');
      webView().sendMessage(spotlightrChannelName, 'enterFullscreen');
      await tester.pumpAndSettle();
      await enterFullscreen(tester);

      expect(_fullscreen, findsOneWidget);
      expect(orientationRequests(), [_landscape]);
    });

    testWidgets('ignores unknown messages', (tester) async {
      await pumpReadyApp(tester);

      await send(tester, 'openUrl:https://evil.com');
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
    });

    testWidgets('closes from the player button and syncs its icon', (
      tester,
    ) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      await send(tester, 'exitFullscreen');
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
      expect(find.descendant(of: _player, matching: _webView), findsOne);
      expect(runs(spotlightrExitFullscreenScript), 1);
      expect(runs(spotlightrPauseScript), 0);
      expect(platform.controllers, hasLength(1));
    });

    testWidgets('closes from the native close button', (tester) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      await tester.tap(find.byTooltip(_exitTooltip));
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
      expect(runs(spotlightrExitFullscreenScript), 1);
    });

    testWidgets('closes with the system back button', (tester) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
      expect(runs(spotlightrExitFullscreenScript), 1);
    });

    testWidgets('can be opened again after closing', (tester) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);
      await send(tester, 'exitFullscreen');
      await tester.pumpAndSettle();

      await enterFullscreen(tester);

      expect(_fullscreen, findsOneWidget);
    });

    testWidgets('opens nothing if it is cancelled right away', (tester) async {
      await pumpReadyApp(tester);

      webView().sendMessage(spotlightrChannelName, 'enterFullscreen');
      webView().sendMessage(spotlightrChannelName, 'exitFullscreen');
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
      expect(find.descendant(of: _player, matching: _webView), findsOne);
    });

    testWidgets('hands orientation back to the platform on Android', (
      tester,
    ) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      await send(tester, 'exitFullscreen');
      await tester.pumpAndSettle();

      expect(orientationRequests(), [_landscape, isEmpty]);
      expect(
        systemCalls.map((call) => call.arguments),
        contains('SystemUiMode.edgeToEdge'),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'keeps portrait on iOS, which would otherwise stay in landscape',
      (tester) async {
        await pumpReadyApp(tester);
        await enterFullscreen(tester);

        await send(tester, 'exitFullscreen');
        await tester.pumpAndSettle();

        expect(orientationRequests(), [
          _landscape,
          ['DeviceOrientation.portraitUp'],
        ]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('releases orientation on iOS when it was opened in landscape', (
      tester,
    ) async {
      await pumpReadyApp(tester);
      tester.view.physicalSize = const Size(800, 400);
      await tester.pump();
      await enterFullscreen(tester);

      await send(tester, 'exitFullscreen');
      await tester.pumpAndSettle();

      expect(orientationRequests(), [_landscape, isEmpty]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('does not change orientation or system UI mode on macOS', (
      tester,
    ) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      expect(_fullscreen, findsOneWidget);

      await send(tester, 'exitFullscreen');
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
      expect(orientationRequests(), isEmpty);
      expect(
        systemCalls.where(
          (call) => call.method == 'SystemChrome.setEnabledSystemUIMode',
        ),
        isEmpty,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('is removed together with the player', (tester) async {
      final show = ValueNotifier(true);
      addTearDown(show.dispose);
      await pumpReadyApp(
        tester,
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: show,
            builder: (_, visible, _) =>
                visible ? _framedPlayer() : const SizedBox.shrink(),
          ),
        ),
      );
      await enterFullscreen(tester);

      show.value = false;
      await tester.pumpAndSettle();

      expect(_fullscreen, findsNothing);
      expect(orientationRequests().first, _landscape);
      expect(orientationRequests(), hasLength(2));
      expect(orientationRequests().last, isNot(_landscape));
      expect(
        systemCalls.map((call) => call.arguments),
        contains('SystemUiMode.edgeToEdge'),
      );
    });
  });

  group('lifecycle', () {
    Future<void> cover(WidgetTester tester) async {
      Navigator.of(
        tester.element(_player),
      ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();
    }

    testWidgets('pauses when another screen covers it', (tester) async {
      await pumpReadyApp(tester);

      await cover(tester);

      expect(runs(spotlightrPauseScript), greaterThan(0));
    });

    testWidgets('pauses under a dialog, which keeps tickers running', (
      tester,
    ) async {
      await pumpReadyApp(tester);

      unawaited(
        showDialog<void>(
          context: tester.element(_player),
          builder: (_) => const AlertDialog(),
        ),
      );
      await tester.pumpAndSettle();

      expect(runs(spotlightrPauseScript), greaterThan(0));
    });

    testWidgets('allows fullscreen again once uncovered', (tester) async {
      await pumpReadyApp(tester);
      await cover(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await enterFullscreen(tester);

      expect(_fullscreen, findsOneWidget);
    });

    testWidgets('pauses when a screen covers fullscreen', (tester) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);

      unawaited(
        Navigator.of(
          tester.element(_fullscreen),
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await tester.pumpAndSettle();

      expect(runs(spotlightrPauseScript), greaterThan(0));
    });

    testWidgets('stays covered if fullscreen is removed under a screen', (
      tester,
    ) async {
      await pumpReadyApp(tester);
      await enterFullscreen(tester);
      unawaited(
        Navigator.of(
          tester.element(_fullscreen),
        ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
      );
      await tester.pumpAndSettle();
      final pausesBefore = runs(spotlightrPauseScript);

      await send(tester, 'exitFullscreen');
      await tester.pumpAndSettle();
      await enterFullscreen(tester);

      expect(_fullscreen, findsNothing);
      expect(runs(spotlightrPauseScript), greaterThan(pausesBefore));
    });

    testWidgets('does not pause when only inactive', (tester) async {
      await pumpReadyApp(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      expect(runs(spotlightrPauseScript), 0);
    });

    testWidgets('can be removed after its page is gone', (tester) async {
      await pumpReadyApp(tester);
      webView().isPageGone = true;

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets('enables JavaScript and claims only horizontal drags', (
      tester,
    ) async {
      await pumpReadyApp(tester);

      expect(webView().javaScriptMode, JavaScriptMode.unrestricted);
      final recognizers = [
        for (final factory in platform.lastWidgetParams!.gestureRecognizers)
          factory.constructor(),
      ];
      addTearDown(() {
        for (final recognizer in recognizers) {
          recognizer.dispose();
        }
      });
      expect(recognizers, [isA<HorizontalDragGestureRecognizer>()]);
    });

    testWidgets('refuses fullscreen while covered', (tester) async {
      await pumpReadyApp(tester);
      await cover(tester);

      await enterFullscreen(tester);

      expect(_fullscreen, findsNothing);
      expect(runs(spotlightrExitFullscreenScript), 1);
    });

    testWidgets('pauses when its tickers are turned off', (tester) async {
      final enabled = ValueNotifier(true);
      addTearDown(enabled.dispose);
      await pumpReadyApp(
        tester,
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: enabled,
            builder: (_, value, child) =>
                TickerMode(enabled: value, child: child!),
            child: _framedPlayer(),
          ),
        ),
      );
      expect(runs(spotlightrPauseScript), 0);

      enabled.value = false;
      await tester.pump();

      expect(runs(spotlightrPauseScript), 1);
    });

    testWidgets('pauses when the app goes to the background', (tester) async {
      await pumpReadyApp(tester);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await tester.pump();

      expect(runs(spotlightrPauseScript), 1);
    });

    testWidgets('pauses and unloads when it is removed', (tester) async {
      await pumpReadyApp(tester);
      final controller = webView();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(controller.scripts, contains(spotlightrPauseScript));
      expect(controller.requests, [Uri.parse('about:blank')]);
    });

    testWidgets('survives scrolling away and back', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpReadyApp(
        tester,
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: [_framedPlayer(), const SizedBox(height: 4000)],
          ),
        ),
      );

      scroll.jumpTo(3000);
      await tester.pump();
      scroll.jumpTo(0);
      await tester.pump();

      expect(platform.controllers, hasLength(1));
      expect(webView().requests, isEmpty);
    });
  });

  group('controls', () {
    const paused =
        'playback:{"playing":false,"position":30,"duration":100,"rate":1}';
    const playing =
        'playback:{"playing":true,"position":30,"duration":100,"rate":1}';
    const chapters =
        'chapters:[{"start":0,"title":"Introduction to the video"},'
        '{"start":50,"title":"Second part"}]';
    final controls = find.byType(SpotlightrControls);

    double controlsOpacity(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(
          find
              .ancestor(
                of: find.byIcon(Icons.settings),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;

    Future<void> pumpWithControls(
      WidgetTester tester, {
      String playback = paused,
    }) async {
      await pumpReadyApp(tester);
      await send(tester, playback);
      await send(tester, chapters);
      // The controls hear of the chapters on the next frame.
      await tester.pump();
    }

    testWidgets("keeps Spotlightr's own until the page reports a player", (
      tester,
    ) async {
      await pumpReadyApp(tester);

      expect(controls, findsNothing);

      await send(tester, paused);

      expect(controls, findsOneWidget);
    });

    testWidgets('ignores malformed playback messages', (tester) async {
      await pumpReadyApp(tester);
      await send(tester, 'playback:{"playing":"maybe"}');

      expect(controls, findsNothing);
    });

    testWidgets('stay while paused and start the video', (tester) async {
      await pumpWithControls(tester);

      expect(find.text('0:30 / 1:40'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(controlsOpacity(tester), 1);

      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();

      expect(runs(spotlightrPlayScript), 1);
      expect(find.byIcon(Icons.pause), findsOneWidget);
    });

    testWidgets('hide while playing; a tap shows them for a while', (
      tester,
    ) async {
      await pumpWithControls(tester, playback: playing);
      await tester.pumpAndSettle();

      expect(controlsOpacity(tester), 0);

      await tester.tapAt(const Offset(60, 60));
      await tester.pumpAndSettle();
      expect(controlsOpacity(tester), 1);

      await tester.pump(spotlightrControlsTimeout);
      await tester.pumpAndSettle();
      expect(controlsOpacity(tester), 0);
    });

    testWidgets('a second tap hides them right away', (tester) async {
      await pumpWithControls(tester, playback: playing);
      await tester.tapAt(const Offset(60, 60));
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(60, 60));
      await tester.pumpAndSettle();

      expect(controlsOpacity(tester), 0);
    });

    testWidgets('skip 10 seconds each way', (tester) async {
      await pumpWithControls(tester);

      await tester.tap(find.byIcon(Icons.forward_10));
      await tester.tap(find.byIcon(Icons.replay_10));
      await tester.pump();

      expect(runs(spotlightrSeekScript(40)), 1);
      expect(runs(spotlightrSeekScript(30)), 1);
    });

    testWidgets('seek where the progress bar is tapped', (tester) async {
      await pumpWithControls(tester);

      final bar = tester.getRect(find.byType(SpotlightrProgressBar));
      await tester.tapAt(Offset(bar.left + bar.width * 0.75, bar.center.dy));
      await tester.pump();

      expect(runs(spotlightrSeekScript(75)), 1);
    });

    testWidgets('show the current chapter, cut to 12 characters', (
      tester,
    ) async {
      await pumpWithControls(tester);

      expect(find.text('Introduction…'), findsOneWidget);
    });

    testWidgets('open the chapters in a sheet without pausing', (tester) async {
      await pumpWithControls(tester, playback: playing);
      await tester.tapAt(const Offset(60, 60));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Introduction…'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(runs(spotlightrPauseScript), 0);

      await tester.tap(find.text('Second part'));
      await tester.pumpAndSettle();

      expect(runs(spotlightrSeekScript(50)), 1);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('close the chapters sheet with its button', (tester) async {
      await pumpWithControls(tester);
      await tester.tap(find.text('Introduction…'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('change the speed in the settings', (tester) async {
      await pumpWithControls(tester);

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1.5x'));
      await tester.pumpAndSettle();

      expect(runs(spotlightrRateScript(1.5)), 1);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('open fullscreen, with chapters beside the video', (
      tester,
    ) async {
      await pumpWithControls(tester);

      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pumpAndSettle();

      expect(_fullscreen, findsOneWidget);
      expect(find.byIcon(Icons.close), findsNothing);

      await tester.tap(find.text('Introduction…'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Second part'), findsOneWidget);

      await tester.tap(find.text('Second part'));
      await tester.pumpAndSettle();
      expect(runs(spotlightrSeekScript(50)), 1);
      // In the list, which stays open, and in the chapter tag.
      expect(find.text('Second part'), findsNWidgets(2));

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Second part'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.fullscreen_exit));
      await tester.pumpAndSettle();
      expect(_fullscreen, findsNothing);
    });

    testWidgets('wait for the new page after a reload', (tester) async {
      await pumpWithControls(tester);

      webView().navigation.onWebResourceError(
        const WebResourceError(
          errorCode: 1,
          description: 'killed',
          errorType: WebResourceErrorType.webContentProcessTerminated,
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(controls, findsNothing);
    });
  });

  group('ergonomics and retry', () {
    testWidgets('reloads when tapping the default Retry button', (
      tester,
    ) async {
      await pumpApp(tester);

      webView().navigation.onWebResourceError(
        WebResourceError(errorCode: -1009, description: '', url: '$_embed'),
      );
      await tester.pump();

      expect(find.text(_loadError), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();

      expect(webView().htmlLoads, 2);
      expect(_loader, findsOneWidget);

      await send(tester, 'ready');
      expect(_loader, findsNothing);
      expect(find.text(_loadError), findsNothing);
    });

    testWidgets('reloads when embedUri changes without changing key', (
      tester,
    ) async {
      final second = Uri.parse('https://other.cdn.spotlightr.com/watch/abcd12');
      await pumpApp(
        tester,
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 225,
            child: SpotlightrPlayer(embedUri: _embed),
          ),
        ),
      );
      await send(tester, 'ready');
      await send(
        tester,
        'playback:{"playing":false,"position":10,"duration":100,"rate":1}',
      );
      expect(find.byType(SpotlightrControls), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 225,
              child: SpotlightrPlayer(embedUri: second),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(webView().htmlLoads, 2);
      expect(webView().html, buildSpotlightrEmbedHtml(second));
      expect(webView().baseUrl, 'https://other.cdn.spotlightr.com/');
      expect(find.byType(SpotlightrControls), findsNothing);
    });

    testWidgets(
      'updates WebView backgroundColor on Android when theme changes',
      (tester) async {
        await pumpApp(
          tester,
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 225,
              child: SpotlightrPlayer(
                embedUri: _embed,
                theme: const SpotlightrPlayerTheme(
                  backgroundColor: Colors.black,
                ),
              ),
            ),
          ),
        );
        expect(webView().backgroundColor, Colors.black);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 400,
                height: 225,
                child: SpotlightrPlayer(
                  embedUri: _embed,
                  theme: const SpotlightrPlayerTheme(
                    backgroundColor: Colors.blueGrey,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(webView().backgroundColor, Colors.blueGrey);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('skips backgroundColor update on macOS when theme changes', (
      tester,
    ) async {
      await pumpApp(
        tester,
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 225,
            child: SpotlightrPlayer(
              embedUri: _embed,
              theme: const SpotlightrPlayerTheme(backgroundColor: Colors.black),
            ),
          ),
        ),
      );
      expect(webView().backgroundColor, isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 225,
              child: SpotlightrPlayer(
                embedUri: _embed,
                theme: const SpotlightrPlayerTheme(
                  backgroundColor: Colors.blueGrey,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(webView().backgroundColor, isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets(
      'deprecated errorMessage and exitFullscreenTooltip still override labels',
      (tester) async {
        await pumpApp(
          tester,
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 225,
              child: SpotlightrPlayer(
                embedUri: _embed,
                // ignore: deprecated_member_use_from_same_package
                errorMessage: 'Legacy error',
                // ignore: deprecated_member_use_from_same_package
                exitFullscreenTooltip: 'Legacy exit',
                labels: const SpotlightrPlayerLabels(
                  errorMessage: 'Label error',
                  exitFullscreen: 'Label exit',
                ),
              ),
            ),
          ),
        );
        webView().navigation.onWebResourceError(
          WebResourceError(errorCode: -1009, description: '', url: '$_embed'),
        );
        await tester.pump();
        expect(find.text('Legacy error'), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        await send(tester, 'ready');
        await enterFullscreen(tester);
        expect(find.byTooltip('Legacy exit'), findsOneWidget);
      },
    );
  });
}

class _FakeWebViewConfiguration extends Fake implements WKWebViewConfiguration {
  @override
  Future<void> setAllowsInlineMediaPlayback(bool allow) async {}

  @override
  Future<void> setMediaTypesRequiringUserActionForPlayback(
    AudiovisualMediaType type,
  ) async {}
}

Widget _framedPlayer() => SizedBox(
  width: 400,
  height: 225,
  child: SpotlightrPlayer(embedUri: _embed),
);
