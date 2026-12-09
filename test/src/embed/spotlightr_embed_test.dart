import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';

final _embed = Uri.parse(
  'https://example.cdn.spotlightr.com/watch/MTIzNDU2Nw==',
);

void main() {
  group('buildSpotlightrEmbedHtml', () {
    test('puts the player in a fullscreen-capable iframe', () {
      final html = buildSpotlightrEmbedHtml(_embed);

      expect(html, contains('src="$_embed"'));
      expect(html, contains('allow="autoplay; fullscreen" allowfullscreen'));
      expect(html, contains('name="viewport"'));
    });

    test('keeps hostile query values inside the src attribute', () {
      // `Uri` encodes quotes and angle brackets; the ampersand only becomes
      // safe through the HTML escaping.
      final hostile = _embed.replace(
        query: 'a="><script>alert(1)</script>&b=" onload="alert(2)',
      );

      final html = buildSpotlightrEmbedHtml(hostile);

      expect(html, isNot(contains('<script>alert')));
      expect(html, isNot(contains('" onload="')));
      expect(html, contains('&amp;b='));
      expect('<script>'.allMatches(html), hasLength(1));
    });

    test('keeps the iframe on the video host, which Android cannot check', () {
      expect(
        buildSpotlightrEmbedHtml(_embed),
        contains(
          '<meta http-equiv="Content-Security-Policy" '
          'content="frame-src \'self\'">',
        ),
      );
    });

    test('bridge names the channel and every accepted message', () {
      final html = buildSpotlightrEmbedHtml(_embed);

      expect(html, contains('window.$spotlightrChannelName.postMessage'));
      for (final message in SpotlightrBridgeMessage.values) {
        expect(html, contains("'${message.name}'"));
      }
    });

    test('bridge defines the functions Flutter calls', () {
      final html = buildSpotlightrEmbedHtml(_embed);

      expect(html, contains('window.spotlightrPause = '));
      expect(html, contains('window.spotlightrExitFullscreen = '));
      expect(html, contains('window.spotlightrIsFrameLoaded = '));
    });
  });

  group('SpotlightrBridgeMessage.parse', () {
    test('reads the three accepted messages', () {
      expect(
        SpotlightrBridgeMessage.parse('ready'),
        SpotlightrBridgeMessage.ready,
      );
      expect(
        SpotlightrBridgeMessage.parse('enterFullscreen'),
        SpotlightrBridgeMessage.enterFullscreen,
      );
      expect(
        SpotlightrBridgeMessage.parse('exitFullscreen'),
        SpotlightrBridgeMessage.exitFullscreen,
      );
    });

    test('returns null for anything else', () {
      for (final value in ['', 'Ready', 'ready ', 'pause', '{"a":1}']) {
        expect(SpotlightrBridgeMessage.parse(value), isNull, reason: value);
      }
    });
  });

  group('isAllowedSpotlightrNavigation', () {
    bool allows(String url) => isAllowedSpotlightrNavigation(url, _embed);

    test('allows HTTPS on the video host, in any case', () {
      expect(allows('$_embed'), isTrue);
      expect(allows('https://example.cdn.spotlightr.com/'), isTrue);
      expect(allows('https://Example.CDN.spotlightr.com/x'), isTrue);
    });

    test('allows about:blank, used to stop playback', () {
      expect(allows('about:blank'), isTrue);
    });

    test('blocks plain HTTP', () {
      expect(allows('http://example.cdn.spotlightr.com/'), isFalse);
    });

    test('blocks other hosts, other subdomains and look-alikes', () {
      for (final url in [
        'https://example.com/',
        'https://other.cdn.spotlightr.com/watch/abc',
        'https://spotlightr.com/',
        'https://example.cdn.spotlightr.com.evil.com/',
        'https://example.cdn.spotlightr.com@evil.com/',
      ]) {
        expect(allows(url), isFalse, reason: url);
      }
    });

    test('blocks other schemes and text that is not a URL', () {
      expect(allows('javascript:alert(1)'), isFalse);
      expect(allows('about:srcdoc'), isFalse);
      expect(allows('::'), isFalse);
    });
  });
}
