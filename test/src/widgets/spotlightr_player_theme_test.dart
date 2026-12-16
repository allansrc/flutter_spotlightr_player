import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotlightr_player/spotlightr_player.dart';

void main() {
  Future<void> pump(WidgetTester tester, WidgetBuilder builder) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Builder(builder: builder)),
        ),
      );

  group('SpotlightrPlayerTheme defaults', () {
    const theme = SpotlightrPlayerTheme();

    test('are black and white', () {
      expect(theme.backgroundColor, Colors.black);
      expect(theme.foregroundColor, Colors.white);
    });

    testWidgets('show a progress indicator while loading', (tester) async {
      await pump(tester, theme.buildLoading);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('show an icon button that closes', (tester) async {
      var closed = 0;
      await pump(
        tester,
        (context) => theme.buildCloseButton(context, () => closed++, 'Close'),
      );

      await tester.tap(find.byTooltip('Close'));
      expect(closed, 1);
    });

    testWidgets('show the error message and retry button', (tester) async {
      var retried = 0;
      await pump(
        tester,
        (context) => theme.buildError(
          context,
          'Broken',
          onRetry: () => retried++,
          retryLabel: 'Try again',
        ),
      );
      expect(find.text('Broken'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      await tester.tap(find.text('Try again'));
      expect(retried, 1);
    });
  });

  group('SpotlightrPlayerTheme builders', () {
    final theme = SpotlightrPlayerTheme(
      loadingBuilder: (_) => const Text('loading'),
      closeButtonBuilder: (_, onClose, tooltip) =>
          TextButton(onPressed: onClose, child: Text('close: $tooltip')),
      errorBuilder: (_, message, onRetry) =>
          TextButton(onPressed: onRetry, child: Text('error: $message')),
    );

    testWidgets('replace the defaults', (tester) async {
      var closed = 0;
      var retried = 0;
      await pump(
        tester,
        (context) => Column(
          children: [
            theme.buildLoading(context),
            theme.buildCloseButton(context, () => closed++, 'Exit'),
            theme.buildError(context, 'Broken', onRetry: () => retried++),
          ],
        ),
      );

      expect(find.text('loading'), findsOneWidget);
      expect(find.text('error: Broken'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('close: Exit'));
      expect(closed, 1);
      await tester.tap(find.text('error: Broken'));
      expect(retried, 1);
    });

    test('copyWith keeps what is not given', () {
      final copy = theme.copyWith(backgroundColor: Colors.red);
      expect(copy.backgroundColor, Colors.red);
      expect(copy.foregroundColor, Colors.white);
      expect(copy.accentColor, theme.accentColor);
      expect(
        theme.copyWith(accentColor: Colors.amber).accentColor,
        Colors.amber,
      );
      expect(copy.loadingBuilder, same(theme.loadingBuilder));
      expect(copy.errorBuilder, same(theme.errorBuilder));
    });
  });
}
