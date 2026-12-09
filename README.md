# flutter_spotlightr_player

A **Flutter** video player package (`spotlightr_player`) for embedding and controlling **Spotlightr** (formerly vooPlayer) videos inside a WebView on **iOS**, **Android**, and **macOS**, featuring native Flutter overlay controls, chapters, playback speed selection, landscape fullscreen, lifecycle-aware auto-pause, and full theming.

## Features

- **Native Flutter Overlay Controls**: Play/pause, replay, ±10s skip, chapter-segmented progress bar, current chapter pill, playback speed selector (`0.25x`–`4x` / presets), and fullscreen toggle — with automatic fallback to Spotlightr's built-in web controls if the JS bridge cannot attach.
- **Chapter Navigation**: Displays chapter markers along the progress bar and opens the full chapter list in a bottom sheet inline or in a side panel in fullscreen.
- **Landscape Fullscreen**: Enters landscape mode on fullscreen and automatically restores orientation and system bars on exit (including route pop or redirect).
- **Lifecycle & Scroll Safe**: Automatically pauses playback when the app moves to the background or another route covers the player, and preserves WebView state across list scrolling via `AutomaticKeepAliveClientMixin`.
- **Resilient Loading & Error Handling**: Handles 15-second load timeouts, HTTP/network failures, and automatic reload after WebView render process termination.
- **Navigation Guard**: Keeps the WebView locked to the video's Spotlightr HTTPS host and blocks external links and CTAs.
- **Customizable Theme & Localization**: Style loading, error, and close button widgets via `SpotlightrPlayerTheme`, and localize every label via `SpotlightrPlayerLabels`.

## Installation

Add `spotlightr_player` to your `pubspec.yaml`:

```bash
flutter pub add spotlightr_player
```

Or manually:

```yaml
dependencies:
  spotlightr_player: ^0.2.0
```

## Usage

Parse a Spotlightr watch URL with `spotlightrEmbedUriFrom` and pass it to `SpotlightrPlayer`:

```dart
import 'package:flutter/material.dart';
import 'package:spotlightr_player/spotlightr_player.dart';

final embedUri = spotlightrEmbedUriFrom(
  Uri.parse('https://example.cdn.spotlightr.com/watch/MTIzNDU2Nw=='),
); // Returns null if not a valid Spotlightr watch URL.

if (embedUri != null) {
  AspectRatio(
    aspectRatio: 16 / 9,
    child: SpotlightrPlayer(
      key: ValueKey(embedUri), // Change the key to switch videos.
      embedUri: embedUri,
      errorMessage: 'The video could not be loaded.',
      exitFullscreenTooltip: 'Exit fullscreen',
      labels: const SpotlightrPlayerLabels(), // Optional custom labels.
      theme: const SpotlightrPlayerTheme(), // Optional custom theme.
    ),
  );
}
```

## Theming (`SpotlightrPlayerTheme`)

`SpotlightrPlayerTheme` controls the appearance of the container, overlay controls, loading indicator, error view, and fullscreen close button. When builders are omitted, default Material widgets are used.

| Field | Default |
|---|---|
| `backgroundColor` | `Colors.black` |
| `foregroundColor` | `Colors.white` |
| `accentColor` | `Colors.red` |
| `loadingBuilder` | `CircularProgressIndicator` |
| `closeButtonBuilder(context, onClose, tooltip)` | `IconButton` with `Icons.close` |
| `errorBuilder(context, message)` | Error icon + text |

## Localization (`SpotlightrPlayerLabels`)

The package ships with English defaults and no bundled `intl` dependency, allowing your app to provide localized strings in any language via `SpotlightrPlayerLabels` (`play`, `pause`, `replay`, `skipBackward`, `skipForward`, `enterFullscreen`, `settings`, `chapters`, `playbackSpeed`, `normalSpeed`, `close`) along with `errorMessage` and `exitFullscreenTooltip`.

## Platform Setup

- **iOS**: Inline media playback (`allowsInlineMediaPlayback`) is enabled automatically. Add landscape orientations (`UIInterfaceOrientationLandscapeLeft`, `UIInterfaceOrientationLandscapeRight`) to `UISupportedInterfaceOrientations` in your app's `Info.plist` so fullscreen rotation works properly.
- **Android**: Ensure your `MainActivity` handles `orientation|screenSize` in `android:configChanges` inside `AndroidManifest.xml` so rotating into and out of fullscreen does not recreate the activity.
- **macOS**: Ensure outgoing network connections are enabled (`com.apple.security.network.client` set to `true`) in both `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements` so the WebView can load Spotlightr videos.

## Example App

A standalone example app is included in [`example/`](example/):

```bash
cd example
flutter run
```

## Running Tests

```bash
flutter test
```

`test/src/embed/spotlightr_bridge_test.dart` runs the WebView bridge script under Node.js and is skipped automatically if `node` is not installed.

## License

MIT License. See [LICENSE](LICENSE) for details.
