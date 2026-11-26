// Real-device smoke test. It runs the real engine (Kotlin + yt-dlp), the real queue and the real
// MediaStore saving, and downloads one short public YouTube video.
//
// It is NOT part of `flutter test` (that only runs test/), so CI is not affected. Run it by hand
// on a phone or emulator with Google APIs, with internet:
//
//   adb shell pm grant io.nexbyte.app android.permission.POST_NOTIFICATIONS   # after a first install
//   flutter test integration_test/smoke_test.dart -d <device-id>
//
// While the download runs (the video is short, so start this right when the test begins), the
// foreground service can be checked from another terminal:
//
//   adb shell dumpsys activity services io.nexbyte.app | grep -i DownloadService
//
// What it checks:
//  - the engine starts (Python + yt-dlp unpack) and reports a version
//  - storage permission is granted (Android 7-9 shows a dialog: accept it; Android 10+ needs none)
//  - the notification permission request does not crash (a dialog on Android 13+ unless granted)
//  - yt-dlp can read the video, and the queue downloads it through the native engine
//    (the same path that runs the foreground service and its notification)
//  - the file is saved, listed in the Library with a size, and exists on the phone
//
// The notification permission and the foreground service itself cannot be asserted from Dart; see
// the adb commands above.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/platforms/platform_registry.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Me at the zoo": 19 seconds, the first video ever uploaded to YouTube.
const _link = 'https://www.youtube.com/watch?v=jNQXAC9IJRE';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'permissions, foreground-service path and one real YouTube download',
    (tester) async {
      // In-memory settings: the test never touches the real queue or Library on the phone.
      SharedPreferences.setMockInitialValues({'auto_update_engine': false, 'max_downloads': 1});
      final prefs = await SharedPreferences.getInstance();
      final engine = EngineChannel();
      final container = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
      addTearDown(container.dispose);

      // 1. Engine
      final ytdlp = await engine.init();
      expect(ytdlp, isNot('unknown'), reason: 'the native engine did not report a yt-dlp version');

      // 2. Permissions
      expect(await engine.ensureStoragePermission(), isTrue, reason: 'storage permission was refused');
      await engine.requestNotificationPermission();

      // 3. Read the link like the Home screen does
      final uri = Uri.parse(_link);
      final handler = platformRegistry.find(uri);
      expect(handler, isNotNull);
      final link = handler!.normalize(uri);
      final info = await handler.fetchInfo(link, engine);
      expect(info.title, isNotEmpty);
      expect(info.videoHeights, isNotEmpty);

      // 4. Queue the smallest video quality, so the test stays quick
      final height = info.videoHeights.last;
      final added = container.read(downloadsProvider.notifier).add(DownloadRequest(
            url: link.toString(),
            title: info.title,
            platformId: info.platformId,
            platformName: info.platformName,
            kind: MediaKind.video,
            optionLabel: '${height}p · MP4',
            height: height,
            extraArgs: handler.downloadArgs,
          ));
      expect(added, isTrue);
      final id = container.read(downloadsProvider).first.id;

      DownloadTask task() => container.read(downloadsProvider).firstWhere((t) => t.id == id);

      // 5. Wait for the result (real time), and note that the native engine really worked on it
      var sawNativeActivity = false;
      final deadline = DateTime.now().add(const Duration(minutes: 4));
      while (DateTime.now().isBefore(deadline)) {
        final t = task();
        if (t.status == DownloadStatus.completed || t.status == DownloadStatus.failed) break;
        if (t.progress > 0 || (await engine.runningTaskIds()).contains(id)) sawNativeActivity = true;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }

      final done = task();
      expect(done.status, DownloadStatus.completed, reason: 'download ended as ${done.status}: ${done.error}');
      expect(sawNativeActivity, isTrue, reason: 'the engine never reported progress or a running task');

      // 6. The file really exists and is listed in the Library
      final item = container.read(libraryProvider).firstWhere((i) => i.uri == done.outputUri);
      expect(item.sizeBytes ?? 0, greaterThan(0));
      expect(await engine.fileExists(item.uri, item.path), isTrue);

      // Clean up the test file from the phone
      await engine.deleteFile(item.uri, item.path);
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
