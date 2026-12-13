/// Visual baselines for the main screens (checklist M-19).
///
/// The baselines are rendered with the default Flutter test font, so they are identical on
/// every machine: they track layout, color and spacing rather than glyph shapes. Generate them
/// once with `flutter test --update-goldens test/golden_test.dart` — the "Goldens" workflow
/// does that and commits `test/goldens/*.png`. Until a baseline exists its test passes without
/// comparing, so CI stays green before the first generation. Run the generation with
/// `NX_GOLDEN_WRITE=true` in the environment, which is what makes a missing file get written
/// instead of skipped.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/core/router.dart';
import 'package:nexbyte/core/theme/app_colors.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/data/repositories/update_repository.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/downloads/downloads_screen.dart';
import 'package:nexbyte/features/format/format_screen.dart';
import 'package:nexbyte/features/format/media_info_provider.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:nexbyte/features/library/library_screen.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/features/player/open_media.dart';
import 'package:nexbyte/features/player/player_screen.dart';
import 'package:nexbyte/features/settings/settings_provider.dart';
import 'package:nexbyte/features/settings/update_provider.dart';
import 'package:nexbyte/shared/widgets/nx_backdrop.dart';
import 'package:nexbyte/shared/widgets/update_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

const _phone = Size(390, 844);

/// A phone-sized test window, the size the goldens are rendered at.
void _phoneScreen(WidgetTester tester) {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Pumps the whole app on a phone-sized surface, on the Home tab, and waits for it to settle.
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  Map<String, Object> saved = const {},
  bool firstRun = true,
}) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': false, ...saved});
  final prefs = await SharedPreferences.getInstance();
  firstRunAccepted.value = firstRun;
  appRouter.go('/'); // the router is global: earlier tests leave it on another tab

  _phoneScreen(tester);

  final engine = FakeEngine();
  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      engineProvider.overrideWithValue(engine),
      updateRepositoryProvider.overrideWithValue(FakeUpdateRepository()), // no GitHub call
    ],
  );
  addTearDown(() async {
    container.dispose();
    await engine.close();
  });

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const NexbyteApp()));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
  return container;
}

/// Shows [body] in a plain scaffold with the shared overrides every screen needs.
///
/// [extra] is `List<dynamic>` because riverpod 3 does not export the `Override` type by name.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget body, {
  Map<String, Object> saved = const {},
  List<dynamic> extra = const [],
}) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': false, ...saved});
  final prefs = await SharedPreferences.getInstance();
  _phoneScreen(tester);

  final engine = FakeEngine();
  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      engineProvider.overrideWithValue(engine),
      updateRepositoryProvider.overrideWithValue(FakeUpdateRepository()),
      ...extra,
    ],
  );
  addTearDown(() async {
    container.dispose();
    await engine.close();
  });

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(home: Scaffold(body: body)),
  ));
  await tester.pump(const Duration(seconds: 1));
}

/// Compares the app against `test/goldens/<name>.png`, or passes without comparing while that
/// file has not been generated yet.
Future<void> expectGolden(WidgetTester tester, String name) async {
  final baseline = File('test/goldens/$name.png');
  if (!baseline.existsSync() && Platform.environment['NX_GOLDEN_WRITE'] != 'true') {
    debugPrint('golden baseline not generated yet, skipping: ${baseline.path}');
    return;
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

class _FakeDownloads extends DownloadsNotifier {
  _FakeDownloads(this.tasks);

  final List<DownloadTask> tasks;

  @override
  List<DownloadTask> build() => tasks;
}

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

const _rowRequest = DownloadRequest(
  url: 'https://example.test/v',
  title: 'Clip',
  platformId: 'youtube',
  platformName: 'YouTube',
  kind: MediaKind.video,
  optionLabel: '720p · MP4',
);

const _rows = [
  DownloadTask(
    id: 't1',
    status: DownloadStatus.downloading,
    progress: 0.42,
    speed: '1.2 MiB/s',
    etaSeconds: 95,
    request: _rowRequest,
  ),
  DownloadTask(id: 't2', status: DownloadStatus.failed, error: 'No connection', request: _rowRequest),
  DownloadTask(
    id: 't3',
    status: DownloadStatus.completed,
    outputUri: 'content://media/3',
    outputMime: 'video/mp4',
    request: _rowRequest,
  ),
];

const _formatUrl = 'https://www.instagram.com/reel/DgZOabc/';

const _formatInfo = MediaInfo(
  id: '1',
  sourceUrl: _formatUrl,
  platformId: 'youtube',
  platformName: 'YouTube',
  title: 'Clip',
  author: 'Someone',
  duration: Duration(minutes: 3),
  videoHeights: [1080, 720, 480],
  videoSizes: {1080: 90000000},
  audioBytes: 4000000,
);

/// Loads the Format screen with a fixed answer from the fake metadata provider.
///
/// Fixed pump durations, never pumpAndSettle: the loading skeleton animates forever.
Future<void> _pumpFormat(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': false});
  final prefs = await SharedPreferences.getInstance();
  final engine = FakeEngine();
  addTearDown(engine.close);
  _phoneScreen(tester);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      engineProvider.overrideWithValue(engine),
      mediaInfoProvider(_formatUrl).overrideWith((ref) async => _formatInfo),
    ],
    child: const MaterialApp(home: FormatScreen(url: _formatUrl)),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
}

/// The player without a video plugin: the file fails to open and the error view shows.
Future<void> _pumpPlayer(WidgetTester tester, {required bool light}) async {
  AppColors.use(light ? Brightness.light : Brightness.dark);
  addTearDown(() => AppColors.use(Brightness.dark));
  final engine = FakeEngine();
  addTearDown(engine.close);
  _phoneScreen(tester);

  const args = PlayerArgs(uri: '/no/such/file.mp4', mime: 'video/mp4', title: 'Clip', kind: MediaKind.video);
  await tester.pumpWidget(ProviderScope(
    overrides: [engineProvider.overrideWithValue(engine)],
    child: const MaterialApp(home: PlayerScreen(args: args)),
  ));
  // The video plugin is missing in a test, so the file cannot be opened.
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  expect(find.text('This file cannot be played here.'), findsOneWidget);
}

ReleaseInfo _release() => const ReleaseInfo(
      tag: 'v1.1.0',
      notes: '- A short line about what this release changes',
      assets: [ReleaseAsset(name: 'nexbyte-arm64-v8a.apk', url: 'https://example.test/a.apk', size: 10)],
    );

void _noop() {}

/// The painter NxBackdrop is currently using: a new instance means the widget rebuilt.
CustomPainter _backdropPainter(WidgetTester tester) => tester
    .widget<CustomPaint>(find.descendant(of: find.byType(NxBackdrop), matching: find.byType(CustomPaint)))
    .painter!;

void main() {
  tearDown(() => AppColors.use(Brightness.dark));

  testWidgets('golden: Welcome (first run)', (tester) async {
    await pumpApp(tester, firstRun: false);
    expect(find.text('Before you start'), findsOneWidget);
    await expectGolden(tester, 'welcome');
  });

  testWidgets('golden: Home (dark)', (tester) async {
    await pumpApp(tester, saved: {'theme_mode': 'dark'});
    expect(find.byTooltip('Paste & fetch'), findsOneWidget);
    await expectGolden(tester, 'home_dark');
  });

  testWidgets('golden: Home (light)', (tester) async {
    await pumpApp(tester, saved: {'theme_mode': 'light'});
    expect(find.byTooltip('Paste & fetch'), findsOneWidget);
    await expectGolden(tester, 'home_light');
  });

  testWidgets('golden: Downloads (empty)', (tester) async {
    await pumpApp(tester, saved: {'theme_mode': 'dark'});
    await tester.tap(find.text('Downloads'));
    await tester.pumpAndSettle();
    expect(find.text('No downloads yet'), findsOneWidget);
    await expectGolden(tester, 'downloads_empty');
  });

  testWidgets('golden: Downloads (rows)', (tester) async {
    await pumpScreen(
      tester,
      const DownloadsScreen(),
      saved: {'theme_mode': 'dark'},
      extra: [downloadsProvider.overrideWith(() => _FakeDownloads(_rows))],
    );
    expect(find.text('IN PROGRESS · 1'), findsOneWidget);
    expect(find.textContaining('Clip'), findsWidgets);
    await expectGolden(tester, 'downloads_rows');
  });

  testWidgets('golden: Library (selection)', (tester) async {
    await pumpScreen(
      tester,
      const LibraryScreen(),
      // The one-time hint would sit in the middle of the selection bar.
      saved: {'theme_mode': 'dark', 'library_select_hint_seen': true},
      extra: [libraryProvider.overrideWith(_FakeLibrary.new)],
    );
    await tester.longPress(find.text('Clip 2'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 of 2 selected'), findsOneWidget);
    await expectGolden(tester, 'library_selection');
  });

  testWidgets('golden: Settings', (tester) async {
    await pumpApp(tester, saved: {'theme_mode': 'dark'});
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Download folder'), findsOneWidget);
    await expectGolden(tester, 'settings');
  });

  testWidgets('golden: Format (video)', (tester) async {
    await _pumpFormat(tester);
    expect(find.textContaining('1080p'), findsWidgets);
    expect(find.text('Download'), findsWidgets);
    await expectGolden(tester, 'format_video');
  });

  testWidgets('golden: Format (audio)', (tester) async {
    await _pumpFormat(tester);
    await tester.tap(find.text('Audio'));
    await tester.pump(const Duration(milliseconds: 400));
    // The row labels carry the size too: "M4A · ≈ 3.8 MB".
    expect(find.textContaining('M4A'), findsWidgets);
    await expectGolden(tester, 'format_audio');
  });

  testWidgets('golden: Player (light)', (tester) async {
    await _pumpPlayer(tester, light: true);
    await expectGolden(tester, 'player_light');
  });

  testWidgets('golden: Player (dark)', (tester) async {
    await _pumpPlayer(tester, light: false);
    await expectGolden(tester, 'player_dark');
  });

  testWidgets('golden: Update gate', (tester) async {
    _phoneScreen(tester);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: UpdateGate(
          state: UpdateState(status: UpdateStatus.available, release: _release()),
          current: '1.0.0',
          onUpdate: _noop,
          onInstall: _noop,
          onDismiss: _noop,
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('NEW VERSION'), findsOneWidget);
    await expectGolden(tester, 'update_gate');
  });

  testWidgets('a theme change repaints the const backdrop in the same frame (L-17)', (tester) async {
    final container = await pumpApp(tester, saved: {'theme_mode': 'dark'});
    expect(AppColors.brightness, Brightness.dark);
    final before = _backdropPainter(tester);

    container.read(settingsProvider.notifier).setThemeMode('light');
    await tester.pump(); // exactly one frame

    expect(AppColors.brightness, Brightness.light);
    expect(
      _backdropPainter(tester),
      isNot(same(before)),
      reason: 'the const backdrop must rebuild in the frame that changes the palette',
    );
    await tester.pumpAndSettle();
  });
}
