import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/data/supported_sites.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/downloads/downloads_screen.dart';
import 'package:nexbyte/features/home/home_screen.dart';
import 'package:nexbyte/features/home/more_sites_sheet.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:nexbyte/features/library/library_screen.dart';
import 'package:nexbyte/features/settings/settings_screen.dart';
import 'package:nexbyte/features/settings/update_provider.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// UI/UX checklist M-03, M-04, M-05, M-06, M-15: layouts with large text.

class _FakeLibrary extends LibraryNotifier {
  @override
  List<LibraryItem> build() => [
        for (var i = 1; i <= 2; i++)
          LibraryItem(
            id: 'f$i',
            title: 'Clip $i',
            kind: MediaKind.video,
            meta: 'MP4 · YouTube',
            uri: 'content://x/f$i',
            path: '',
            mime: 'video/mp4',
            createdAt: DateTime(2026, 12, i),
          ),
      ];
}

class _FakeDownloads extends DownloadsNotifier {
  @override
  List<DownloadTask> build() => const [
        DownloadTask(
          id: 't1',
          status: DownloadStatus.downloading,
          etaSeconds: 754,
          request: DownloadRequest(
            url: 'https://example.test/v',
            title: 'Clip',
            platformId: 'youtube',
            platformName: 'YouTube',
            kind: MediaKind.video,
            optionLabel: '720p',
          ),
        ),
      ];
}

/// Shows [home] on a screen of [size] with the text scaled by [scale].
Future<void> _pump(WidgetTester tester, Widget home, {required Size size, required double scale}) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': false});
  final prefs = await SharedPreferences.getInstance();
  final engine = FakeEngine();

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    engineProvider.overrideWithValue(engine),
    updateRepositoryProvider.overrideWithValue(FakeUpdateRepository()),
    libraryProvider.overrideWith(_FakeLibrary.new),
    downloadsProvider.overrideWith(_FakeDownloads.new),
  ]);
  addTearDown(() async {
    container.dispose();
    await engine.close();
  });

  await tester.pumpWidget(const SizedBox()); // a test may show a screen twice: start fresh
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: home),
    ),
  ));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final scale in const [1.0, 2.0]) {
    testWidgets('M-03: the selection bar fits a 320 wide screen at ${scale}x text', (tester) async {
      // Tall on purpose: with large text the header pushes the rows far down, and the list
      // only builds the rows that are near the screen. The width is what this test is about.
      await _pump(tester, const LibraryScreen(), size: const Size(320, 1600), scale: scale);
      await tester.longPress(find.text('Clip 2'));
      await tester.pump(const Duration(seconds: 1));

      expect(tester.takeException(), isNull);
      final count = find.text('1 of 2 selected');
      expect(count, findsOneWidget);
      // The buttons sit under the count, not beside it.
      expect(
        tester.getTopLeft(find.byTooltip('Delete selected')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(count).dy),
      );
      expect(tester.getBottomRight(find.byTooltip('Delete selected')).dx, lessThanOrEqualTo(320));
    });
  }

  testWidgets('M-04: the ETA moves under the speed when the text is large', (tester) async {
    await _pump(tester, const DownloadsScreen(), size: const Size(400, 900), scale: 1);
    expect(tester.getTopLeft(find.text('SLOWEST ETA')).dy, tester.getTopLeft(find.text('SPEED')).dy);

    await _pump(tester, const DownloadsScreen(), size: const Size(400, 900), scale: 2);
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('SLOWEST ETA')).dy,
      greaterThan(tester.getBottomLeft(find.text('SPEED')).dy),
    );
  });

  testWidgets('M-05: the site chips on Home grow with the text', (tester) async {
    await _pump(tester, const HomeScreen(), size: const Size(1200, 3000), scale: 3);
    final strip = find.ancestor(of: find.text('YouTube'), matching: find.byType(SingleChildScrollView)).first;
    expect(tester.getSize(strip).height, greaterThan(44));
    expect(tester.getSize(strip).height, greaterThanOrEqualTo(tester.getSize(find.text('YouTube')).height));
  });

  testWidgets('M-06: rows of the More sites list grow with the text', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(onPressed: () => showMoreSitesSheet(context), child: const Text('open')),
      ),
      size: const Size(1000, 1600),
      scale: 3,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final name = find.text(kMoreSites.first).first;
    final row = find.ancestor(of: name, matching: find.byType(NxRowSemantics)).first;
    expect(tester.getSize(row).height, greaterThan(52));
    expect(tester.getSize(row).height, greaterThanOrEqualTo(tester.getSize(name).height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('M-15: the update chip moves under the app name when the text is large', (tester) async {
    await _pump(tester, const SettingsScreen(), size: const Size(600, 1200), scale: 1);
    final version = find.textContaining('Version ').first;
    final chip = find.text('Check update');
    expect(tester.getTopLeft(chip).dy, lessThan(tester.getBottomLeft(version).dy));

    await _pump(tester, const SettingsScreen(), size: const Size(600, 1200), scale: 2);
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(chip).dy, greaterThan(tester.getBottomLeft(version).dy));
  });
}
