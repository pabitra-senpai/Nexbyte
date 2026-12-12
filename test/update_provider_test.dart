import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/data/repositories/update_repository.dart';
import 'package:nexbyte/features/settings/update_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

const _assets = [
  ReleaseAsset(name: 'nexbyte-arm64-v8a.apk', url: 'https://example.test/arm64.apk', size: 10),
  ReleaseAsset(name: 'nexbyte-armeabi-v7a.apk', url: 'https://example.test/v7a.apk', size: 10),
  ReleaseAsset(name: 'SHA256SUMS.txt', url: 'https://example.test/sums.txt', size: 1),
];

ReleaseInfo release(String tag, {List<ReleaseAsset> assets = _assets, String notes = ''}) =>
    ReleaseInfo(tag: tag, notes: notes, assets: assets);

class UpdateHarness {
  UpdateHarness(this.container, this.engine, this.repo, this.prefs);

  final ProviderContainer container;
  final FakeEngine engine;
  final FakeUpdateRepository repo;
  final SharedPreferences prefs;

  UpdateNotifier get notifier => container.read(updateProvider.notifier);
  UpdateState get state => container.read(updateProvider);
}

/// The installed app is 1.0.0 (the fake engine's version) unless a test changes it.
Future<UpdateHarness> harness({Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final engine = FakeEngine();
  final repo = FakeUpdateRepository();
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(sp),
    engineProvider.overrideWithValue(engine),
    updateRepositoryProvider.overrideWithValue(repo),
  ]);
  addTearDown(() async {
    container.dispose();
    await engine.close();
    final file = repo.lastFile;
    if (file != null && file.existsSync()) file.deleteSync();
  });
  return UpdateHarness(container, engine, repo, sp);
}

void main() {
  group('checking for updates', () {
    test('a newer release blocks the app until it is installed or postponed', () async {
      final h = await harness();
      h.repo.latest = release('v1.1.0');

      await h.notifier.check();

      expect(h.state.status, UpdateStatus.available);
      expect(h.state.release?.tag, 'v1.1.0');
      expect(h.state.blocksApp, isTrue);
      expect(h.state.dismissed, isFalse);
    });

    test('the same or an older release means up to date', () async {
      final h = await harness();

      h.repo.latest = release('v1.0.0');
      await h.notifier.check();
      expect(h.state.status, UpdateStatus.upToDate);
      expect(h.state.blocksApp, isFalse);

      h.repo.latest = release('v0.9.0');
      await h.notifier.check();
      expect(h.state.status, UpdateStatus.upToDate);
    });

    test('no release published yet means up to date', () async {
      final h = await harness();
      h.repo.latest = null;

      await h.notifier.check();

      expect(h.state.status, UpdateStatus.upToDate);
      expect(h.state.blocksApp, isFalse);
    });

    test('a silent check that finds nothing stays idle (the Settings chip does not flash)', () async {
      final h = await harness();
      h.repo.latest = release('v1.0.0');

      await h.notifier.check(silent: true);

      expect(h.state.status, UpdateStatus.idle);
    });

    test('a manual check that fails shows an error, and never blocks the app', () async {
      final h = await harness();
      h.repo.fetchError = const SocketException('offline');

      await h.notifier.check();

      expect(h.state.status, UpdateStatus.error);
      expect(h.state.message, 'Could not check for updates');
      expect(h.state.blocksApp, isFalse);
    });

    test('a silent check that fails changes nothing', () async {
      final h = await harness();
      h.repo.fetchError = const SocketException('offline');

      await h.notifier.check(silent: true);

      expect(h.state.status, UpdateStatus.idle);
      expect(h.state.message, isNull);
    });

    test('if the installed version cannot be read, the fallback version is assumed', () async {
      final h = await harness();
      h.engine.appVersionFails = true;
      h.repo.latest = release('v1.1.1');

      await h.notifier.check();

      expect(h.state.status, UpdateStatus.available);
    });
  });

  group('"Later" (dismiss)', () {
    test('dismissing opens the app again and remembers which release was postponed', () async {
      final h = await harness();
      h.repo.latest = release('v1.1.0');
      await h.notifier.check();

      await h.notifier.dismiss();

      expect(h.state.dismissed, isTrue);
      expect(h.state.blocksApp, isFalse);
      expect(h.prefs.getString('update_skipped_tag'), 'v1.1.0');
    });

    test('a silent re-check of the same release keeps it dismissed', () async {
      final h = await harness(prefs: {'update_skipped_tag': 'v1.1.0'});
      h.repo.latest = release('v1.1.0');

      await h.notifier.check(silent: true);

      expect(h.state.status, UpdateStatus.available);
      expect(h.state.dismissed, isTrue);
      expect(h.state.blocksApp, isFalse);
    });

    test('a newer release than the postponed one blocks again', () async {
      final h = await harness(prefs: {'update_skipped_tag': 'v1.1.0'});
      h.repo.latest = release('v1.2.0');

      await h.notifier.check(silent: true);

      expect(h.state.dismissed, isFalse);
      expect(h.state.blocksApp, isTrue);
    });

    test('a manual check brings the update screen back', () async {
      final h = await harness(prefs: {'update_skipped_tag': 'v1.1.0'});
      h.repo.latest = release('v1.1.0');

      await h.notifier.check();

      expect(h.state.dismissed, isFalse);
      expect(h.state.blocksApp, isTrue);
      expect(h.prefs.getString('update_skipped_tag'), isNull);
    });

    test('once the app is up to date the postponed release is forgotten', () async {
      final h = await harness(prefs: {'update_skipped_tag': 'v1.1.0'});
      h.repo.latest = release('v1.0.0');

      await h.notifier.check(silent: true);

      expect(h.prefs.getString('update_skipped_tag'), isNull);
    });
  });

  group('automatic check', () {
    test('does nothing when "Check for updates automatically" is off', () async {
      final h = await harness(prefs: {'auto_update': false});
      h.repo.latest = release('v1.1.0');

      await h.notifier.autoCheck();

      expect(h.repo.fetchCalls, 0);
      expect(h.state.status, UpdateStatus.idle);
    });

    test('app start and "resumed" arriving together run one check, not two', () async {
      final h = await harness();
      h.repo.latest = release('v1.1.0');

      await Future.wait([h.notifier.autoCheck(), h.notifier.autoCheck()]);

      expect(h.repo.fetchCalls, 1);
      expect(h.state.status, UpdateStatus.available);
    });

    test('does nothing while the update screen is already open', () async {
      final h = await harness();
      h.repo.latest = release('v1.1.0');
      await h.notifier.check();
      expect(h.repo.fetchCalls, 1);

      await h.notifier.autoCheck();

      expect(h.repo.fetchCalls, 1);
    });
  });

  group('installing an update', () {
    Future<UpdateHarness> available({List<String>? abis, ReleaseInfo? latest}) async {
      final h = await harness();
      if (abis != null) h.engine.abis = abis;
      h.repo.latest = latest ?? release('v1.1.0');
      await h.notifier.check();
      expect(h.state.status, UpdateStatus.available);
      return h;
    }

    test('downloads the APK for this phone, verifies it, and opens the installer', () async {
      final h = await available();

      await h.notifier.startUpdate();

      expect(h.repo.downloaded.single.name, 'nexbyte-arm64-v8a.apk');
      expect(h.state.status, UpdateStatus.ready);
      expect(h.state.progress, 1);
      expect(h.engine.installedApks, [h.repo.lastFile!.path]);
    });

    test('picks the APK that matches the phone CPU', () async {
      final h = await available(abis: ['armeabi-v7a']);

      await h.notifier.startUpdate();

      expect(h.repo.downloaded.single.name, 'nexbyte-armeabi-v7a.apk');
    });

    test('a checksum mismatch cancels the update and deletes the file', () async {
      final h = await available();
      h.repo.verifyResult = false;

      await h.notifier.startUpdate();

      expect(h.state.status, UpdateStatus.error);
      expect(h.state.message, 'Checksum did not match. Update canceled for your safety.');
      expect(h.engine.installedApks, isEmpty);
      expect(h.repo.lastFile!.existsSync(), isFalse);
    });

    test('an update that cannot be verified is never installed', () async {
      final h = await available();
      h.repo.verifyResult = null; // the release has no checksum for this file

      await h.notifier.startUpdate();

      expect(h.state.status, UpdateStatus.error);
      expect(h.state.message, 'Could not verify this update. Update canceled for your safety.');
      expect(h.engine.installedApks, isEmpty);
      expect(h.repo.lastFile!.existsSync(), isFalse);
    });

    test('a release without any APK reports it and downloads nothing', () async {
      final h = await available(latest: release('v1.1.0', assets: const [ReleaseAsset(name: 'SHA256SUMS.txt', url: 'u', size: 1)]));

      await h.notifier.startUpdate();

      expect(h.state.status, UpdateStatus.error);
      expect(h.state.message, 'No APK found in this release');
      expect(h.repo.downloaded, isEmpty);
    });

    test('a failed download shows a connection message and installs nothing', () async {
      final h = await available();
      h.repo.downloadError = const SocketException('offline');

      await h.notifier.startUpdate();

      expect(h.state.status, UpdateStatus.error);
      expect(h.state.message, 'Update failed. Check your connection.');
      expect(h.engine.installedApks, isEmpty);
    });

    test('without the "install unknown apps" permission it opens the settings, and Install works after', () async {
      final h = await available();
      h.engine.canInstall = false;

      await h.notifier.startUpdate();

      expect(h.state.status, UpdateStatus.ready);
      expect(h.state.message, 'Allow installs from Nexbyte, come back and tap Install.');
      expect(h.engine.installSettingsOpened, 1);
      expect(h.engine.installedApks, isEmpty);

      h.engine.canInstall = true;
      await h.notifier.install();

      expect(h.engine.installedApks.length, 1);
    });

    test('startUpdate without a release, and install before a download, do nothing', () async {
      final h = await harness();

      await h.notifier.startUpdate();
      await h.notifier.install();

      expect(h.state.status, UpdateStatus.idle);
      expect(h.repo.downloaded, isEmpty);
      expect(h.engine.installedApks, isEmpty);
    });
  });

  group('UpdateState.blocksApp', () {
    final r = release('v2.0.0');

    test('blocks while an update is available, downloading, ready or failed', () {
      for (final s in [UpdateStatus.available, UpdateStatus.downloading, UpdateStatus.ready, UpdateStatus.error]) {
        expect(UpdateState(status: s, release: r).blocksApp, isTrue, reason: '$s');
      }
    });

    test('never blocks without a release, after "Later", or when nothing is pending', () {
      expect(const UpdateState(status: UpdateStatus.available).blocksApp, isFalse);
      expect(UpdateState(status: UpdateStatus.available, release: r, dismissed: true).blocksApp, isFalse);
      for (final s in [UpdateStatus.idle, UpdateStatus.checking, UpdateStatus.upToDate]) {
        expect(UpdateState(status: s, release: r).blocksApp, isFalse, reason: '$s');
      }
    });

    test('copyWith keeps the release', () {
      final s = UpdateState(status: UpdateStatus.available, release: r).copyWith(status: UpdateStatus.downloading, progress: 0.5);
      expect(s.release, same(r));
      expect(s.progress, 0.5);
    });
  });

  group('ReleaseInfo.whatsNew', () {
    test('keeps the bullet lines, drops the label, capitalises, and stops at a --- line', () {
      final info = release('v1.2.0', notes: '''
Some intro text
- New: Sort the Library
* fixed: crash on start
- improved: speed
- Removed: The storage card
---
- not shown
''');

      expect(info.whatsNew, ['Sort the Library', 'Crash on start', 'Speed', 'Removed: The storage card']);
    });

    test('shows at most 10 lines', () {
      final notes = [for (var i = 1; i <= 12; i++) '- Line $i'].join('\n');

      expect(release('v1.2.0', notes: notes).whatsNew.length, 10);
    });

    test('empty notes give an empty list', () {
      expect(release('v1.2.0').whatsNew, isEmpty);
    });
  });
}
