import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/data/repositories/update_repository.dart';
import 'package:nexbyte/features/settings/update_provider.dart';
import 'package:nexbyte/shared/widgets/update_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// UI/UX checklist H-02: the update screen can always be left, and fits short screens.

ReleaseInfo _release(String notes) => ReleaseInfo(
      tag: 'v1.1.0',
      notes: notes,
      assets: const [ReleaseAsset(name: 'nexbyte-arm64-v8a.apk', url: 'https://example.test/a.apk', size: 10)],
    );

/// A download that only finishes when the test says so.
class _SlowRepository extends FakeUpdateRepository {
  final finish = Completer<void>();

  @override
  Future<File> download(ReleaseAsset asset, String dir, void Function(double) onProgress) async {
    await finish.future;
    return super.download(asset, dir, onProgress);
  }
}

Future<(ProviderContainer, FakeEngine, _SlowRepository)> _harness() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final engine = FakeEngine();
  final repo = _SlowRepository()..latest = _release('');
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(prefs),
    engineProvider.overrideWithValue(engine),
    updateRepositoryProvider.overrideWithValue(repo),
  ]);
  addTearDown(() async {
    container.dispose();
    await engine.close();
    final file = repo.lastFile;
    if (file != null && file.existsSync()) file.deleteSync();
  });
  return (container, engine, repo);
}

void main() {
  final notes = [for (var i = 1; i <= 10; i++) '- A fairly long line about change number $i in this release'].join('\n');

  for (final size in const [Size(320, 640), Size(640, 360)]) {
    for (final status in [UpdateStatus.available, UpdateStatus.downloading, UpdateStatus.ready, UpdateStatus.error]) {
      testWidgets('${status.name} at ${size.width.toInt()}x${size.height.toInt()}: no overflow, can be left',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        var left = 0;

        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: UpdateGate(
              state: UpdateState(status: status, release: _release(notes), message: 'A message from the update'),
              current: '1.0.0',
              onUpdate: () {},
              onInstall: () {},
              onDismiss: () => left++,
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);

        final button = find.text(status == UpdateStatus.downloading ? 'Continue in background' : 'Later');
        await tester.ensureVisible(button);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(button);
        expect(left, 1);
      });
    }
  }

  test('leaving during a download keeps the screen hidden and does not open the installer', () async {
    final (container, engine, repo) = await _harness();
    final notifier = container.read(updateProvider.notifier);
    await notifier.check();
    final download = notifier.startUpdate();
    await pumpEventQueue();
    expect(container.read(updateProvider).status, UpdateStatus.downloading);

    await notifier.dismiss();
    repo.finish.complete();
    await download;

    expect(container.read(updateProvider).status, UpdateStatus.ready);
    expect(container.read(updateProvider).blocksApp, isFalse);
    expect(engine.installedApks, isEmpty);

    // The tap in Settings brings the screen back, with the file already there.
    await notifier.check();
    expect(container.read(updateProvider).blocksApp, isTrue);
    await notifier.install();
    expect(engine.installedApks, hasLength(1));
  });

  test('a download that fails after leaving stays out of the way', () async {
    final (container, _, repo) = await _harness();
    final notifier = container.read(updateProvider.notifier);
    await notifier.check();
    repo.downloadError = const SocketException('offline');
    final download = notifier.startUpdate();
    await pumpEventQueue();

    await notifier.dismiss();
    repo.finish.complete();
    await download;

    expect(container.read(updateProvider).status, UpdateStatus.error);
    expect(container.read(updateProvider).blocksApp, isFalse);
  });
}
