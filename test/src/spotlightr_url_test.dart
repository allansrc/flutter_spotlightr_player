import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/spotlightr_player.dart';

Uri? _parse(String url) => spotlightrEmbedUriFrom(Uri.parse(url));

void main() {
  group('spotlightrEmbedUriFrom', () {
    test('keeps watch links on an account host', () {
      expect(
        _parse('https://example.cdn.spotlightr.com/watch/MTIzNDU2Nw=='),
        Uri.parse('https://example.cdn.spotlightr.com/watch/MTIzNDU2Nw=='),
      );
    });

    test('keeps the query, including repeated keys', () {
      expect(
        _parse('https://video.spotlightr.com/watch/abc1234?a=1&t=2&t=3'),
        Uri.parse('https://video.spotlightr.com/watch/abc1234?a=1&t=2&t=3'),
      );
    });

    test('accepts the bare host and upper-case hosts', () {
      expect(_parse('https://spotlightr.com/watch/abc1234'), isNotNull);
      expect(_parse('https://VIDEO.Spotlightr.com/watch/abc1234'), isNotNull);
    });

    test('drops extra path segments after the id', () {
      expect(
        _parse('https://video.spotlightr.com/watch/abc1234/extra'),
        Uri.parse('https://video.spotlightr.com/watch/abc1234'),
      );
    });

    test('rejects other hosts, paths and ids', () {
      for (final url in [
        'https://evil.com/watch/abc1234',
        'https://notspotlightr.com/watch/abc1234',
        'https://video.spotlightr.com/',
        'https://video.spotlightr.com/about',
        'https://video.spotlightr.com/watch/ab',
        'https://video.spotlightr.com/watch/a%20b%20c%20d',
      ]) {
        expect(_parse(url), isNull, reason: url);
      }
    });
  });
}
