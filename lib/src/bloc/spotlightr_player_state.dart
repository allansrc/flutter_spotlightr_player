import 'package:equatable/equatable.dart';

enum SpotlightrPlayerStatus { loading, ready, error }

/// Where the player's WebView is shown.
///
/// `inline` -> `open` when fullscreen is requested, `open` -> `closing` when
/// the route must go away, and back to `inline` once it is gone. The WebView
/// belongs to the route until then.
enum SpotlightrFullscreen { inline, open, closing }

class SpotlightrPlayerState extends Equatable {
  const SpotlightrPlayerState({
    this.status = SpotlightrPlayerStatus.loading,
    this.isCovered = false,
    this.fullscreen = SpotlightrFullscreen.inline,
  });

  final SpotlightrPlayerStatus status;

  /// Whether another screen is on top of the one that holds the player.
  final bool isCovered;

  final SpotlightrFullscreen fullscreen;

  bool get isLoading => status == SpotlightrPlayerStatus.loading;
  bool get hasError => status == SpotlightrPlayerStatus.error;
  bool get isFullscreen => fullscreen != SpotlightrFullscreen.inline;

  SpotlightrPlayerState copyWith({
    SpotlightrPlayerStatus? status,
    bool? isCovered,
    SpotlightrFullscreen? fullscreen,
  }) => SpotlightrPlayerState(
    status: status ?? this.status,
    isCovered: isCovered ?? this.isCovered,
    fullscreen: fullscreen ?? this.fullscreen,
  );

  @override
  List<Object> get props => [status, isCovered, fullscreen];
}
