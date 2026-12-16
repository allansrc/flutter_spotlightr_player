# Spotlightr Player

[![pub package][pub_badge]][pub_link]
[![pub points][pub_points_badge]][pub_score_link]
[![platforms][platforms_badge]][pub_link]
[![License: MIT][license_badge]][license_link]

---

A **Flutter** video player package (`spotlightr_player`) for embedding and controlling [Spotlightr][spotlightr_link] (formerly vooPlayer) videos inside a WebView on **iOS**, **Android**, and **macOS**.

Developed with 💙 by [Allansrc][author_link]

## Features ✨

- **Native Flutter Overlay Controls**: Play/pause, replay, ±10s skip, chapter-segmented progress bar, current chapter pill, playback speed selector (`0.5x`–`2x`), and fullscreen toggle — with automatic fallback to Spotlightr's built-in web controls when the JavaScript bridge is unavailable.
- **Chapter Navigation**: Displays chapter markers along the progress bar and opens the full chapter list in a bottom sheet inline or in a side panel in fullscreen.
- **Landscape Fullscreen**: Enters landscape mode on mobile fullscreen and automatically restores orientation and system bars on exit (including route pops or router redirects).
- **Lifecycle & Scroll Safe**: Automatically pauses playback when the app moves to the background or another route covers the player, and preserves WebView state across list scrolling via `AutomaticKeepAliveClientMixin`.
- **Resilient Loading & Error Handling**: Handles 15-second load timeouts, HTTP/network failures, a built-in Retry action on errors, and automatic reload after WebView render process termination.
- **Navigation Guard**: Keeps the WebView locked to the video's Spotlightr HTTPS host and blocks external links and CTAs.
- **Customizable Theme & Localization**: Style every wrapper and control element via `SpotlightrPlayerTheme`, and localize all labels via `SpotlightrPlayerLabels`.

---

## Quick Start 🚀

### Installing 🧑‍💻

```sh
flutter pub add spotlightr_player
```

Or add `spotlightr_player` manually to your `pubspec.yaml`:

```yaml
dependencies:
  spotlightr_player: ^0.2.1
```

### Usage 💡

Parse a Spotlightr watch URL with `spotlightrEmbedUriFrom` and pass it to `SpotlightrPlayer`:

```dart
import 'package:flutter/material.dart';
import 'package:spotlightr_player/spotlightr_player.dart';

class SpotlightrVideoView extends StatelessWidget {
  const SpotlightrVideoView({super.key, required this.videoUrl});

  final String videoUrl;

  @override
  Widget build(BuildContext context) {
    final embedUri = spotlightrEmbedUriFrom(Uri.parse(videoUrl));
    if (embedUri == null) {
      return const Text('Invalid Spotlightr URL');
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: SpotlightrPlayer(
        embedUri: embedUri,
        labels: const SpotlightrPlayerLabels(),
        theme: const SpotlightrPlayerTheme(),
      ),
    );
  }
}
```

> ℹ️ **Note**
> Changing `embedUri` automatically reloads the WebView for the new video. Pass `labels` and `theme` only when customizing texts or appearance.

---

## Customization 🎨

### Theming (`SpotlightrPlayerTheme`)

`SpotlightrPlayerTheme` controls the appearance of the player container, overlay controls, loading indicator, error view, and fullscreen close button. When builders are omitted, default Material widgets are used.

| Field | Default |
|---|---|
| `backgroundColor` | `Colors.black` |
| `foregroundColor` | `Colors.white` |
| `accentColor` | `Colors.red` |
| `loadingBuilder` | `CircularProgressIndicator` |
| `closeButtonBuilder(context, onClose, tooltip)` | `IconButton` with `Icons.close` |
| `errorBuilder(context, message, onRetry)` | Error icon + text + Retry button |

```dart
final customTheme = SpotlightrPlayerTheme(
  backgroundColor: const Color(0xFF101418),
  foregroundColor: Colors.white,
  accentColor: Colors.amber,
  loadingBuilder: (context) => const Center(
    child: CircularProgressIndicator(),
  ),
  errorBuilder: (context, message, onRetry) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, style: const TextStyle(color: Colors.white)),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  ),
);
```

### Localization (`SpotlightrPlayerLabels`)

The package ships with English defaults and no bundled `intl` dependency, so your app can pass localized strings in any language via `SpotlightrPlayerLabels`:

```dart
const ptBrLabels = SpotlightrPlayerLabels(
  play: 'Reproduzir',
  pause: 'Pausar',
  replay: 'Assistir novamente',
  skipBackward: 'Voltar 10 segundos',
  skipForward: 'Avançar 10 segundos',
  enterFullscreen: 'Tela cheia',
  exitFullscreen: 'Sair da tela cheia',
  settings: 'Configurações',
  chapters: 'Capítulos',
  playbackSpeed: 'Velocidade de reprodução',
  normalSpeed: 'Normal',
  close: 'Fechar',
  errorMessage: 'Não foi possível carregar o vídeo.',
  retry: 'Tentar novamente',
);
```

---

## Platform Setup 📱

- **iOS**: Inline media playback (`allowsInlineMediaPlayback`) is enabled automatically. Add landscape orientations to `UISupportedInterfaceOrientations` in `ios/Runner/Info.plist` so fullscreen rotation works properly:

```xml
<key>UISupportedInterfaceOrientations</key>
<array>
  <string>UIInterfaceOrientationPortrait</string>
  <string>UIInterfaceOrientationLandscapeLeft</string>
  <string>UIInterfaceOrientationLandscapeRight</string>
</array>
```

- **Android**: Ensure your `MainActivity` handles `orientation|screenSize` in `android:configChanges` inside `android/app/src/main/AndroidManifest.xml` so rotating into and out of fullscreen does not recreate the activity:

```xml
<activity
  android:name=".MainActivity"
  android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode" />
```

- **macOS**: Ensure outgoing network connections are enabled in both `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements` so the WebView can load Spotlightr videos:

```xml
<key>com.apple.security.network.client</key>
<true/>
```

---

## Example App 🧪

A standalone example app is included in [`example/`](example/) for testing on **iOS**, **Android**, and **macOS**:

```sh
cd example
flutter run
```

## Running Tests ✅

```sh
flutter test
```

> ℹ️ **Note**
> `test/src/embed/spotlightr_bridge_test.dart` runs the WebView bridge script under Node.js and is skipped automatically if `node` is not installed.

---

## Roadmap 🗺️

Planned areas of improvement for `spotlightr_player` (in no fixed release order):

### Programmatic Control & App Integration
- Public `SpotlightrPlayerController` (`play`, `pause`, `seekTo`, `setRate`, `enterFullscreen`, `exitFullscreen`, `reload`) with reactive playback state.
- Initial configuration & lifecycle hooks (`initialPosition`, `autoPlay`, `initialPlaybackRate`, configurable `pauseOnBackground` / `pauseWhenCovered`) and event callbacks (`onReady`, `onPositionChanged`, `onEnded`, `onChaptersLoaded`, `onError`, `onFullscreenChanged`).
- Custom Spotlightr domain (CNAME) support in `spotlightrEmbedUriFrom` for white-label accounts.
- Decouple the public API from `flutter_bloc` to minimize dependency constraints for host apps.

### Enhanced Playback Controls & Accessibility
- Buffering indicator and buffered range visualization on the progress bar.
- Volume / mute controls, closed captions (CC) / subtitle track selector, and video quality selector.
- Modern player gestures (double-tap left/right to seek, long-press for `2x` speed, scrub timestamp preview) and configurable skip duration & playback rates.
- Custom `controlsBuilder`, opt-in native Spotlightr web controls, and full panel theming via `SpotlightrPlayerTheme`.
- Accessibility improvements, including semantic slider actions (`onIncrease` / `onDecrease`) for screen readers and `48×48dp` minimum touch targets.

### Cross-Platform & Desktop Experience
- First-class desktop interactions (mouse hover control reveal, fullscreen cursor auto-hide, keyboard shortcuts).
- **Linux** desktop platform support.
- **Windows** desktop platform support.
- **Flutter Web** platform support.
- Picture-in-Picture (PiP) support.

### Bridge Resilience & Pre-1.0 Polish
- Direct JavaScript extraction of chapters and metadata (reducing DOM scraping reliance, with DOM fallback).
- Bridge fallback observability (`onBridgeFallback` / debug logging hook).
- Public API surface cleanup before `1.0.0`.

---

## License 📄

MIT License. See [LICENSE](LICENSE) for details.

[author_link]: https://github.com/allansrc
[license_badge]: https://img.shields.io/badge/license-MIT-blue.svg
[license_link]: https://opensource.org/licenses/MIT
[platforms_badge]: https://img.shields.io/badge/platform-android%20%7C%20ios%20%7C%20macos-blue.svg
[pub_badge]: https://img.shields.io/pub/v/spotlightr_player.svg
[pub_link]: https://pub.dev/packages/spotlightr_player
[pub_points_badge]: https://img.shields.io/pub/points/spotlightr_player
[pub_score_link]: https://pub.dev/packages/spotlightr_player/score
[spotlightr_link]: https://spotlightr.com
