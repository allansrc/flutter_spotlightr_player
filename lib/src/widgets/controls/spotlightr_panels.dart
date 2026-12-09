import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_cubit.dart';
import 'package:spotlightr_player/src/bloc/spotlightr_playback_state.dart';
import 'package:spotlightr_player/src/embed/spotlightr_embed.dart';
import 'package:spotlightr_player/src/widgets/controls/spotlightr_time.dart';
import 'package:spotlightr_player/src/widgets/spotlightr_player_labels.dart';

/// What a chapters or settings panel shows.
enum SpotlightrPanel { chapters, settings }

/// Title bar of a panel, with its close button.
class SpotlightrPanelHeader extends StatelessWidget {
  const SpotlightrPanelHeader({
    super.key,
    required this.title,
    required this.closeTooltip,
    required this.onClose,
  });

  final String title;
  final String closeTooltip;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: closeTooltip,
            onPressed: onClose,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

/// A chapters or settings panel: header, then the list. Used for the bottom
/// sheet inline and for the side panel in fullscreen.
class SpotlightrPanelView extends StatelessWidget {
  const SpotlightrPanelView({
    super.key,
    required this.panel,
    required this.state,
    required this.cubit,
    required this.labels,
    required this.onClose,
    required this.closesOnChapter,
  });

  final SpotlightrPanel panel;
  final SpotlightrPlaybackState state;
  final SpotlightrPlaybackCubit cubit;
  final SpotlightrPlayerLabels labels;
  final VoidCallback onClose;

  /// Whether picking a chapter also closes the panel.
  final bool closesOnChapter;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpotlightrPanelHeader(
          title: switch (panel) {
            SpotlightrPanel.chapters => labels.chapters,
            SpotlightrPanel.settings => labels.playbackSpeed,
          },
          closeTooltip: labels.close,
          onClose: onClose,
        ),
        const Divider(height: 1),
        Flexible(
          child: switch (panel) {
            SpotlightrPanel.chapters => SpotlightrChaptersList(
              state: state,
              onSelected: (chapter) {
                cubit.seekTo(chapter.start);
                if (closesOnChapter) onClose();
              },
            ),
            SpotlightrPanel.settings => SpotlightrSpeedList(
              rate: state.rate,
              normalLabel: labels.normalSpeed,
              onSelected: (rate) {
                cubit.setRate(rate);
                onClose();
              },
            ),
          },
        ),
      ],
    );
  }
}

/// The chapters, with the one being played highlighted.
class SpotlightrChaptersList extends StatelessWidget {
  const SpotlightrChaptersList({
    super.key,
    required this.state,
    required this.onSelected,
  });

  final SpotlightrPlaybackState state;
  final ValueChanged<SpotlightrChapter> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final current = state.chapterIndex;
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: state.chapters.length,
      itemBuilder: (context, index) {
        final chapter = state.chapters[index];
        final isCurrent = index == current;
        return ListTile(
          selected: isCurrent,
          selectedTileColor: colors.surfaceContainerHighest,
          selectedColor: colors.onSurface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(chapter.title),
          subtitle: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                formatSpotlightrTime(chapter.start),
                style: TextStyle(
                  color: colors.onPrimaryContainer,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          onTap: () => onSelected(chapter),
        );
      },
    );
  }
}

/// The playback speeds, with the current one checked.
class SpotlightrSpeedList extends StatelessWidget {
  const SpotlightrSpeedList({
    super.key,
    required this.rate,
    required this.normalLabel,
    required this.onSelected,
  });

  final double rate;
  final String normalLabel;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final option in spotlightrPlaybackRates)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: SizedBox(
              width: 24,
              child: (option - rate).abs() < 0.01
                  ? const Icon(Icons.check)
                  : null,
            ),
            title: Text(
              option == 1 ? normalLabel : formatSpotlightrRate(option),
            ),
            onTap: () => onSelected(option),
          ),
      ],
    );
  }
}
