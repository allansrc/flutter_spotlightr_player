import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_state.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';

void main() {
  late List<String> scripts;

  SpotlightrPlaybackCubit build() => SpotlightrPlaybackCubit(
    runScript: (script) async => scripts.add(script),
  );

  const report = SpotlightrPlaybackReport(
    isPlaying: false,
    position: Duration(seconds: 30),
    duration: Duration(seconds: 100),
    rate: 1,
  );
  const reported = SpotlightrPlaybackState(
    hasControls: true,
    position: Duration(seconds: 30),
    duration: Duration(seconds: 100),
  );
  const chapters = [
    SpotlightrChapter(start: Duration.zero, title: 'One'),
    SpotlightrChapter(start: Duration(seconds: 40), title: 'Two'),
  ];

  setUp(() => scripts = []);

  group('SpotlightrPlaybackState', () {
    test('finds the chapter being played', () {
      final state = reported.copyWith(chapters: chapters);

      expect(state.chapter?.title, 'One');
      expect(
        state.copyWith(position: const Duration(seconds: 40)).chapterIndex,
        1,
      );
      expect(reported.chapter, isNull);
    });

    test('has ended only when paused at the end', () {
      final atEnd = reported.copyWith(position: const Duration(seconds: 100));

      expect(atEnd.hasEnded, isTrue);
      expect(atEnd.copyWith(isPlaying: true).hasEnded, isFalse);
      expect(reported.hasEnded, isFalse);
    });
  });

  blocTest<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
    'shows the controls once the page reports',
    build: build,
    act: (cubit) => cubit
      ..onReport(report)
      ..onChapters(chapters),
    expect: () => [reported, reported.copyWith(chapters: chapters)],
  );

  blocTest<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
    'plays and pauses at once, then tells the page',
    build: build,
    seed: () => reported,
    act: (cubit) => cubit
      ..togglePlay()
      ..togglePlay(),
    expect: () => [reported.copyWith(isPlaying: true), reported],
    verify: (_) =>
        expect(scripts, [spotlightrPlayScript, spotlightrPauseScript]),
  );

  blocTest<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
    'starts over when played at the end',
    build: build,
    seed: () => reported.copyWith(position: const Duration(seconds: 100)),
    act: (cubit) => cubit.play(),
    expect: () => [
      reported.copyWith(isPlaying: true, position: Duration.zero),
    ],
  );

  blocTest<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
    'skips 10 seconds, kept inside the video',
    build: build,
    seed: () => reported.copyWith(position: const Duration(seconds: 95)),
    act: (cubit) => cubit
      ..skipForward()
      ..seekTo(const Duration(seconds: 5))
      ..skipBackward(),
    expect: () => [
      reported.copyWith(position: const Duration(seconds: 100)),
      reported.copyWith(position: const Duration(seconds: 5)),
      reported.copyWith(position: Duration.zero),
    ],
    verify: (_) => expect(scripts, [
      spotlightrSeekScript(100),
      spotlightrSeekScript(5),
      spotlightrSeekScript(0),
    ]),
  );

  blocTest<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
    'changes the speed',
    build: build,
    seed: () => reported,
    act: (cubit) => cubit.setRate(1.5),
    expect: () => [reported.copyWith(rate: 1.5)],
    verify: (_) => expect(scripts, [spotlightrRateScript(1.5)]),
  );

  blocTest<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
    'forgets the old page on reset',
    build: build,
    seed: () => reported.copyWith(chapters: chapters),
    act: (cubit) => cubit.reset(),
    expect: () => [const SpotlightrPlaybackState()],
  );

  test('ignores everything once closed', () async {
    final cubit = build();
    await cubit.close();

    cubit
      ..onReport(report)
      ..play()
      ..seekTo(Duration.zero)
      ..setRate(2)
      ..reset();

    expect(scripts, isEmpty);
  });
}
