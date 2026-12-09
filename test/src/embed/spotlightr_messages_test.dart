import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';

void main() {
  group('scripts sent to the page', () {
    test('seek only passes a finite, non-negative number', () {
      expect(
        spotlightrSeekScript(65.5),
        'window.spotlightrSeek && window.spotlightrSeek(65.500);',
      );
      expect(spotlightrSeekScript(-3), contains('spotlightrSeek(0.000)'));
      expect(
        spotlightrSeekScript(double.nan),
        contains('spotlightrSeek(0.000)'),
      );
      expect(
        spotlightrSeekScript(double.infinity),
        contains('spotlightrSeek(0.000)'),
      );
    });

    test('rate stays between 0.25 and 4', () {
      expect(
        spotlightrRateScript(1.5),
        'window.spotlightrSetRate && window.spotlightrSetRate(1.50);',
      );
      expect(spotlightrRateScript(10), contains('spotlightrSetRate(4.00)'));
      expect(spotlightrRateScript(0), contains('spotlightrSetRate(0.25)'));
      expect(
        spotlightrRateScript(double.nan),
        contains('spotlightrSetRate(1.00)'),
      );
    });
  });

  group('SpotlightrPlaybackReport.parse', () {
    test('reads a playback message', () {
      expect(
        SpotlightrPlaybackReport.parse(
          'playback:{"playing":true,"position":61.5,"duration":940.1,"rate":1.5}',
        ),
        const SpotlightrPlaybackReport(
          isPlaying: true,
          position: Duration(milliseconds: 61500),
          duration: Duration(milliseconds: 940100),
          rate: 1.5,
        ),
      );
    });

    test('falls back to normal speed for a bad rate', () {
      expect(
        SpotlightrPlaybackReport.parse(
          'playback:{"playing":false,"position":0,"duration":0,"rate":"x"}',
        )?.rate,
        1,
      );
    });

    test('rejects anything else', () {
      for (final message in [
        'ready',
        'playback:',
        'playback:not json',
        'playback:[]',
        'playback:{"playing":"yes","position":0,"duration":0}',
        'playback:{"playing":true,"position":-1,"duration":0}',
        'playback:{"playing":true,"position":0,"duration":999999}',
        'chapters:{"playing":true,"position":0,"duration":0}',
      ]) {
        expect(
          SpotlightrPlaybackReport.parse(message),
          isNull,
          reason: message,
        );
      }
    });
  });

  group('parseSpotlightrChapters', () {
    test('reads the chapters, sorted by start', () {
      expect(
        parseSpotlightrChapters(
          'chapters:[{"start":61,"title":" Two "},{"start":0,"title":"One"}]',
        ),
        const [
          SpotlightrChapter(start: Duration.zero, title: 'One'),
          SpotlightrChapter(start: Duration(seconds: 61), title: 'Two'),
        ],
      );
    });

    test('drops malformed entries and shortens long titles', () {
      final chapters = parseSpotlightrChapters(
        'chapters:[1,{"start":-1,"title":"a"},{"start":2,"title":""},'
        '{"start":3},{"start":4,"title":"${'x' * 300}"}]',
      );

      expect(chapters, hasLength(1));
      expect(chapters!.single.title, hasLength(200));
    });

    test('rejects anything else', () {
      expect(parseSpotlightrChapters('ready'), isNull);
      expect(parseSpotlightrChapters('chapters:{}'), isNull);
      expect(parseSpotlightrChapters('chapters:oops'), isNull);
    });
  });
}
