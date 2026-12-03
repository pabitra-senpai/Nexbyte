import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/messenger.dart';
import 'package:nexbyte/core/utils/formatters.dart';
import 'package:nexbyte/features/format/download_request_builder.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';

/// Phase 5 (shared search field, label-free time, toasts with an action, language popup).

void main() {
  group('formatEta has no label of its own', () {
    test('seconds, minutes, hours', () {
      expect(formatEta(42), '42 sec');
      expect(formatEta(65), '1 min');
      expect(formatEta(754), '12 min');
      expect(formatEta(3600), '1 hr');
      expect(formatEta(3725), '1 hr 2 min');
    });

    test('unknown or finished time is null', () {
      expect(formatEta(null), isNull);
      expect(formatEta(0), isNull);
      expect(formatEta(-1), isNull);
    });

    test('the word "left" is never part of it, so a heading above it cannot say it twice', () {
      for (final s in [1, 59, 60, 3599, 3600, 90000]) {
        expect(formatEta(s), isNot(contains('left')));
      }
    });
  });

  group('playlist size helpers used by the inline size line', () {
    test('the estimate grows with the count and is smaller for audio', () {
      expect(playlistEstimateBytes(count: 0, audio: false), isNull);
      expect(playlistEstimateBytes(count: 2, audio: false), 2 * kPlaylistVideoEstimateBytes);
      expect(playlistEstimateBytes(count: 2, audio: true), 2 * kPlaylistAudioEstimateBytes);
    });
  });

  testWidgets('NxSearchField: the clear button shows with text, empties the field and calls onClear', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    var cleared = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NxSearchField(
          controller: controller,
          hint: 'Search things',
          onChanged: changes.add,
          onClear: () => cleared++,
        ),
      ),
    ));
    expect(find.byTooltip('Clear search'), findsNothing); // nothing typed yet

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    expect(changes.last, 'abc');
    expect(find.byTooltip('Clear search'), findsOneWidget);
    // The touch area is at least 44 x 44.
    final size = tester.getSize(find.byTooltip('Clear search'));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(controller.text, '');
    expect(changes.last, '');
    expect(cleared, 1);
    expect(find.byTooltip('Clear search'), findsNothing);
  });

  testWidgets('NxSearchField: the button also follows text set by the screen', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NxSearchField(controller: controller, hint: 'Search', onChanged: (_) {})),
    ));
    controller.text = 'hello';
    await tester.pump();
    expect(find.byTooltip('Clear search'), findsOneWidget);
    controller.clear();
    await tester.pump();
    expect(find.byTooltip('Clear search'), findsNothing);
  });

  testWidgets('showToast can carry one action button, and tapping it runs the action', (tester) async {
    var shared = 0;
    await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: rootMessengerKey,
      home: const Scaffold(body: SizedBox()),
    ));
    showToast('Backup saved', actionLabel: 'Share', onAction: () => shared++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Backup saved'), findsOneWidget);
    await tester.tap(find.text('Share'));
    await tester.pump();
    expect(shared, 1);
  });

  testWidgets('showToast without an action shows no button', (tester) async {
    await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: rootMessengerKey,
      home: const Scaffold(body: SizedBox()),
    ));
    showToast('Just a note');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Just a note'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
  });

  group('language popup', () {
    Future<void> open(WidgetTester tester, void Function(Set<String>?) onResult) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => onResult(await showLanguageSheet(
                context,
                title: 'Languages',
                options: const [('en', 'English'), ('es', 'Spanish')],
                selected: {'en'},
              )),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('dismissing without a change closes it at once', (tester) async {
      Set<String>? result = {'unset'};
      await open(tester, (r) => result = r);
      await tester.tapAt(const Offset(4, 4)); // the dark area around the popup
      await tester.pumpAndSettle();
      expect(find.text('Languages'), findsNothing);
      expect(find.text('Save your choice?'), findsNothing);
      expect(result, isNull);
    });

    testWidgets('dismissing after a change asks; Discard keeps the old choice', (tester) async {
      Set<String>? result = {'unset'};
      await open(tester, (r) => result = r);
      await tester.tap(find.text('Spanish'));
      await tester.pump();
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.text('Save your choice?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Languages'), findsNothing);
      expect(result, isNull); // null = the earlier choice stays
    });

    testWidgets('dismissing after a change asks; Save returns the new choice', (tester) async {
      Set<String>? result;
      await open(tester, (r) => result = r);
      await tester.tap(find.text('Spanish'));
      await tester.pump();
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(result, {'en', 'es'});
    });

    testWidgets('Done after a change returns it without asking', (tester) async {
      Set<String>? result;
      await open(tester, (r) => result = r);
      await tester.tap(find.text('Spanish'));
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Save your choice?'), findsNothing);
      expect(result, {'en', 'es'});
    });
  });
}
