import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_state.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_controls.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_panels.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_labels.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_theme.dart';

/// Landscape view of the Spotlightr player.
///
/// With [playback] reporting a player, the app's controls are drawn over the
/// video, and chapters and settings open in a panel beside it. Otherwise
/// Spotlightr keeps its own controls, and a close button is the way out.
///
/// Orientation and system bars are restored in [State.dispose], so every way
/// out restores them, including a router redirect that removes the route.
class SpotlightrFullscreenPage extends StatefulWidget {
  const SpotlightrFullscreenPage({
    super.key,
    required this.child,
    required this.returnsToPortrait,
    required this.onCovered,
    this.exitTooltip,
    this.playback,
    this.labels = const SpotlightrPlayerLabels(),
    this.theme = const SpotlightrPlayerTheme(),
  });

  final Widget child;

  /// Whether the screen was in portrait before fullscreen was opened.
  final bool returnsToPortrait;

  /// Called when another route is pushed on top of this one.
  final VoidCallback onCovered;

  /// Label of the close button. Falls back to [SpotlightrPlayerLabels.exitFullscreen].
  final String? exitTooltip;

  final SpotlightrPlaybackCubit? playback;
  final SpotlightrPlayerLabels labels;
  final SpotlightrPlayerTheme theme;

  @override
  State<SpotlightrFullscreenPage> createState() =>
      _SpotlightrFullscreenPageState();
}

class _SpotlightrFullscreenPageState extends State<SpotlightrFullscreenPage> {
  SpotlightrPanel? _panel;

  bool get _isMobilePlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  String get _exitTooltip => widget.exitTooltip ?? widget.labels.exitFullscreen;

  void _toggle(SpotlightrPanel panel) =>
      setState(() => _panel = _panel == panel ? null : panel);

  void _close() => Navigator.of(context).pop();
  @override
  void initState() {
    super.initState();
    if (_isMobilePlatform) {
      unawaited(
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    // A route being popped is also not current, but it is not covered.
    if (route != null && !route.isCurrent && route.isActive) widget.onCovered();
  }

  @override
  void dispose() {
    if (_isMobilePlatform) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
      // iOS stays in landscape when the restriction is only lifted, and lifting
      // it after asking for portrait rotates back to landscape. So there the app
      // keeps portrait until it is restarted. An empty list hands orientation
      // back to the platform configuration.
      final keepsPortrait =
          widget.returnsToPortrait &&
          defaultTargetPlatform == TargetPlatform.iOS;
      unawaited(
        SystemChrome.setPreferredOrientations([
          if (keepsPortrait) DeviceOrientation.portraitUp,
        ]),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = widget.playback;
    return Scaffold(
      backgroundColor: widget.theme.backgroundColor,
      body: SafeArea(
        child: playback == null
            ? _video(hasControls: false)
            : BlocBuilder<SpotlightrPlaybackCubit, SpotlightrPlaybackState>(
                bloc: playback,
                builder: (context, state) {
                  if (!state.hasControls) return _video(hasControls: false);
                  final panel = _panel;
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      // Beside the video, narrower than it.
                      final width = (constraints.maxWidth * 0.38).clamp(
                        280.0,
                        420.0,
                      );
                      return Row(
                        children: [
                          Expanded(child: _video(hasControls: true)),
                          if (panel != null)
                            SizedBox(
                              width: width,
                              child: Material(
                                child: SpotlightrPanelView(
                                  panel: panel,
                                  state: state,
                                  cubit: playback,
                                  labels: widget.labels,
                                  closesOnChapter: false,
                                  onClose: () => setState(() => _panel = null),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
      ),
    );
  }

  Widget _video({required bool hasControls}) {
    final playback = widget.playback;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (hasControls && playback != null)
          SpotlightrControls(
            cubit: playback,
            labels: widget.labels,
            theme: widget.theme,
            isFullscreen: true,
            fullscreenTooltip: _exitTooltip,
            onFullscreenPressed: _close,
            onChaptersPressed: () => _toggle(SpotlightrPanel.chapters),
            onSettingsPressed: () => _toggle(SpotlightrPanel.settings),
          )
        else
          // Escape hatch while Spotlightr keeps its own controls, in case its
          // button stops working.
          Align(
            alignment: Alignment.topRight,
            child: widget.theme.buildCloseButton(context, _close, _exitTooltip),
          ),
      ],
    );
  }
}
