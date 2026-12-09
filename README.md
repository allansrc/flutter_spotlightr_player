# Spotlightr Player

[![pub package][pub_badge]][pub_link]
[![pub points][pub_points_badge]][pub_score_link]
[![platforms][platforms_badge]][pub_link]
[![License: MIT][license_badge]][license_link]

---

A **Flutter** video player package (`spotlightr_player`) for embedding and controlling [Spotlightr][spotlightr_link] (formerly vooPlayer) videos inside a WebView on **iOS**, **Android**, and **macOS**.

Developed with 💙 by [Allansrc][author_link]

## Features ✨

- **Native Flutter Overlay Controls**: Play/pause, replay, ±10s skip, chapter-segmented progress bar, current chapter pill, playback speed selector (`0.25x`–`4x`), and fullscreen toggle — with automatic fallback to Spotlightr's built-in web controls when the JavaScript bridge is unavailable.
- **Chapter Navigation**: Displays chapter markers along the progress bar and opens the full chapter list in a bottom sheet inline or in a side panel in fullscreen.
- **Landscape Fullscreen**: Enters landscape mode on mobile fullscreen and automatically restores orientation and system bars on exit (including route pops or router redirects).
- **Lifecycle & Scroll Safe**: Automatically pauses playback when the app moves to the background or another route covers the player, and preserves WebView state across list scrolling via `AutomaticKeepAliveClientMixin`.
- **Resilient Loading & Error Handling**: Handles 15-second load timeouts, HTTP/network failures, and automatic reload after WebView render process termination.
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
  spotlightr_player: ^0.2.0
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
        key: ValueKey(embedUri),
        embedUri: embedUri,
        errorMessage: 'The video could not be loaded.',
        exitFullscreenTooltip: 'Exit fullscreen',
        labels: const SpotlightrPlayerLabels(),
        theme: const SpotlightrPlayerTheme(),
      ),
    );
  }
}
```

> ℹ️ **Note**
> Pass `key: ValueKey(embedUri)` to `SpotlightrPlayer` whenever the video URL can change so Flutter recreates the WebView for the new video.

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
| `errorBuilder(context, message)` | Error icon + text |

```dart
final customTheme = SpotlightrPlayerTheme(
  backgroundColor: const Color(0xFF101418),
  foregroundColor: Colors.white,
  accentColor: Colors.amber,
  loadingBuilder: (context) => const Center(
    child: CircularProgressIndicator(),
  ),
  errorBuilder: (context, message) => Center(
    child: Text(message, style: const TextStyle(color: Colors.white)),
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
  settings: 'Configurações',
  chapters: 'Capítulos',
  playbackSpeed: 'Velocidade de reprodução',
  normalSpeed: 'Normal',
  close: 'Fechar',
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
