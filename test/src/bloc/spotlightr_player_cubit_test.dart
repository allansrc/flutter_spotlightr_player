import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_player_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_player_state.dart';

void main() {
  final embedUri = Uri.parse('https://video.example.com/watch/abc');
  const timeout = Duration(seconds: 15);
  const loading = SpotlightrPlayerState();
  const ready = SpotlightrPlayerState(status: SpotlightrPlayerStatus.ready);
  const failed = SpotlightrPlayerState(status: SpotlightrPlayerStatus.error);
  const open = SpotlightrPlayerState(fullscreen: SpotlightrFullscreen.open);
  const closing = SpotlightrPlayerState(
    fullscreen: SpotlightrFullscreen.closing,
  );

  late bool videoIsLoaded;
  late List<bool> probes; // The `strict` flag of each probe.
  late int reloads;
  late int pauses;
  late int exits;
  Completer<bool>? pendingProbe;

  SpotlightrPlayerCubit build() => SpotlightrPlayerCubit(
    embedUri: embedUri,
    timeout: timeout,
    probe: ({required strict}) {
      probes.add(strict);
      return pendingProbe?.future ?? Future.value(videoIsLoaded);
    },
    reload: () => reloads++,
    pausePlayer: () async => pauses++,
    exitPlayerFullscreen: () async => exits++,
  );

  setUp(() {
    videoIsLoaded = true;
    probes = [];
    reloads = 0;
    pauses = 0;
    exits = 0;
    pendingProbe = null;
  });

  group('loading', () {
    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'becomes ready when the page finishes with a video',
      build: build,
      act: (cubit) => cubit.onPageFinished(),
      expect: () => [ready],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'keeps loading when the page finishes without a video',
      build: () {
        videoIsLoaded = false;
        return build();
      },
      act: (cubit) => cubit.onPageFinished(),
      expect: () => <SpotlightrPlayerState>[],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'does not probe again once the player is ready',
      build: build,
      act: (cubit) async {
        await cubit.onPageFinished();
        await cubit.onPageFinished();
      },
      expect: () => [ready],
      verify: (_) => expect(probes, hasLength(1)),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'ready is idempotent',
      build: build,
      act: (cubit) => cubit
        ..onReady()
        ..onReady(),
      expect: () => [ready],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'fails when the video page itself fails',
      build: build,
      act: (cubit) => cubit.onLoadError(embedUri.toString()),
      expect: () => [failed],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'ignores failures of other resources',
      build: build,
      act: (cubit) => cubit
        ..onLoadError('https://tracker.example.net/pixel')
        ..onLoadError(null),
      expect: () => <SpotlightrPlayerState>[],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'an HTTP error on the video page fails',
      build: build,
      act: (cubit) => cubit.onHttpError(embedUri),
      expect: () => [failed],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'an HTTP error with no URL fails only when no player shows up',
      build: () {
        videoIsLoaded = false;
        return build();
      },
      act: (cubit) async {
        cubit.onHttpError(null);
        await cubit.onPageFinished();
      },
      expect: () => [failed],
      verify: (_) => expect(probes, [true]),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'an HTTP error with no URL is ignored when a player shows up',
      build: build,
      act: (cubit) async {
        cubit.onHttpError(null);
        await cubit.onPageFinished();
      },
      expect: () => [ready],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'a new load forgets an earlier HTTP error with no URL',
      build: () {
        videoIsLoaded = false;
        return build();
      },
      act: (cubit) async {
        cubit.onHttpError(null);
        cubit.started();
        await cubit.onPageFinished();
        cubit.close();
      },
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(probes, [false]),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'a page that finishes after the cubit closed is not probed',
      build: build,
      act: (cubit) async {
        await cubit.close();
        await cubit.onPageFinished();
      },
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(probes, isEmpty),
    );
  });

  group('load timeout', () {
    test('shows an error when no video is found', () {
      fakeAsync((async) {
        videoIsLoaded = false;
        final cubit = build()..started();
        async.elapse(timeout);
        async.flushMicrotasks();
        expect(cubit.state, failed);
        cubit.close();
      });
    });

    test('shows the player when a video is found', () {
      fakeAsync((async) {
        final cubit = build()..started();
        async.elapse(timeout);
        async.flushMicrotasks();
        expect(cubit.state, ready);
        cubit.close();
      });
    });

    test('uses the strict probe after an HTTP error with no URL', () {
      fakeAsync((async) {
        videoIsLoaded = false;
        final cubit = build()
          ..started()
          ..onHttpError(null);
        async.elapse(timeout);
        async.flushMicrotasks();
        expect(probes, [true]);
        expect(cubit.state, failed);
        cubit.close();
      });
    });

    test('does not fire once ready', () {
      fakeAsync((async) {
        final cubit = build()
          ..started()
          ..onReady();
        async.elapse(timeout * 2);
        async.flushMicrotasks();
        expect(probes, isEmpty);
        expect(cubit.state, ready);
        cubit.close();
      });
    });

    test('is cancelled when the cubit closes', () {
      fakeAsync((async) {
        build()
          ..started()
          ..close();
        async.elapse(timeout * 2);
        async.flushMicrotasks();
        expect(probes, isEmpty);
      });
    });

    test('a probe that never answers fails the load', () {
      fakeAsync((async) {
        pendingProbe = Completer<bool>();
        final cubit = build()..started();
        async.elapse(timeout);
        async.elapse(spotlightrProbeTimeout);
        async.flushMicrotasks();
        expect(cubit.state, failed);
        cubit.close();
      });
    });

    test('a probe from before a reload does not fail the new load', () {
      fakeAsync((async) {
        pendingProbe = Completer<bool>();
        final cubit = build()..started();
        async.elapse(timeout); // Probe in flight for the first load.
        cubit.started(); // The page is loaded again.
        pendingProbe!.complete(false);
        async.flushMicrotasks();
        expect(cubit.state, loading);
        cubit.close();
      });
    });
  });

  group('web process killed', () {
    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'reloads once, then fails',
      build: build,
      act: (cubit) => cubit
        ..onProcessTerminated()
        ..onProcessTerminated(),
      expect: () => [failed],
      verify: (_) => expect(reloads, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'reloads again after a restart that worked',
      build: build,
      act: (cubit) => cubit
        ..onProcessTerminated()
        ..onReady()
        ..onProcessTerminated(),
      expect: () => [ready, loading],
      verify: (_) => expect(reloads, 2),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'goes back to loading from ready',
      build: build,
      seed: () => ready,
      act: (cubit) => cubit.onProcessTerminated(),
      expect: () => [loading],
      verify: (_) => expect(reloads, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'does nothing once in error',
      build: build,
      seed: () => failed,
      act: (cubit) => cubit.onProcessTerminated(),
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(reloads, 0),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'closes fullscreen first, and keeps it until the route is gone',
      build: build,
      seed: () => open,
      act: (cubit) => cubit.onProcessTerminated(),
      expect: () => [closing],
      verify: (_) => expect(reloads, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'a second kill in fullscreen closes it and shows the error',
      build: build,
      seed: () => open,
      act: (cubit) => cubit
        ..onProcessTerminated()
        ..onProcessTerminated(),
      expect: () => [
        closing,
        failed.copyWith(fullscreen: SpotlightrFullscreen.closing),
      ],
    );
  });

  group('fullscreen', () {
    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'opens when requested',
      build: build,
      act: (cubit) => cubit.onEnterFullscreenRequested(),
      expect: () => [open],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'is put back inline when the screen is covered',
      build: build,
      seed: () => const SpotlightrPlayerState(isCovered: true),
      act: (cubit) => cubit.onEnterFullscreenRequested(),
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(exits, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'is not opened after an error',
      build: build,
      seed: () => failed,
      act: (cubit) => cubit.onEnterFullscreenRequested(),
      expect: () => <SpotlightrPlayerState>[],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'a second request while open changes nothing',
      build: build,
      act: (cubit) => cubit
        ..onEnterFullscreenRequested()
        ..onEnterFullscreenRequested(),
      expect: () => [open],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'closing is requested only while open',
      build: build,
      act: (cubit) => cubit
        ..onExitFullscreenRequested()
        ..onEnterFullscreenRequested()
        ..onExitFullscreenRequested()
        ..onExitFullscreenRequested(),
      expect: () => [open, closing],
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'is back inline once the route is gone',
      build: build,
      seed: () => closing,
      act: (cubit) => cubit.onFullscreenClosed(),
      expect: () => [loading],
      verify: (_) => expect(exits, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'closed while inline only resets the page',
      build: build,
      act: (cubit) => cubit.onFullscreenClosed(),
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(exits, 1),
    );
  });

  group('covered', () {
    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'covering pauses, and uncovering does not',
      build: build,
      act: (cubit) => cubit
        ..setCovered(isCovered: true)
        ..setCovered(isCovered: false),
      expect: () => [const SpotlightrPlayerState(isCovered: true), loading],
      verify: (_) => expect(pauses, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'covering twice emits once and pauses each time',
      build: build,
      act: (cubit) => cubit
        ..setCovered(isCovered: true)
        ..setCovered(isCovered: true),
      expect: () => [const SpotlightrPlayerState(isCovered: true)],
      verify: (_) => expect(pauses, 2),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'its own fullscreen route does not cover the player',
      build: build,
      seed: () => open,
      act: (cubit) => cubit.setCovered(isCovered: true),
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(pauses, 0),
    );

    test('pause does nothing after close', () async {
      final cubit = build();
      await cubit.close();
      cubit.pause();
      expect(pauses, 0);
    });
  });

  group('retry', () {
    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'reloads when in error and resets the restart allowance',
      build: build,
      act: (cubit) => cubit
        ..onProcessTerminated()
        ..onProcessTerminated()
        ..retry()
        ..onProcessTerminated(),
      expect: () => [failed, loading],
      verify: (_) => expect(reloads, 3),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'does nothing while loading or ready',
      build: build,
      act: (cubit) => cubit
        ..retry()
        ..onReady()
        ..retry(),
      expect: () => [ready],
      verify: (_) => expect(reloads, 0),
    );

    test('does nothing after close', () async {
      final cubit = build()..onLoadError(embedUri.toString());
      await cubit.close();
      cubit.retry();
      expect(reloads, 0);
    });
  });

  group('updateEmbedUri', () {
    final nextUri = Uri.parse('https://video.example.com/watch/xyz');

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'switches URI, closes fullscreen, and reloads',
      build: build,
      seed: () => ready.copyWith(fullscreen: SpotlightrFullscreen.open),
      act: (cubit) => cubit
        ..updateEmbedUri(nextUri)
        ..onLoadError(embedUri.toString())
        ..onLoadError(nextUri.toString()),
      expect: () => [
        loading.copyWith(fullscreen: SpotlightrFullscreen.closing),
        failed.copyWith(fullscreen: SpotlightrFullscreen.closing),
      ],
      verify: (_) => expect(reloads, 1),
    );

    blocTest<SpotlightrPlayerCubit, SpotlightrPlayerState>(
      'does nothing when given the same URI',
      build: build,
      seed: () => ready,
      act: (cubit) => cubit.updateEmbedUri(embedUri),
      expect: () => <SpotlightrPlayerState>[],
      verify: (_) => expect(reloads, 0),
    );

    test('cancels an earlier load timeout', () {
      fakeAsync((async) {
        videoIsLoaded = false;
        final cubit = build()..started();
        async.elapse(const Duration(seconds: 10));
        cubit.updateEmbedUri(nextUri);
        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        expect(cubit.state, loading);
        cubit.close();
      });
    });

    test('does nothing after close', () async {
      final cubit = build();
      await cubit.close();
      cubit.updateEmbedUri(nextUri);
      expect(reloads, 0);
    });
  });
}
