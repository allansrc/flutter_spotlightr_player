import 'package:flutter_test/flutter_test.dart';
import 'package:spotlightr_player/spotlightr_player.dart';

void main() {
  group('SpotlightrPlayerLabels', () {
    test('provides English defaults', () {
      const labels = SpotlightrPlayerLabels();

      expect(labels.play, 'Play');
      expect(labels.pause, 'Pause');
      expect(labels.replay, 'Replay');
      expect(labels.skipBackward, 'Back 10 seconds');
      expect(labels.skipForward, 'Forward 10 seconds');
      expect(labels.enterFullscreen, 'Fullscreen');
      expect(labels.exitFullscreen, 'Exit fullscreen');
      expect(labels.settings, 'Settings');
      expect(labels.chapters, 'Chapters');
      expect(labels.playbackSpeed, 'Playback speed');
      expect(labels.normalSpeed, 'Normal');
      expect(labels.close, 'Close');
      expect(labels.errorMessage, 'The video could not be loaded.');
      expect(labels.retry, 'Retry');
    });

    test('copyWith overrides only provided fields', () {
      const base = SpotlightrPlayerLabels();
      final updated = base.copyWith(
        exitFullscreen: 'Sair da tela cheia',
        errorMessage: 'Erro ao carregar',
        retry: 'Tentar novamente',
      );

      expect(updated.exitFullscreen, 'Sair da tela cheia');
      expect(updated.errorMessage, 'Erro ao carregar');
      expect(updated.retry, 'Tentar novamente');
      expect(updated.play, base.play);
      expect(updated.close, base.close);
    });

    test('supports value equality', () {
      expect(
        const SpotlightrPlayerLabels(retry: 'Retry again'),
        const SpotlightrPlayerLabels(retry: 'Retry again'),
      );
      expect(
        const SpotlightrPlayerLabels(retry: 'Retry again'),
        isNot(const SpotlightrPlayerLabels()),
      );
    });
  });
}
