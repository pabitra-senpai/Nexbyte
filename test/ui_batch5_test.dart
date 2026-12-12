import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/layout.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/downloads/downloads_screen.dart';
import 'package:nexbyte/features/format/format_screen.dart';
import 'package:nexbyte/features/format/media_info_provider.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/shared/widgets/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// UI/UX checklist M-08 (width cap) and M-14 (a progress tick rebuilds one row).

const _request = DownloadRequest(
  url: 'https://example.test/v',
  title: 'Clip',
  platformId: 'youtube',
  platformName: 'YouTube',
  kind: MediaKind.video,
  optionLabel: '720p',
);

DownloadTask _task(String id, double progress) =>
    DownloadTask(id: id, status: DownloadStatus.downloading, progress: progress, request: _request);

class _TickDownloads extends DownloadsNotifier {
  @override
  List<DownloadTask> build() => [_task('a', 0.1), _task('b', 0.1), _task('c', 0.1)];

  void tick(String id, double progress) => state = [for (final t in state) t.id == id ? _task(id, progress) : t];
}

void main() {
  testWidgets('M-08: Welcome keeps its content at most 680 wide on a wide screen', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(NxContentFrame), findsOneWidget);
    expect(tester.getSize(find.text('Before you start')).width, lessThanOrEqualTo(kContentMaxWidth));
    expect(tester.getSize(find.byType(NxButton)).width, lessThanOrEqualTo(kContentMaxWidth));
  });

  testWidgets('M-08: Format keeps its content at most 680 wide on a wide screen', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const url = 'https://youtu.be/x';
    await tester.pumpWidget(ProviderScope(
      overrides: [mediaInfoProvider(url).overrideWith((ref) => Completer<MediaInfo>().future)],
      child: const MaterialApp(home: FormatScreen(url: url)),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    // The header row fills the width of the column it sits in.
    final header = find.ancestor(of: find.text('Download'), matching: find.byType(Row)).first;
    expect(tester.getSize(header).width, lessThanOrEqualTo(kContentMaxWidth));
    expect(find.descendant(of: find.byType(NxContentFrame), matching: find.text('Download')), findsOneWidget);
  });

  testWidgets('M-14: progress ticks keep the list working', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final engine = FakeEngine();
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      engineProvider.overrideWithValue(engine),
      downloadsProvider.overrideWith(_TickDownloads.new),
    ]);
    addTearDown(() async {
      container.dispose();
      await engine.close();
    });
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: DownloadsScreen())),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('IN PROGRESS · 3'), findsOneWidget);

    final notifier = container.read(downloadsProvider.notifier) as _TickDownloads;
    for (var i = 1; i <= 5; i++) {
      notifier.tick('b', i / 10);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('IN PROGRESS · 3'), findsOneWidget);
    expect(find.text('Clip'), findsNWidgets(3));
  });
}
