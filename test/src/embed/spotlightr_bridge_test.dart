import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';

/// Runs the wrapper page's script in Node against a fake iframe and player.
/// It proves the script's logic, not how a real WebView or Spotlightr behaves.
const _harness = r'''
const vm = require('vm');
const source = require('fs').readFileSync(process.argv[2], 'utf8');
const scripts = JSON.parse(process.argv[3]);

function run({
  hasPlayer = true,
  path = '/watch/abc',
  videos = 1,
  chapters = null,
} = {}) {
  const posts = [], timers = [], styles = [], clickListeners = [];
  const listeners = {};
  const events = {};
  const state = {
    playerPaused: 0, videoPaused: 0, classes: new Set(),
    isPaused: true, time: 30, rate: 1, listOpen: false, clicks: 0,
  };
  const player = {
    el: () => ({}),
    pause: () => { state.playerPaused++; state.isPaused = true; },
    play: () => { state.isPaused = false; return { catch: () => {} }; },
    paused: () => state.isPaused,
    currentTime: (value) => (value === undefined ? state.time : (state.time = value)),
    duration: () => 100,
    playbackRate: (value) => (value === undefined ? state.rate : (state.rate = value)),
    on: (type, fn) => (events[type] = events[type] || []).push(fn),
    addClass: (c) => state.classes.add(c),
    removeClass: (c) => state.classes.delete(c),
    trigger: () => {},
  };
  // Spotlightr's chapter list: rendered only while its button has it open.
  const button = { click: () => { state.clicks++; state.listOpen = !state.listOpen; } };
  const icon = { closest: () => button };
  const items = (chapters || []).map(([time, title]) => ({
    querySelector: (selector) =>
      selector === 'strong' ? { textContent: time } : { textContent: title },
  }));
  function Video() {}
  const document = {
    location: { pathname: path, host: 'a.spotlightr.com' },
    body: { childElementCount: 1 },
    head: { appendChild: (s) => styles.push(s.textContent) },
    createElement: () => ({}),
    addEventListener: (type, fn) => clickListeners.push(fn),
    querySelectorAll: (selector) =>
      selector === '.custom-markers-list-item'
        ? (state.listOpen ? items : [])
        : [{ pause: () => state.videoPaused++ }],
    querySelector: (selector) => {
      if (selector === '.chapter-markers') return chapters ? icon : null;
      if (selector === '.markers-list-on') return state.listOpen ? {} : null;
      return videos ? {} : null;
    },
  };
  const frame = {
    contentDocument: document,
    contentWindow: {
      HTMLVideoElement: Video,
      videojs: { getPlayers: () => (hasPlayer ? { p: player } : {}) },
    },
    addEventListener: (type, fn) => (listeners[type] = fn),
  };
  const window = {
    SpotlightrBridge: { postMessage: (m) => posts.push(m) },
  };
  const context = {
    window,
    document: { getElementById: () => frame },
    setTimeout: (fn) => timers.push(fn),
  };
  vm.runInNewContext(source, context);
  let retries = 0;
  while (timers.length && retries < 1000) { timers.shift()(); retries++; }
  const call = (script) => vm.runInNewContext(script, context);
  return { posts, styles, clickListeners, listeners, state, player, Video, call, retries, events };
}

const out = {};
const page = run();
out.startup = [...page.posts];
out.styles = page.styles.length;
out.hidesOwnControls = page.styles[0].includes('.vjs-control-bar');
out.events = Object.keys(page.events).sort();

page.posts.length = 0;
page.call(scripts.play);
page.call(scripts.seek);
page.call(scripts.rate);
page.events.timeupdate[0]();
out.afterCommands = [...page.posts];

const withChapters = run({
  chapters: [['NaN:NaN', 'Intro'], ['01:01', 'Warmup'], ['bad', 'Skipped'], ['1:02:03', 'Long']],
});
out.chapters = withChapters.posts.filter((m) => m.startsWith('chapters:'));
out.chapterList = { open: withChapters.state.listOpen, clicks: withChapters.state.clicks };
const noChapters = run({ chapters: [] });
out.noChapters = noChapters.posts.filter((m) => m.startsWith('chapters:'));
out.noChaptersClicks = noChapters.state.clicks;

new page.Video().webkitEnterFullscreen();
out.fullAfterEnter = page.player.isFullscreen();
new page.Video().webkitEnterFullScreen();
out.fullAfterSecondTap = page.player.isFullscreen();
page.player.requestFullscreen();
page.posts.length = 0;
page.call(scripts.exit);
out.fullAfterAppExit = page.player.isFullscreen();
out.postsAfterAppExit = [...page.posts];
page.player.requestFullscreen();
page.player.exitFullscreen();
out.playerButtonPosts = [...page.posts];

page.call(scripts.pause);
out.paused = [page.state.playerPaused, page.state.videoPaused];
out.frameLoaded = page.call(scripts.frameLoaded);
out.hasVideo = page.call(scripts.hasVideo);
out.errorPageLoaded = run({ path: '/error' }).call(scripts.frameLoaded);

page.listeners.load();
const blocks = (protocol, host) => {
  let blocked = false;
  const link = { protocol, host };
  page.clickListeners[0]({
    target: { closest: () => link },
    preventDefault: () => (blocked = true),
  });
  return blocked;
};
out.blocked = {
  sameHost: blocks('https:', 'a.spotlightr.com'),
  otherHost: blocks('https:', 'evil.com'),
  plainHttp: blocks('http:', 'a.spotlightr.com'),
  scriptLink: blocks('javascript:', ''),
};

const missing = run({ hasPlayer: false });
out.noPlayer = { posts: missing.posts, styles: missing.styles.length, bounded: missing.retries < 1000 };
out.videoWithoutPlayer = missing.call(scripts.hasVideo);
out.errorPageVideo = run({ hasPlayer: false, videos: 0 }).call(scripts.hasVideo);
const broken = run();
broken.player.pause = () => { throw new Error('boom'); };
broken.call(scripts.pause);
out.pausedDespitePlayerError = broken.state.videoPaused;
missing.call(scripts.pause);
out.noPlayerPaused = missing.state.videoPaused;
console.log(JSON.stringify(out));
''';

void main() {
  final hasNode = () {
    try {
      return Process.runSync('node', ['--version']).exitCode == 0;
    } on ProcessException {
      return false;
    }
  }();

  group(
    'Spotlightr bridge script',
    () {
      late Map<String, dynamic> result;

      setUpAll(() {
        final html = buildSpotlightrEmbedHtml(
          Uri.parse('https://a.spotlightr.com/watch/abc'),
        );
        final script = RegExp(
          '<script>(.*)</script>',
          dotAll: true,
        ).firstMatch(html)!.group(1)!;
        final directory = Directory.systemTemp.createTempSync('bridge');
        final harness = File('${directory.path}/harness.js')
          ..writeAsStringSync(_harness);
        final source = File('${directory.path}/bridge.js')
          ..writeAsStringSync(script);
        final run = Process.runSync('node', [
          harness.path,
          source.path,
          jsonEncode({
            'pause': spotlightrPauseScript,
            'exit': spotlightrExitFullscreenScript,
            'frameLoaded': spotlightrFrameLoadedScript,
            'hasVideo': spotlightrHasVideoScript,
            'play': spotlightrPlayScript,
            'seek': spotlightrSeekScript(42),
            'rate': spotlightrRateScript(1.5),
          }),
        ]);
        directory.deleteSync(recursive: true);
        expect(run.exitCode, 0, reason: '${run.stderr}');
        result = jsonDecode(run.stdout as String) as Map<String, dynamic>;
      });

      test('reports ready once, then the playback, and hides its controls', () {
        expect(result['startup'], [
          'ready',
          'playback:{"playing":false,"position":30,"duration":100,"rate":1}',
        ]);
        expect(result['styles'], 1);
        expect(result['hidesOwnControls'], isTrue);
      });

      test('reports every playback change', () {
        expect(result['events'], [
          'durationchange',
          'ended',
          'loadedmetadata',
          'pause',
          'play',
          'playing',
          'ratechange',
          'seeked',
          'timeupdate',
        ]);
      });

      test('plays, seeks and changes speed for the app', () {
        expect(result['afterCommands'], [
          'playback:{"playing":true,"position":42,"duration":100,"rate":1.5}',
        ]);
      });

      test('reads the chapters from the list and closes it again', () {
        expect(result['chapters'], [
          'chapters:[{"start":0,"title":"Intro"},{"start":61,"title":"Warmup"},'
              '{"start":3723,"title":"Long"}]',
        ]);
        expect(result['chapterList'], {'open': false, 'clicks': 2});
      });

      test('gives up on chapters after a bounded number of tries', () {
        expect(result['noChapters'], isEmpty);
        expect(result['noChaptersClicks'], 40);
      });

      test('toggles fullscreen from the iPhone native video call', () {
        expect(result['fullAfterEnter'], isTrue);
        expect(result['fullAfterSecondTap'], isFalse);
      });

      test('lets the app reset the player icon without an echo', () {
        expect(result['fullAfterAppExit'], isFalse);
        expect(result['postsAfterAppExit'], isEmpty);
      });

      test('reports the video.js fullscreen button', () {
        expect(result['playerButtonPosts'], [
          'enterFullscreen',
          'exitFullscreen',
        ]);
      });

      test('pauses the player and every video element', () {
        expect(result['paused'], [1, 1]);
      });

      test('tells a video page from any other page in the iframe', () {
        expect(result['frameLoaded'], 1);
        expect(result['errorPageLoaded'], 0);
      });

      test('tells whether the iframe has a video', () {
        expect(result['hasVideo'], 1);
        expect(result['videoWithoutPlayer'], 1);
        expect(result['errorPageVideo'], 0);
      });

      test('pauses the videos even if the player throws', () {
        expect(result['pausedDespitePlayerError'], 1);
      });

      test('cancels clicks on links that leave the video host', () {
        expect(result['blocked'], {
          'sameHost': false,
          'otherHost': true,
          'plainHttp': true,
          'scriptLink': false,
        });
      });

      test('changes nothing without a player, but can still pause', () {
        expect(result['noPlayer'], {
          'posts': <String>[],
          'styles': 0,
          'bounded': true,
        });
        expect(result['noPlayerPaused'], 1);
      });
    },
    skip: hasNode ? false : 'Node is not installed',
  );
}
