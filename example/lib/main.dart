import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/spotlightr_player.dart';

void main() => runApp(const SpotlightrExampleApp());

/// Ready-made links to check the player's states.
const _presets = <({String label, String url})>[
  (
    label: 'Valid video',
    url: 'https://example.cdn.spotlightr.com/watch/MTIzNDU2Nw==',
  ),
  (
    label: 'Missing video',
    url: 'https://example.cdn.spotlightr.com/watch/missing000',
  ),
  (label: 'Not Spotlightr', url: 'https://www.youtube.com/watch?v=abc123'),
];

/// A theme that replaces every builder, to check that each one is used.
final _customTheme = SpotlightrPlayerTheme(
  backgroundColor: const Color(0xFF1B1035),
  foregroundColor: Colors.amber,
  accentColor: Colors.amber,
  loadingBuilder: (context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 120,
          child: LinearProgressIndicator(color: Colors.amber),
        ),
        SizedBox(height: 8),
        Text('Loading (builder)', style: TextStyle(color: Colors.amber)),
      ],
    ),
  ),
  closeButtonBuilder: (context, onClose, tooltip) => FilledButton.icon(
    onPressed: onClose,
    icon: const Icon(Icons.fullscreen_exit),
    label: Text(tooltip),
  ),
  errorBuilder: (context, message, onRetry) => ColoredBox(
    color: Colors.red.shade900,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'errorBuilder: $message',
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, color: Colors.white),
              label: const Text('Retry', style: TextStyle(color: Colors.white)),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

class SpotlightrExampleApp extends StatelessWidget {
  const SpotlightrExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'spotlightr_player example',
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
      home: const UrlInputPage(),
    );
  }
}

/// First screen: takes the link and opens the player on a new screen.
class UrlInputPage extends StatefulWidget {
  const UrlInputPage({super.key});

  @override
  State<UrlInputPage> createState() => _UrlInputPageState();
}

class _UrlInputPageState extends State<UrlInputPage> {
  final _linkController = TextEditingController(text: _presets.first.url);
  bool _useCustomTheme = false;

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = Uri.tryParse(_linkController.text.trim());
    final embedUri = parsed == null ? null : spotlightrEmbedUriFrom(parsed);
    if (embedUri == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('This is not a Spotlightr video link.')),
        );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerPage(
          embedUri: embedUri,
          theme: _useCustomTheme ? _customTheme : const SpotlightrPlayerTheme(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('spotlightr_player')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _linkController,
            decoration: const InputDecoration(
              labelText: 'Spotlightr link',
              hintText: 'https://<account>.spotlightr.com/watch/<id>',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final preset in _presets)
                ActionChip(
                  label: Text(preset.label),
                  onPressed: () => _linkController.text = preset.url,
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Custom theme'),
            subtitle: const Text('Replaces the colours and every builder'),
            value: _useCustomTheme,
            onChanged: (value) => setState(() => _useCustomTheme = value),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Open player'),
          ),
        ],
      ),
    );
  }
}

/// Second screen: the player inside a list, as a host app would show it.
class PlayerPage extends StatelessWidget {
  const PlayerPage({super.key, required this.embedUri, required this.theme});

  final Uri embedUri;
  final SpotlightrPlayerTheme theme;

  void _openCoveringPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Another screen')),
          body: const Center(
            child: Text(
              'The video should have paused when this screen opened.',
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Player'),
        actions: [
          IconButton(
            tooltip: 'Open another screen on top',
            onPressed: () => _openCoveringPage(context),
            icon: const Icon(Icons.layers),
          ),
        ],
      ),
      // A list, as in a host app: the player must survive scrolling.
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'embedUri: $embedUri',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: SpotlightrPlayer(embedUri: embedUri, theme: theme),
          ),
          const SizedBox(height: 16),
          const _Checklist(),
          // Room to scroll the player off screen and back.
          for (var i = 1; i <= 20; i++) ListTile(title: Text('Scroll item $i')),
        ],
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist();

  static const _items = [
    'Loads with the default and the custom theme',
    '"Missing video" shows the error (within 15 s) with a working Retry button',
    'Paused, the controls stay; playing, only the bar stays',
    'Tapping the video shows the controls, which hide after 3 s',
    'The chapter tag opens the list in a bottom sheet',
    'In fullscreen, the chapter list opens beside the video',
    'The gear changes the playback speed',
    'Fullscreen opens in landscape and its button closes it',
    'Scrolling to the end and back does not reload the video',
    'Opening another screen (top icon) pauses the video',
    'Sending the app to the background pauses the video',
    'Going back to the URL screen stops the audio',
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What to check',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final item in _items) Text('• $item'),
          ],
        ),
      ),
    );
  }
}
