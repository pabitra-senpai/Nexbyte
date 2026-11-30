import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/settings/engine_update_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// Lets every pending microtask and zero-delay timer run.
Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<(ProviderContainer, FakeEngine)> setup({required bool wifi}) async {
  SharedPreferences.setMockInitialValues({'auto_update_engine': true, 'auto_retry': false});
  final sp = await SharedPreferences.getInstance();
  final fake = FakeEngine()..wifi = wifi;
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(sp),
    engineProvider.overrideWithValue(fake),
  ]);
  addTearDown(() async {
    container.dispose();
    await fake.close();
  });
  // The update check reads the download queue; let the queue finish its own start-up work first,
  // or that work would run after the test has ended and the container is gone.
  container.read(downloadsProvider);
  await settle();
  return (container, fake);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('yt-dlp update and mobile data', () {
    test('the automatic update never uses mobile data', () async {
      final (c, fake) = await setup(wifi: false);
      final r = await c.read(engineUpdateProvider.notifier).check(auto: true);
      expect(r, EngineCheck.skipped);
      expect(fake.engineUpdateCalls, 0);
    });

    test('the automatic update runs on Wi-Fi', () async {
      final (c, fake) = await setup(wifi: true);
      final r = await c.read(engineUpdateProvider.notifier).check(auto: true);
      expect(r, EngineCheck.updated);
      expect(fake.engineUpdateCalls, 1);
    });

    test('a manual update on mobile data asks first and downloads nothing', () async {
      final (c, fake) = await setup(wifi: false);
      final r = await c.read(engineUpdateProvider.notifier).check(auto: false);
      expect(r, EngineCheck.needsMobileData);
      expect(fake.engineUpdateCalls, 0);
    });

    test('a manual update on mobile data goes on once the person agrees', () async {
      final (c, fake) = await setup(wifi: false);
      final r = await c.read(engineUpdateProvider.notifier).check(auto: false, allowMobileData: true);
      expect(r, EngineCheck.updated);
      expect(fake.engineUpdateCalls, 1);
    });

    test('a manual update on Wi-Fi does not ask', () async {
      final (c, fake) = await setup(wifi: true);
      final r = await c.read(engineUpdateProvider.notifier).check(auto: false);
      expect(r, EngineCheck.updated);
      expect(fake.engineUpdateCalls, 1);
    });
  });
}
