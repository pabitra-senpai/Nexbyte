import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/app.dart';
import 'package:nexbyte/core/router.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/downloads/downloads_screen.dart';
import 'package:nexbyte/features/onboarding/welcome_screen.dart';
import 'package:nexbyte/features/settings/update_provider.dart';
import 'package:nexbyte/shared/widgets/update_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// UI/UX checklist M-07 (touch targets), M-09 (reduce motion), M-16 (empty Downloads button).

const _request = DownloadRequest(
  url: 'https://example.test/v',
  title: 'Clip',
  platformId: 'youtube',
  platformName: 'YouTube',
  kind: MediaKind.video,
  optionLabel: '720p',
);

class _FakeDownloads extends DownloadsNotifier {
  _FakeDownloads(this.tasks);

  final List<DownloadTask> tasks;

  @override
  List<DownloadTask> build() => tasks;
}

const _busy = [
  DownloadTask(id: 't1', status: DownloadStatus.downloading, request: _request),
  DownloadTask(id: 't2', status: DownloadStatus.failed, error: 'No connection', request: _request),
];

Future<void> _pumpDownloads(WidgetTester tester, List<DownloadTask> tasks, {bool reduceMotion = false}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final engine = FakeEngine();
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    engineProvider.overrideWithValue(engine),
    downloadsProvider.overrideWith(() => _FakeDownloads(tasks)),
  ]);
  addTearDown(() async {
    container.dispose();
    await engine.close();
  });

  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: const Scaffold(body: DownloadsScreen()),
    ),
  ));
  await tester.pump(const Duration(seconds: 1));
}

/// The whole app on Home, with a supported link on the clipboard so the offer shows.
Future<void> _pumpHomeWithCopiedLink(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': false});
  final prefs = await SharedPreferences.getInstance();
  firstRunAccepted.value = true;
  appRouter.go('/');

  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') return <String, dynamic>{'text': 'https://youtu.be/dQw4w9WgXcQ'};
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const NexbyteApp()));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

double _minHeight(ButtonStyleButton button) => button.style!.minimumSize!.resolve(const <WidgetState>{})!.height;

void main() {
  testWidgets('M-07: the buttons on Downloads are at least 44 high', (tester) async {
    await _pumpDownloads(tester, _busy);
    for (final label in ['Pause all', 'Retry']) {
      final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));
      expect(_minHeight(button), greaterThanOrEqualTo(44), reason: label);
    }
    final cancel = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Cancel all'));
    expect(_minHeight(cancel), greaterThanOrEqualTo(44));
  });

  testWidgets('M-07: the copied-link offer has 44 high and wide buttons', (tester) async {
    await _pumpHomeWithCopiedLink(tester);
    final go = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'));
    expect(_minHeight(go), greaterThanOrEqualTo(44));
    final never = tester.widget<TextButton>(find.widgetWithText(TextButton, "Don't show again"));
    expect(_minHeight(never), greaterThanOrEqualTo(44));
    final dismiss = tester.getSize(find.byTooltip('Dismiss'));
    expect(dismiss.width, greaterThanOrEqualTo(44));
    expect(dismiss.height, greaterThanOrEqualTo(44));
  });

  testWidgets('M-09: with Remove animations the update screen appears at once', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: Scaffold(
            body: UpdateGate(
              state: const UpdateState(status: UpdateStatus.available),
              current: '1.0.0',
              onUpdate: () {},
              onInstall: () {},
              onDismiss: () {},
            ),
          ),
        ),
      ),
    ));
    final fades = tester.widgetList<TweenAnimationBuilder<double>>(
      find.descendant(of: find.byType(UpdateGate), matching: find.byType(TweenAnimationBuilder<double>)),
    );
    expect(fades, isNotEmpty);
    for (final fade in fades) {
      expect(fade.duration, Duration.zero);
    }
  });

  testWidgets('M-09: download rows do not animate their size with Remove animations', (tester) async {
    await _pumpDownloads(tester, _busy);
    expect(find.byType(AnimatedSize), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await _pumpDownloads(tester, _busy, reduceMotion: true);
    expect(find.byType(AnimatedSize), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('M-09: the copied-link offer still shows and closes with Remove animations', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await _pumpHomeWithCopiedLink(tester);
    expect(find.text('Link copied'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Link copied'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('M-16: the empty Downloads button says where it goes', (tester) async {
    await _pumpDownloads(tester, const []);
    expect(find.text('Go to Home'), findsOneWidget);
    expect(find.text('Paste a link'), findsNothing);
  });
}
