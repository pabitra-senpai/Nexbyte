import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/supported_sites.dart';
import 'package:nexbyte/features/home/more_sites_sheet.dart';

void main() {
  test('the list is filled, has no empty names and no duplicates', () {
    expect(kMoreSites.length, greaterThan(500));
    expect(kMoreSites.every((s) => s.trim().isNotEmpty), isTrue);
    final lower = kMoreSites.map((s) => s.toLowerCase()).toList();
    expect(lower.toSet().length, lower.length);
  });

  test('the sites that have their own card are not listed again', () {
    final lower = kMoreSites.map((s) => s.toLowerCase()).toSet();
    for (final n in [
      'youtube', 'instagram', 'facebook', 'pinterest', 'vimeo', 'dailymotion', 'soundcloud',
      'tiktok', 'reddit', 'twitch', 'bilibili', 'threads', 'snapchat', 'linkedin',
    ]) {
      expect(lower.contains(n), isFalse, reason: n);
    }
  });

  test('the count label is a whole number of hundreds with a plus', () {
    expect(moreSitesCountLabel(), matches(RegExp(r'^[0-9,]+\+$')));
  });

  testWidgets('the sheet filters the list and says so when nothing matches', (tester) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMoreSitesSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('More sites'), findsOneWidget);

    final first = kMoreSites.first;
    await tester.enterText(find.byType(TextField), first);
    await tester.pump();
    expect(find.text(first), findsWidgets);

    await tester.enterText(find.byType(TextField), 'qqzzxx');
    await tester.pump();
    expect(find.textContaining('No match here'), findsOneWidget);
  });

  testWidgets('pulling the top of the sheet down closes it, a short pull springs back', (tester) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMoreSitesSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('More sites'), findsOneWidget);

    // A short, slow pull: the sheet stays open.
    final gesture = await tester.startGesture(tester.getCenter(find.text('More sites')));
    await gesture.moveBy(const Offset(0, 60));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('More sites'), findsOneWidget);

    // A long pull closes it.
    await tester.drag(find.text('More sites'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('More sites'), findsNothing);
  });

  testWidgets('no match offers "Paste a link", which closes the sheet and says so', (tester) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    bool? answer;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answer = await showMoreSitesSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Paste a link'), findsNothing); // there are results: no button yet

    await tester.enterText(find.byType(TextField), 'qqzzxx');
    await tester.pump();
    expect(find.text('Paste a link'), findsOneWidget);

    await tester.tap(find.text('Paste a link'));
    await tester.pumpAndSettle();
    expect(find.text('More sites'), findsNothing);
    expect(answer, isTrue);
  });

  testWidgets('a short landscape screen does not overflow', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showMoreSitesSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('More sites'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField), 'qqzzxx');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
