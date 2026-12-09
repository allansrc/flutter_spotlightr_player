import 'package:material_ui/material_ui.dart';

/// Height of the progress bar's touch area.
const spotlightrProgressBarHeight = 24.0;

/// Progress bar split at each chapter, which can be tapped or dragged to seek.
///
/// The track sits at the bottom of the bar, so the bar can rest on the bottom
/// edge of the video. When not [isInteractive] it is drawn thin, without the
/// thumb, and lets touches through.
class SpotlightrProgressBar extends StatelessWidget {
  const SpotlightrProgressBar({
    super.key,
    required this.position,
    required this.duration,
    required this.chapterStarts,
    required this.isInteractive,
    required this.playedColor,
    required this.trackColor,
    required this.semanticLabel,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onSeek,
  });

  final Duration position;
  final Duration duration;

  /// Where the gaps between chapters go.
  final List<Duration> chapterStarts;

  final bool isInteractive;
  final Color playedColor;
  final Color trackColor;
  final String semanticLabel;
  final VoidCallback onDragStart;
  final ValueChanged<Duration> onDragUpdate;
  final ValueChanged<Duration> onSeek;

  Duration _positionAt(double dx, double width) {
    if (width <= 0 || duration <= Duration.zero) return Duration.zero;
    final fraction = (dx / width).clamp(0.0, 1.0);
    return duration * fraction;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final bar = CustomPaint(
          size: Size(width, spotlightrProgressBarHeight),
          painter: _ProgressPainter(
            position: position,
            duration: duration,
            chapterStarts: chapterStarts,
            isInteractive: isInteractive,
            playedColor: playedColor,
            trackColor: trackColor,
          ),
        );
        if (!isInteractive) return IgnorePointer(child: bar);
        return Semantics(
          label: semanticLabel,
          slider: true,
          value: _percent(position),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) =>
                onSeek(_positionAt(details.localPosition.dx, width)),
            onHorizontalDragStart: (details) {
              onDragStart();
              onDragUpdate(_positionAt(details.localPosition.dx, width));
            },
            onHorizontalDragUpdate: (details) =>
                onDragUpdate(_positionAt(details.localPosition.dx, width)),
            onHorizontalDragEnd: (_) => onSeek(position),
            onHorizontalDragCancel: () => onSeek(position),
            child: bar,
          ),
        );
      },
    );
  }

  String _percent(Duration value) {
    if (duration <= Duration.zero) return '0%';
    final percent = value.inMilliseconds * 100 ~/ duration.inMilliseconds;
    return '${percent.clamp(0, 100)}%';
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter({
    required this.position,
    required this.duration,
    required this.chapterStarts,
    required this.isInteractive,
    required this.playedColor,
    required this.trackColor,
  });

  static const _gap = 2.0;
  static const _thumbRadius = 6.0;

  final Duration position;
  final Duration duration;
  final List<Duration> chapterStarts;
  final bool isInteractive;
  final Color playedColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final trackHeight = isInteractive ? 4.0 : 3.0;
    // Room below the track for the thumb, so it is not cut by the video edge.
    final centerY =
        size.height - (isInteractive ? _thumbRadius : trackHeight / 2);
    final total = duration.inMicroseconds;
    final played = total <= 0
        ? 0.0
        : (position.inMicroseconds / total).clamp(0.0, 1.0) * size.width;

    final cuts = <double>[
      for (final start in chapterStarts)
        if (total > 0 && start > Duration.zero && start < duration)
          start.inMicroseconds / total * size.width,
    ];
    final edges = [0.0, ...cuts, size.width];
    final track = Paint()..color = trackColor;
    final playedPaint = Paint()..color = playedColor;
    for (var i = 0; i < edges.length - 1; i++) {
      final left = edges[i] + (i == 0 ? 0 : _gap / 2);
      final right = edges[i + 1] - (i == edges.length - 2 ? 0 : _gap / 2);
      if (right <= left) continue;
      final rect = Rect.fromLTRB(
        left,
        centerY - trackHeight / 2,
        right,
        centerY + trackHeight / 2,
      );
      canvas.drawRect(rect, track);
      if (played > left) {
        canvas.drawRect(
          Rect.fromLTRB(left, rect.top, played.clamp(left, right), rect.bottom),
          playedPaint,
        );
      }
    }
    if (isInteractive) {
      canvas.drawCircle(Offset(played, centerY), _thumbRadius, playedPaint);
    }
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.position != position ||
      old.duration != duration ||
      old.chapterStarts != chapterStarts ||
      old.isInteractive != isInteractive ||
      old.playedColor != playedColor ||
      old.trackColor != trackColor;
}
