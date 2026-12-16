import 'package:material_ui/material_ui.dart';

/// Builds the button that leaves fullscreen.
typedef SpotlightrCloseButtonBuilder =
    Widget Function(BuildContext context, VoidCallback onClose, String tooltip);

/// Builds what is shown in place of the video when it cannot be played.
typedef SpotlightrErrorBuilder =
    Widget Function(BuildContext context, String message, VoidCallback onRetry);

/// Look of the parts of [SpotlightrPlayer] drawn around Spotlightr's page,
/// including the controls drawn over it.
///
/// Every builder is optional: plain Material widgets are used when it is null.
@immutable
class SpotlightrPlayerTheme {
  const SpotlightrPlayerTheme({
    this.backgroundColor = Colors.black,
    this.foregroundColor = Colors.white,
    this.accentColor = Colors.red,
    this.loadingBuilder,
    this.closeButtonBuilder,
    this.errorBuilder,
  });

  /// Behind the video, while it loads and in fullscreen.
  final Color backgroundColor;

  /// Loading indicator, close button icon, error message and the icons and
  /// texts of the controls.
  final Color foregroundColor;

  /// Played part of the progress bar.
  final Color accentColor;

  final WidgetBuilder? loadingBuilder;
  final SpotlightrCloseButtonBuilder? closeButtonBuilder;
  final SpotlightrErrorBuilder? errorBuilder;

  SpotlightrPlayerTheme copyWith({
    Color? backgroundColor,
    Color? foregroundColor,
    Color? accentColor,
    WidgetBuilder? loadingBuilder,
    SpotlightrCloseButtonBuilder? closeButtonBuilder,
    SpotlightrErrorBuilder? errorBuilder,
  }) {
    return SpotlightrPlayerTheme(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      foregroundColor: foregroundColor ?? this.foregroundColor,
      accentColor: accentColor ?? this.accentColor,
      loadingBuilder: loadingBuilder ?? this.loadingBuilder,
      closeButtonBuilder: closeButtonBuilder ?? this.closeButtonBuilder,
      errorBuilder: errorBuilder ?? this.errorBuilder,
    );
  }

  Widget buildLoading(BuildContext context) =>
      loadingBuilder?.call(context) ??
      Center(
        child: SizedBox.square(
          dimension: 32,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: foregroundColor,
          ),
        ),
      );

  Widget buildCloseButton(
    BuildContext context,
    VoidCallback onClose,
    String tooltip,
  ) =>
      closeButtonBuilder?.call(context, onClose, tooltip) ??
      IconButton(
        tooltip: tooltip,
        onPressed: onClose,
        icon: const Icon(Icons.close),
        color: foregroundColor,
        style: IconButton.styleFrom(
          backgroundColor: backgroundColor.withValues(alpha: 0.54),
        ),
      );

  Widget buildError(
    BuildContext context,
    String message, {
    required VoidCallback onRetry,
    String retryLabel = 'Retry',
  }) =>
      errorBuilder?.call(context, message, onRetry) ??
      ColoredBox(
        color: backgroundColor,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, color: foregroundColor, size: 36),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: TextStyle(color: foregroundColor),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: Icon(Icons.refresh, color: foregroundColor),
                  label: Text(
                    retryLabel,
                    style: TextStyle(color: foregroundColor),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: foregroundColor,
                    side: BorderSide(
                      color: foregroundColor.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
