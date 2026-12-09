## 0.2.0

* Add macOS desktop platform support (skips unsupported WKWebView background color call and mobile-only `SystemChrome` orientation/UI mode calls on macOS).
* Support `equatable` `3.x` (relaxed constraint to `>=2.0.7 <4.0.0`).

## 0.1.0

* Initial release of `spotlightr_player`.
* Spotlightr (formerly vooPlayer) WebView player with native Flutter overlay controls (play/pause, replay, ±10s skip, chapter-segmented progress bar, current chapter pill, playback speed selector, and fullscreen toggle).
* Automatic fallback to Spotlightr's built-in web controls when the JavaScript bridge is unavailable.
* Chapter navigation via bottom sheet inline and side panel in fullscreen.
* Landscape fullscreen mode with automatic orientation and system UI restoration.
* Lifecycle-aware auto-pause when the app moves to the background or another route covers the player, plus scroll keep-alive.
* Resilient loading with 15-second timeout, error handling, automatic reload after WebView render process termination, and Spotlightr HTTPS navigation guard.
* Customizable theming via `SpotlightrPlayerTheme` and localization via `SpotlightrPlayerLabels`.
