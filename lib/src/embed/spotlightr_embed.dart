import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Name of the JavaScript channel the wrapper page posts to.
const spotlightrChannelName = 'SpotlightrBridge';

/// Pauses the player. Does nothing when the wrapper page is not loaded.
const spotlightrPauseScript =
    'window.spotlightrPause && window.spotlightrPause();';

/// Puts the player's fullscreen button back in the inline state.
const spotlightrExitFullscreenScript =
    'window.spotlightrExitFullscreen && window.spotlightrExitFullscreen();';

/// Evaluates to 1 when the iframe shows the video page. A failed iframe still
/// lets the wrapper page finish loading, so that event alone proves nothing.
const spotlightrFrameLoadedScript =
    'window.spotlightrIsFrameLoaded && window.spotlightrIsFrameLoaded() ? 1 : 0;';

/// Evaluates to 1 when the iframe holds a video player. Stricter than
/// [spotlightrFrameLoadedScript]: used after an HTTP error with no URL, when
/// the page in the iframe may be the server's error page.
const spotlightrHasVideoScript =
    'window.spotlightrHasVideo && window.spotlightrHasVideo() ? 1 : 0;';

/// Starts or resumes the video.
const spotlightrPlayScript =
    'window.spotlightrPlay && window.spotlightrPlay();';

/// Moves the video to [seconds]. Only a finite, non-negative number reaches
/// the page.
String spotlightrSeekScript(double seconds) {
  final value = seconds.isFinite && seconds > 0 ? seconds : 0.0;
  return 'window.spotlightrSeek && '
      'window.spotlightrSeek(${value.toStringAsFixed(3)});';
}

/// Sets the playback speed, kept between 0.25 and 4.
String spotlightrRateScript(double rate) {
  final value = rate.isFinite ? rate.clamp(0.25, 4.0) : 1.0;
  return 'window.spotlightrSetRate && '
      'window.spotlightrSetRate(${value.toStringAsFixed(2)});';
}

/// Prefix of the message that carries the playback state as JSON.
const spotlightrPlaybackPrefix = 'playback:';

/// Prefix of the message that carries the chapters as JSON.
const spotlightrChaptersPrefix = 'chapters:';

/// The messages without data accepted from the wrapper page. Playback and
/// chapters messages carry data, read by [SpotlightrPlaybackReport.parse] and
/// [parseSpotlightrChapters].
///
/// Any script in the page can reach the channel, so data is only ever shown or
/// used to seek, and is checked first.
enum SpotlightrBridgeMessage {
  ready,
  enterFullscreen,
  exitFullscreen;

  static SpotlightrBridgeMessage? parse(String value) {
    for (final message in values) {
      if (message.name == value) return message;
    }
    return null;
  }
}

/// Playback state sent by the page whenever it changes.
class SpotlightrPlaybackReport extends Equatable {
  const SpotlightrPlaybackReport({
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.rate,
  });

  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final double rate;

  /// `null` unless [message] is a well-formed playback message.
  static SpotlightrPlaybackReport? parse(String message) {
    final json = _decode(message, spotlightrPlaybackPrefix);
    if (json is! Map<String, dynamic>) return null;
    final playing = json['playing'];
    final position = _seconds(json['position']);
    final duration = _seconds(json['duration']);
    final rate = json['rate'];
    if (playing is! bool || position == null || duration == null) return null;
    return SpotlightrPlaybackReport(
      isPlaying: playing,
      position: position,
      duration: duration,
      rate: rate is num && rate.isFinite && rate > 0
          ? rate.toDouble().clamp(0.25, 4.0)
          : 1,
    );
  }

  @override
  List<Object> get props => [isPlaying, position, duration, rate];
}

/// A chapter of the video, as listed by Spotlightr.
class SpotlightrChapter extends Equatable {
  const SpotlightrChapter({required this.start, required this.title});

  final Duration start;
  final String title;

  @override
  List<Object> get props => [start, title];
}

const _maxChapters = 200;
const _maxTitleLength = 200;

/// The chapters of a chapters message, sorted by start, or `null` when the
/// message is not one. Malformed entries are dropped.
List<SpotlightrChapter>? parseSpotlightrChapters(String message) {
  final json = _decode(message, spotlightrChaptersPrefix);
  if (json is! List) return null;
  final chapters = <SpotlightrChapter>[];
  for (final entry in json.take(_maxChapters)) {
    if (entry is! Map<String, dynamic>) continue;
    final start = _seconds(entry['start']);
    final title = entry['title'];
    if (start == null || title is! String) continue;
    final trimmed = title.trim();
    if (trimmed.isEmpty) continue;
    chapters.add(
      SpotlightrChapter(
        start: start,
        title: trimmed.length > _maxTitleLength
            ? trimmed.substring(0, _maxTitleLength)
            : trimmed,
      ),
    );
  }
  return chapters..sort((a, b) => a.start.compareTo(b.start));
}

Object? _decode(String message, String prefix) {
  if (!message.startsWith(prefix)) return null;
  try {
    return jsonDecode(message.substring(prefix.length));
  } on FormatException {
    return null;
  }
}

// Up to a day, which no video comes near.
Duration? _seconds(Object? value) {
  if (value is! num || !value.isFinite || value < 0 || value > 86400) {
    return null;
  }
  return Duration(
    microseconds: (value * Duration.microsecondsPerSecond).round(),
  );
}

/// Wraps the Spotlightr player in an iframe, as the website does.
///
/// Android never asks the app about navigations inside an iframe, so the page
/// itself keeps the iframe on the video host: the content security policy stops
/// any other destination, and the bridge cancels clicks on links that leave it,
/// which would otherwise replace the video with a browser error page.
///
/// Load it with `https://{embedUri.host}/` as the base URL, so the iframe is
/// same-origin and the bridge script can reach the player.
String buildSpotlightrEmbedHtml(Uri embedUri) {
  final src = const HtmlEscape(
    HtmlEscapeMode.attribute,
  ).convert(embedUri.toString());
  return '''
<!doctype html>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="frame-src 'self'">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>html,body,iframe{margin:0;padding:0;width:100%;height:100%;border:0;overflow:hidden;background:#000}iframe{display:block}</style>
<iframe id="spotlightr-player" src="$src" allow="autoplay; fullscreen" allowfullscreen></iframe>
<script>$_bridgeScript</script>
''';
}

/// HTTPS on the video's host, or `about:blank`. Everything else, such as CTAs
/// and external links inside the player, is blocked.
bool isAllowedSpotlightrNavigation(String url, Uri embedUri) {
  if (url == 'about:blank') return true;
  final uri = Uri.tryParse(url);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.toLowerCase() == embedUri.host.toLowerCase();
}

// Once the app draws its own controls, Spotlightr's are hidden: the control
// bar, the play buttons, the skip buttons and the chapter list, which the
// bridge still opens out of sight to read the chapters. Under 300px of height,
// as inline on phones, Spotlightr shrinks the video to make room for the list;
// the video keeps the whole height instead.
const _customControlsStyle =
    '#video-container .vjs-control-bar,'
    '#video-container .vjs-big-play-button,'
    '#forwardBackwardSkip,'
    '#video-btn-player,'
    '.markers-list-on,'
    '.list-wrapper'
    '{display:none !important}'
    '@media (max-height:299px){'
    '#video-container{height:100% !important}'
    '}';

// Spotlightr has no documented player API: this relies on the video.js global
// of the same-origin iframe. When no player is found it changes nothing, so the
// video keeps its default behaviour.
const _bridgeScript =
    '''
(function () {
  var frame = document.getElementById('spotlightr-player');
  var player = null;
  var isFull = false;
  var attempts = 0;

  function post(message) {
    window.$spotlightrChannelName.postMessage(message);
  }

  function findPlayer() {
    try {
      var videojs = frame.contentWindow.videojs;
      var players = videojs && videojs.getPlayers();
      for (var id in players) {
        if (players[id] && players[id].el()) return players[id];
      }
    } catch (error) {}
    return null;
  }

  function setFullscreen(value) {
    isFull = value;
    if (value) {
      player.addClass('vjs-fullscreen');
    } else {
      player.removeClass('vjs-fullscreen');
    }
    player.trigger('fullscreenchange');
  }

  function request(value) {
    setFullscreen(value);
    post(value ? 'enterFullscreen' : 'exitFullscreen');
    return Promise.resolve();
  }

  // On iPhone, and whenever it is framed, Spotlightr's own fullscreen button
  // skips video.js and calls this on the <video>, to enter and to leave.
  function overrideNativeFullscreen() {
    var video = frame.contentWindow.HTMLVideoElement.prototype;
    video.webkitEnterFullscreen = video.webkitEnterFullScreen = function () {
      request(!isFull);
    };
  }

  function hideOwnControls() {
    var style = frame.contentDocument.createElement('style');
    style.textContent = '$_customControlsStyle';
    frame.contentDocument.head.appendChild(style);
  }

  function reportPlayback() {
    try {
      var duration = player.duration();
      post('$spotlightrPlaybackPrefix' + JSON.stringify({
        playing: !player.paused(),
        position: player.currentTime() || 0,
        duration: isFinite(duration) && duration > 0 ? duration : 0,
        rate: player.playbackRate() || 1
      }));
    } catch (error) {}
  }

  function parseTime(text) {
    var parts = String(text).trim().split(':');
    var seconds = 0;
    for (var i = 0; i < parts.length; i++) {
      var value = parseInt(parts[i], 10);
      if (isNaN(value)) return null;
      seconds = seconds * 60 + value;
    }
    return seconds;
  }

  // Spotlightr renders the chapter list only while it is open, so the bridge
  // opens it, reads it on a later tick and closes it again.
  var chaptersRead = false;
  var chapterAttempts = 0;
  var isReadingChapters = false;
  function readChapters() {
    if (chaptersRead || isReadingChapters || chapterAttempts >= 20) return;
    chapterAttempts += 1;
    try {
      var page = frame.contentDocument;
      var icon = page.querySelector('.chapter-markers');
      var button = icon && icon.closest && icon.closest('button');
      // Videos without chapters never get the button: it gives up after the
      // last attempt.
      if (!button) {
        setTimeout(readChapters, 1000);
        return;
      }
      isReadingChapters = true;
      var wasOpen = !!page.querySelector('.markers-list-on');
      if (!wasOpen) button.click();
      setTimeout(function () {
        var chapters = [];
        try {
          var items = page.querySelectorAll('.custom-markers-list-item');
          for (var i = 0; i < items.length; i++) {
            var time = items[i].querySelector('strong');
            var title = items[i].querySelector('span');
            if (!time || !title) continue;
            // Before the video's length is known the first one reads NaN:NaN.
            var start = parseTime(time.textContent);
            if (start === null && i === 0) start = 0;
            if (start === null) continue;
            chapters.push({ start: start, title: title.textContent });
          }
        } catch (error) {}
        if (!wasOpen) {
          try { button.click(); } catch (error) {}
        }
        isReadingChapters = false;
        if (chapters.length) {
          chaptersRead = true;
          post('$spotlightrChaptersPrefix' + JSON.stringify(chapters));
        } else {
          setTimeout(readChapters, 1000);
        }
      }, 300);
    } catch (error) {
      isReadingChapters = false;
    }
  }

  function listenToPlayback() {
    try {
      listenToEvents();
    } catch (error) {}
  }

  function listenToEvents() {
    var events = ['play', 'pause', 'playing', 'timeupdate', 'durationchange',
      'loadedmetadata', 'ratechange', 'seeked', 'ended'];
    for (var i = 0; i < events.length; i++) player.on(events[i], reportPlayback);
    player.on('loadedmetadata', readChapters);
  }

  function blockOutsideLinks() {
    try {
      var page = frame.contentDocument;
      page.addEventListener('click', function (event) {
        var link = event.target.closest && event.target.closest('a[href]');
        if (!link || !link.protocol || link.protocol === 'javascript:') return;
        if (link.protocol !== 'https:' || link.host !== page.location.host) {
          event.preventDefault();
        }
      }, true);
    } catch (error) {}
  }

  frame.addEventListener('load', blockOutsideLinks);

  function connect() {
    player = findPlayer();
    if (!player) {
      attempts += 1;
      if (attempts < 120) setTimeout(connect, 250);
      return;
    }
    player.requestFullscreen = function () { return request(true); };
    player.exitFullscreen = function () { return request(false); };
    player.isFullscreen = function () { return isFull; };
    overrideNativeFullscreen();
    hideOwnControls();
    listenToPlayback();
    post('ready');
    reportPlayback();
    readChapters();
  }

  window.spotlightrIsFrameLoaded = function () {
    try {
      var page = frame.contentDocument;
      return page.location.pathname.indexOf('/watch/') === 0 &&
        !!page.body && page.body.childElementCount > 0;
    } catch (error) {
      return false;
    }
  };

  window.spotlightrHasVideo = function () {
    try {
      return !!findPlayer() || !!frame.contentDocument.querySelector('video');
    } catch (error) {
      return false;
    }
  };

  window.spotlightrPause = function () {
    try {
      if (player) player.pause();
    } catch (error) {}
    try {
      var videos = frame.contentDocument.querySelectorAll('video');
      for (var i = 0; i < videos.length; i++) videos[i].pause();
    } catch (error) {}
  };

  window.spotlightrPlay = function () {
    try {
      var started = player && player.play();
      if (started && started.catch) started.catch(function () {});
    } catch (error) {}
  };

  window.spotlightrSeek = function (seconds) {
    try {
      if (player && isFinite(seconds)) player.currentTime(Math.max(0, seconds));
    } catch (error) {}
  };

  window.spotlightrSetRate = function (rate) {
    try {
      if (player && rate > 0) player.playbackRate(rate);
    } catch (error) {}
  };

  window.spotlightrExitFullscreen = function () {
    if (player && isFull) setFullscreen(false);
  };

  connect();
})();
''';
