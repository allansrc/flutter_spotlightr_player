import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_state.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_progress_bar.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_time.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_labels.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_theme.dart';

/// How long the controls stay after a tap while the video plays.
const spotlightrControlsTimeout = Duration(seconds: 3);

/// The app's controls, drawn over the video in place of Spotlightr's.
///
/// They stay while the video is paused. While it plays only the progress bar
/// shows; a tap brings the controls back for [spotlightrControlsTimeout], and
/// another tap hides them.
class SpotlightrControls extends StatefulWidget {
  const SpotlightrControls({
    super.key,
    required this.cubit,
    required this.labels,
    required this.theme,
    required this.isFullscreen,
    required this.fullscreenTooltip,
    required this.onFullscreenPressed,
    required this.onChaptersPressed,
    required this.onSettingsPressed,
  });

  final SpotlightrPlaybackCubit cubit;
  final SpotlightrPlayerLabels labels;
  final SpotlightrPlayerTheme theme;
  final bool isFullscreen;

  /// Label of the button that enters or, in fullscreen, leaves fullscreen.
  final String fullscreenTooltip;

  final VoidCallback onFullscreenPressed;
  final VoidCallback onChaptersPressed;
  final VoidCallback onSettingsPressed;

  @override
  State<SpotlightrControls> createState() => _SpotlightrControlsState();
}

class _SpotlightrControlsState extends State<SpotlightrControls> {
  var _isShown = false;
  Duration? _dragPosition;
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  /// Shows the controls and restarts the countdown that hides them.
  void _show() {
    _hideTimer?.cancel();
    if (!_isShown) setState(() => _isShown = true);
    _hideTimer = Timer(spotlightrControlsTimeout, () {
      if (mounted && _dragPosition == null) setState(() => _isShown = false);
    });
  }

  void _hide() {
    _hideTimer?.cancel();
    if (_isShown) setState(() => _isShown = false);
  }

  void _onVideoTapped(bool isVisible) {
    if (!widget.cubit.state.isPlaying) return;
    if (isVisible) {
      _hide();
    } else {
      _show();
    }
  }

  /// Runs a control's action and keeps the controls up a while longer.
  VoidCallback _action(VoidCallback action) => () {
    action();
    _show();
  };

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
      bloc: widget.cubit,
      listenWhen: (previous, current) =>
          previous.isPlaying != current.isPlaying,
      // Pausing keeps them up for good; playing starts the countdown.
      listener: (_, state) => state.isPlaying ? _show() : _hideTimer?.cancel(),
      builder: (context, state) {
        final isVisible = !state.isPlaying || _isShown || _dragPosition != null;
        final position = _dragPosition ?? state.position;
        final theme = widget.theme;
        final edge = widget.isFullscreen ? 16.0 : 8.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _onVideoTapped(isVisible),
              child: AnimatedOpacity(
                opacity: isVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: ColoredBox(
                  color: theme.backgroundColor.withValues(alpha: 0.3),
                ),
              ),
            ),
            IgnorePointer(
              ignoring: !isVisible,
              child: AnimatedOpacity(
                opacity: isVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Stack(
                  children: [
                    PositionedDirectional(
                      top: edge / 2,
                      end: edge / 2,
                      child: _RoundButton(
                        theme: theme,
                        tooltip: widget.labels.settings,
                        icon: Icons.settings,
                        onPressed: _action(widget.onSettingsPressed),
                        filled: false,
                      ),
                    ),
                    Center(
                      // Shrinks in a narrow player instead of overflowing.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _RoundButton(
                              theme: theme,
                              tooltip: widget.labels.skipBackward,
                              icon: Icons.replay_10,
                              onPressed: _action(widget.cubit.skipBackward),
                              size: 44,
                            ),
                            const SizedBox(width: 24),
                            _RoundButton(
                              theme: theme,
                              tooltip: state.isPlaying
                                  ? widget.labels.pause
                                  : state.hasEnded
                                  ? widget.labels.replay
                                  : widget.labels.play,
                              icon: state.isPlaying
                                  ? Icons.pause
                                  : state.hasEnded
                                  ? Icons.replay
                                  : Icons.play_arrow,
                              onPressed: _action(widget.cubit.togglePlay),
                              size: 60,
                            ),
                            const SizedBox(width: 24),
                            _RoundButton(
                              theme: theme,
                              tooltip: widget.labels.skipForward,
                              icon: Icons.forward_10,
                              onPressed: _action(widget.cubit.skipForward),
                              size: 44,
                            ),
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: edge,
                      end: edge / 2,
                      bottom: edge / 2 + spotlightrProgressBarHeight,
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: _Pill(
                                    theme: theme,
                                    child: Text(
                                      '${formatSpotlightrTime(position)} / '
                                      '${formatSpotlightrTime(state.duration)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.fade,
                                      softWrap: false,
                                    ),
                                  ),
                                ),
                                if (state.chapter case final chapter?) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: _Pill(
                                      theme: theme,
                                      tooltip: widget.labels.chapters,
                                      onPressed: _action(
                                        widget.onChaptersPressed,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              shortenSpotlightrTitle(
                                                chapter.title,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 2),
                                          Icon(
                                            Icons.chevron_right,
                                            size: 18,
                                            color: theme.foregroundColor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          _RoundButton(
                            theme: theme,
                            tooltip: widget.fullscreenTooltip,
                            icon: widget.isFullscreen
                                ? Icons.fullscreen_exit
                                : Icons.fullscreen,
                            onPressed: widget.onFullscreenPressed,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            PositionedDirectional(
              start: widget.isFullscreen ? edge : 0,
              end: widget.isFullscreen ? edge : 0,
              bottom: widget.isFullscreen ? edge / 2 : 0,
              height: spotlightrProgressBarHeight,
              child: SpotlightrProgressBar(
                position: position,
                duration: state.duration,
                chapterStarts: [for (final c in state.chapters) c.start],
                isInteractive: isVisible,
                playedColor: theme.accentColor,
                trackColor: theme.foregroundColor.withValues(alpha: 0.35),
                semanticLabel: formatSpotlightrTime(position),
                onDragStart: () => _hideTimer?.cancel(),
                onDragUpdate: (value) => setState(() => _dragPosition = value),
                onSeek: (value) {
                  setState(() => _dragPosition = null);
                  widget.cubit.seekTo(value);
                  if (state.isPlaying) _show();
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.theme,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.size = 40,
    this.filled = true,
  });

  final SpotlightrPlayerTheme theme;
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: size * 0.55,
        color: theme.foregroundColor,
        style: IconButton.styleFrom(
          backgroundColor: filled
              ? theme.backgroundColor.withValues(alpha: 0.45)
              : Colors.transparent,
        ),
        icon: Icon(icon),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.theme,
    required this.child,
    this.tooltip,
    this.onPressed,
  });

  final SpotlightrPlayerTheme theme;
  final Widget child;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final content = Material(
      color: theme.backgroundColor.withValues(alpha: 0.45),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: DefaultTextStyle(
            style: TextStyle(
              color: theme.foregroundColor,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            child: child,
          ),
        ),
      ),
    );
    final label = tooltip;
    return label == null ? content : Tooltip(message: label, child: content);
  }
}
