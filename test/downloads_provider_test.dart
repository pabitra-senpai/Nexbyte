import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_channel.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:nexbyte/features/settings/engine_boot_provider.dart';
import 'package:nexbyte/features/settings/engine_busy_provider.dart';
import 'package:nexbyte/features/settings/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// Lets every pending microtask and zero-delay timer run, so the queue has finished reacting.
Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

DownloadRequest request(String name, {String label = '720p · MP4', MediaKind kind = MediaKind.video}) =>
    DownloadRequest(
      url: 'https://www.youtube.com/watch?v=$name',
      title: 'Clip $name',
      platformId: 'youtube',
      platformName: 'YouTube',
      kind: kind,
      optionLabel: label,
    );

/// A task as the app saves it, for tests that start from a stored queue.
Map<String, dynamic> storedTask(String id, DownloadStatus status, {String name = 'x'}) =>
    DownloadTask(id: id, request: request(name), status: status).toJson();

class Harness {
  Harness(this.container, this.engine);

  final ProviderContainer container;
  final FakeEngine engine;

  DownloadsNotifier get notifier => container.read(downloadsProvider.notifier);
  List<DownloadTask> get tasks => container.read(downloadsProvider);

  DownloadTask task(String id) => tasks.firstWhere((t) => t.id == id);
  List<String> get ids => [for (final t in tasks) t.id];
  List<String> get startedIds => [for (final s in engine.started) s.taskId];
  int get downloading => tasks.where((t) => t.status == DownloadStatus.downloading).length;

  /// Adds a download and returns its id. The short pause keeps ids (a microsecond clock) unique.
  Future<String> add(DownloadRequest r) async {
    final ok = notifier.add(r);
    expect(ok, isTrue, reason: 'add() should accept ${r.url}');
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await settle();
    return tasks.first.id; // new downloads go to the top of the list
  }
}

/// Builds the real notifier on top of a [FakeEngine] and (optionally) a stored queue.
Future<Harness> harness({
  Map<String, Object> prefs = const {},
  List<Map<String, dynamic>> stored = const [],
  FakeEngine? engine,
}) async {
  SharedPreferences.setMockInitialValues({
    'auto_update_engine': false, // the boot provider must not wait 8 s for a yt-dlp update
    'auto_retry': false, // tests expect a failure to show at once; the retry group turns it on
    ...prefs,
    if (stored.isNotEmpty) 'downloads_v1': jsonEncode(stored),
  });
  final sp = await SharedPreferences.getInstance();
  final fake = engine ?? FakeEngine();
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(sp),
    engineProvider.overrideWithValue(fake),
  ]);
  addTearDown(() async {
    container.dispose();
    await fake.close();
  });
  container.read(downloadsProvider); // builds the notifier
  await settle(); // its start-up work (reconcile, pending actions, first pump) has finished
  return Harness(container, fake);
}

void main() {
  // Plain test() cases exercise code that calls showToast() -> rootMessengerKey.currentState,
  // which needs a binding. testWidgets() initialises it; plain tests do not.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('queue and maxDownloads', () {
    test('never runs more than maxDownloads at once; a free slot starts a waiting task', () async {
      final h = await harness(prefs: {'max_downloads': 2});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      final c = await h.add(request('c'));

      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.task(b).status, DownloadStatus.downloading);
      expect(h.task(c).status, DownloadStatus.queued);
      expect(h.downloading, 2);
      expect(h.startedIds, [a, b]);

      h.engine.emit({'type': 'done', 'taskId': a, 'uri': 'content://a', 'name': 'Clip a.mp4', 'mime': 'video/mp4'});
      await settle();

      expect(h.task(a).status, DownloadStatus.completed);
      expect(h.task(c).status, DownloadStatus.downloading);
      expect(h.downloading, 2);
      expect(h.startedIds, [a, b, c]);
    });

    test('maxDownloads 1 runs strictly one at a time', () async {
      final h = await harness(prefs: {'max_downloads': 1});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));

      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.task(b).status, DownloadStatus.queued);
      expect(h.startedIds, [a]);
    });

    // Characterisation test: new downloads are put at the top of the list and the queue walks the
    // list from the top, so among WAITING downloads the newest starts first. A playlist is added
    // 1..N, so with a full pool video N starts before video 3. If the order is ever changed to
    // first-in-first-out, this is the one expectation to flip.
    test('among waiting downloads the newest one starts first (current behaviour)', () async {
      final h = await harness(prefs: {'max_downloads': 1});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      final c = await h.add(request('c'));

      h.engine.emit({'type': 'done', 'taskId': a, 'uri': 'content://a', 'name': 'a.mp4'});
      await settle();

      expect(h.task(c).status, DownloadStatus.downloading);
      expect(h.task(b).status, DownloadStatus.queued);
    });

    test('a failed download frees its slot for the next one', () async {
      final h = await harness(prefs: {'max_downloads': 1});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));

      h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
      await settle();

      expect(h.task(a).status, DownloadStatus.failed);
      expect(h.task(b).status, DownloadStatus.downloading);
    });

    group('automatic retry', () {
      // A full second (not 40 ms) so the queue can settle on a slow test machine before the
      // retry timer fires: the test is about retrying after a wait, not that the wait is tiny.
      setUp(() => DownloadsNotifier.retryDelays = const [Duration(seconds: 1), Duration(seconds: 1)]);
      tearDown(() => DownloadsNotifier.retryDelays = const [Duration(seconds: 10), Duration(seconds: 30), Duration(seconds: 90)]);

      test('a dropped connection is tried again, then fails after the last retry', () async {
        final h = await harness(prefs: {'auto_retry': true});
        final a = await h.add(request('a'));

        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
        await settle();
        expect(h.task(a).status, DownloadStatus.queued);
        expect(h.task(a).message, contains('1 of 2'));

        await Future<void>.delayed(const Duration(seconds: 2));
        await settle();
        expect(h.task(a).status, DownloadStatus.downloading);
        expect(h.startedIds.where((i) => i == a).length, 2);

        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
        await settle();
        expect(h.task(a).message, contains('2 of 2'));
        await Future<void>.delayed(const Duration(seconds: 2));
        await settle();

        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
        await settle();
        expect(h.task(a).status, DownloadStatus.failed);
      });

      test('an error a retry cannot fix fails at once', () async {
        final h = await harness(prefs: {'auto_retry': true});
        final a = await h.add(request('a'));

        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'private', 'message': 'nope'});
        await settle();

        expect(h.task(a).status, DownloadStatus.failed);
      });

      test('with the setting off a network error fails at once', () async {
        final h = await harness();
        final a = await h.add(request('a'));

        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
        await settle();

        expect(h.task(a).status, DownloadStatus.failed);
      });

      test('turning off "Retry automatically" ends the waiting retries', () async {
        DownloadsNotifier.retryDelays = const [Duration(seconds: 30)]; // the group resets it
        final h = await harness(prefs: {'auto_retry': true});
        final a = await h.add(request('a'));
        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
        await settle();
        expect(h.task(a).status, DownloadStatus.queued); // waiting for its next try

        h.container.read(settingsProvider.notifier).setAutoRetry(false);
        await settle();

        expect(h.task(a).status, DownloadStatus.failed);
        expect(h.task(a).error, isNotNull);
        expect(h.startedIds.where((i) => i == a).length, 1); // no extra try
      });

      test('the waiting download can be canceled', () async {
        final h = await harness(prefs: {'auto_retry': true});
        final a = await h.add(request('a'));
        h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': 'boom'});
        await settle();

        expect(h.notifier.cancel(a), isTrue);
        // Waits past the 6 s undo window, so no cancel is still pending when the test ends,
        // and long past the 40 ms retry wait.
        await Future<void>.delayed(DownloadsNotifier.undoWindow + const Duration(milliseconds: 400));
        await settle();

        expect(h.startedIds.where((i) => i == a).length, 1);
        expect(h.tasks, isEmpty);
      }, timeout: const Timeout(Duration(seconds: 30)));
    });

    test('changing "Max downloads" tells the native pool', () async {
      final h = await harness(prefs: {'max_downloads': 2});
      expect(h.engine.maxDownloadsCalls, [2]); // sent once at start

      h.container.read(settingsProvider.notifier).setMaxDownloads(4);
      await settle();

      expect(h.engine.maxDownloadsCalls.last, 4);
    });

    test('raising "Max downloads" starts waiting downloads right away', () async {
      final h = await harness(prefs: {'max_downloads': 1});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.task(b).status, DownloadStatus.queued);

      h.container.read(settingsProvider.notifier).setMaxDownloads(3);
      await settle();

      expect(h.task(b).status, DownloadStatus.downloading);
      expect(h.startedIds, [a, b]);
    });

    test('downloads wait while yt-dlp is being updated, then go on', () async {
      final h = await harness();
      // engineBusyProvider is the switch the yt-dlp update flips.
      final busy = h.container.read(engineBusyProvider.notifier);
      busy.set(true);
      final a = await h.add(request('a'));
      expect(h.task(a).status, DownloadStatus.queued);
      expect(h.engine.started, isEmpty);

      busy.set(false);
      await settle();
      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.startedIds, [a]);
    });
  });

  group('duplicates', () {
    test('the same link and format is rejected while it is unfinished', () async {
      final h = await harness();
      await h.add(request('a'));

      expect(h.notifier.add(request('a')), isFalse);
      expect(h.tasks.length, 1);
    });

    test('the same link in another format is a different download', () async {
      final h = await harness();
      await h.add(request('a'));
      await h.add(request('a', label: '1080p · MP4'));

      expect(h.tasks.length, 2);
    });

    test('a failed or finished download can be added again', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': ''});
      await settle();
      expect(h.task(a).status, DownloadStatus.failed);

      expect(h.notifier.add(request('a')), isTrue);
      // add() starts the new download asynchronously: let it finish before the
      // container is disposed, or _persist() will read a disposed provider.
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await settle();
      expect(h.tasks.length, 2);
    });
  });

  group('pause / resume', () {
    test('pause stops the process but keeps partial files; resume starts it again', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      expect(h.startedIds, [a]);

      h.notifier.togglePause(a);
      await settle();
      expect(h.task(a).status, DownloadStatus.paused);
      expect(h.engine.cancels.last.taskId, a);
      expect(h.engine.cancels.last.deleteTemp, isFalse);

      h.notifier.togglePause(a);
      await settle();
      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.startedIds, [a, a]);
    });

    test('a late event for a paused download is ignored', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      h.notifier.togglePause(a);
      await settle();

      h.engine.emit({'type': 'progress', 'taskId': a, 'progress': 80});
      h.engine.emit({'type': 'done', 'taskId': a, 'uri': 'content://a', 'name': 'a.mp4'});
      await settle();

      expect(h.task(a).status, DownloadStatus.paused);
      expect(h.task(a).progress, 0);
      expect(h.container.read(libraryProvider), isEmpty);
    });

    test('pause all / resume all act on every unfinished download', () async {
      final h = await harness(prefs: {'max_downloads': 1});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));

      h.notifier.pauseAll();
      await settle();
      expect(h.task(a).status, DownloadStatus.paused);
      expect(h.task(b).status, DownloadStatus.paused);

      h.notifier.resumeAll();
      await settle();
      expect(h.downloading, 1); // max 1: one runs, the other waits
      expect(h.tasks.where((t) => t.status == DownloadStatus.queued).length, 1);
    });

    test('the notification "Pause all" button pauses everything', () async {
      final h = await harness();
      final a = await h.add(request('a'));

      h.engine.emit({'type': 'action', 'action': 'pauseAll'});
      await settle();

      expect(h.task(a).status, DownloadStatus.paused);
    });
  });

  group('cancel and undo', () {
    test('cancel removes the download but keeps partial files; undo brings it back and resumes', () async {
      final h = await harness();
      final a = await h.add(request('a'));

      expect(h.notifier.cancel(a), isTrue);
      expect(h.tasks, isEmpty);
      expect(h.engine.cancels.where((c) => c.deleteTemp), isEmpty); // files stay for the undo window

      expect(h.notifier.undoCancel(a), isTrue);
      await settle();
      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.startedIds, [a, a]); // resumed from the partial files
    });

    test('undo puts the download back at its old place in the list', () async {
      final h = await harness(prefs: {'max_downloads': 1});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      final c = await h.add(request('c'));
      expect(h.ids, [c, b, a]);

      expect(h.notifier.cancel(b), isTrue);
      expect(h.ids, [c, a]);
      expect(h.notifier.undoCancel(b), isTrue);

      expect(h.ids, [c, b, a]);
      expect(h.task(b).status, DownloadStatus.queued); // a still holds the only slot
    });

    test('undo of an unknown download says no', () async {
      final h = await harness();
      expect(h.notifier.cancel('nope'), isFalse);
      expect(h.notifier.undoCancel('nope'), isFalse);
    });

    test('cancel all removes running and waiting downloads, and each can be undone', () async {
      final h = await harness(prefs: {'max_downloads': 2});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      final c = await h.add(request('c'));

      final canceled = h.notifier.cancelAll();
      expect(canceled.toSet(), {a, b, c});
      expect(h.tasks, isEmpty);

      for (final id in canceled) {
        expect(h.notifier.undoCancel(id), isTrue);
      }
      await settle();
      expect(h.tasks.length, 3);
    });

    test('cancel all never touches finished or failed downloads', () async {
      final h = await harness(prefs: {'max_downloads': 2});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      h.engine.emit({'type': 'done', 'taskId': a, 'uri': 'content://a', 'name': 'a.mp4'});
      h.engine.emit({'type': 'error', 'taskId': b, 'code': 'private', 'message': ''});
      await settle();

      expect(h.notifier.cancelAll(), isEmpty);
      expect(h.task(a).status, DownloadStatus.completed);
      expect(h.task(b).status, DownloadStatus.failed);
    });

    test('clearWithUndo removes only that status and undoClear puts the rows back in place', () async {
      final h = await harness(prefs: {'max_downloads': 3});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      final c = await h.add(request('c'));
      h.engine.emit({'type': 'done', 'taskId': a, 'uri': 'content://a', 'name': 'a.mp4'});
      h.engine.emit({'type': 'error', 'taskId': b, 'code': 'private', 'message': ''});
      await settle();
      final before = h.ids;

      final token = h.notifier.clearWithUndo(DownloadStatus.failed);
      expect(token, isNotNull);
      expect(h.ids, isNot(contains(b)));
      expect(h.ids, containsAll([a, c]));
      expect(h.notifier.clearWithUndo(DownloadStatus.failed), isNull); // nothing left to clear

      expect(h.notifier.undoClear(token!), isTrue);
      expect(h.ids, before);
      expect(h.task(b).status, DownloadStatus.failed);
      expect(h.notifier.undoClear(token), isFalse); // one undo per clear
    });

    // Waits for the real 6 s undo window.
    test('after the undo window the partial files are deleted and undo is too late', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      expect(h.notifier.cancel(a), isTrue);

      await Future<void>.delayed(DownloadsNotifier.undoWindow + const Duration(milliseconds: 400));

      expect(h.notifier.undoCancel(a), isFalse);
      expect(h.engine.cancels.last.taskId, a);
      expect(h.engine.cancels.last.deleteTemp, isTrue);
      expect(h.tasks, isEmpty);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('Wi-Fi only', () {
    test('without Wi-Fi the download waits, and starts the moment Wi-Fi is back', () async {
      final engine = FakeEngine()..network = const NetworkState(wifi: false, online: true);
      final h = await harness(prefs: {'wifi_only': true}, engine: engine);
      final a = await h.add(request('a'));

      expect(h.task(a).status, DownloadStatus.queued);
      expect(h.task(a).message, 'Waiting for Wi-Fi');
      expect(h.engine.started, isEmpty);

      engine.emitNetwork(const NetworkState(wifi: true, online: true));
      await settle();

      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.startedIds, [a]);
    });

    test('Wi-Fi that does not reach the internet waits too, with its own message', () async {
      final engine = FakeEngine()..network = const NetworkState(wifi: true, online: false);
      final h = await harness(prefs: {'wifi_only': true}, engine: engine);
      final a = await h.add(request('a'));

      expect(h.task(a).status, DownloadStatus.queued);
      expect(h.task(a).message, 'Waiting for internet');

      engine.emitNetwork(const NetworkState(wifi: true, online: true));
      await settle();
      expect(h.task(a).status, DownloadStatus.downloading);
    });

    test('with Wi-Fi only off, mobile data is fine', () async {
      final engine = FakeEngine()..network = const NetworkState(wifi: false, online: true);
      final h = await harness(engine: engine);
      final a = await h.add(request('a'));

      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.startedIds, [a]);
    });

    test('pausing a download that waits for Wi-Fi keeps it paused when Wi-Fi returns', () async {
      final engine = FakeEngine()..network = const NetworkState(wifi: false, online: true);
      final h = await harness(prefs: {'wifi_only': true}, engine: engine);
      final a = await h.add(request('a'));

      h.notifier.pauseAll();
      await settle();
      engine.emitNetwork(const NetworkState(wifi: true, online: true));
      await settle();

      expect(h.task(a).status, DownloadStatus.paused);
      expect(h.engine.started, isEmpty);
    });
  });

  group('engine events', () {
    test('progress updates percent, speed and time left', () async {
      final h = await harness();
      final a = await h.add(request('a'));

      h.engine.emit({'type': 'progress', 'taskId': a, 'progress': 42.5, 'speed': '2 MB/s', 'eta': 30});
      await settle();

      expect(h.task(a).progress, closeTo(0.425, 1e-9));
      expect(h.task(a).speed, '2 MB/s');
      expect(h.task(a).etaSeconds, 30);
    });

    test('an unknown time left is shown as -1, and progress stays within 0..1', () async {
      final h = await harness();
      final a = await h.add(request('a'));

      h.engine.emit({'type': 'progress', 'taskId': a, 'progress': 150, 'eta': 0});
      await settle();

      expect(h.task(a).progress, 1.0);
      expect(h.task(a).etaSeconds, -1);
    });

    test('a status event sets the message (for example "Merging…")', () async {
      final h = await harness();
      final a = await h.add(request('a'));

      h.engine.emit({'type': 'status', 'taskId': a, 'message': 'Merging…'});
      await settle();

      expect(h.task(a).message, 'Merging…');
    });

    test('done completes the task, saves it to the Library once, and ignores a repeat', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      final done = {
        'type': 'done',
        'taskId': a,
        'uri': 'content://media/1',
        'path': '/storage/Download/Nexbyte/Clip a.mp4',
        'name': 'Clip a.mp4',
        'mime': 'video/mp4',
        'size': 1234,
      };

      h.engine.emit(done);
      h.engine.emit(done);
      await settle();

      final t = h.task(a);
      expect(t.status, DownloadStatus.completed);
      expect(t.progress, 1);
      expect(t.outputUri, 'content://media/1');
      expect(t.outputMime, 'video/mp4');
      final library = h.container.read(libraryProvider);
      expect(library.length, 1);
      expect(library.single.uri, 'content://media/1');
      expect(library.single.title, 'Clip a');
      expect(library.single.sizeBytes, 1234);
    });

    test('events without a task id or for an unknown task change nothing', () async {
      final h = await harness();
      final a = await h.add(request('a'));

      h.engine.emit({'type': 'progress', 'progress': 50});
      h.engine.emit({'type': 'progress', 'taskId': 'ghost', 'progress': 50});
      await settle();

      expect(h.task(a).progress, 0);
      expect(h.tasks.length, 1);
    });
  });

  group('error mapping', () {
    test('engine error codes become the friendly message of that code', () async {
      final cases = <String, String>{
        'private': 'Video is private or removed',
        'geo_blocked': 'Not available in your country',
        'login_required': 'Age-restricted or login required',
        'no_space': 'Not enough storage',
        'network': 'No internet connection',
        'timeout': 'Taking too long. Check your connection and try again.',
        'ig_private': 'This Instagram post is private',
        'fb_login': 'Facebook needs a login for this video. Use a public video',
      };
      for (final e in cases.entries) {
        final h = await harness();
        final id = await h.add(request('x_${e.key}'));
        h.engine.emit({'type': 'error', 'taskId': id, 'code': e.key, 'message': 'raw detail'});
        await settle();

        expect(h.task(id).status, DownloadStatus.failed, reason: e.key);
        expect(h.task(id).error, e.value, reason: e.key);
      }
    });

    test('an unknown code falls back to the generic message, never to the raw text', () async {
      final h = await harness();
      final id = await h.add(request('a'));

      h.engine.emit({'type': 'error', 'taskId': id, 'code': 'brand_new_code', 'message': 'ERROR: yt-dlp trace'});
      await settle();

      expect(h.task(id).error, errorMessages[ErrorCode.unknown]);
      expect(h.task(id).error, isNot(contains('yt-dlp trace')));
    });

    test('a denied storage permission fails the download with the permission message', () async {
      final engine = FakeEngine()..storageGranted = false;
      final h = await harness(engine: engine);
      final id = await h.add(request('a'));

      expect(h.task(id).status, DownloadStatus.failed);
      expect(h.task(id).error, 'Allow storage access to save files, then tap Retry');
      expect(engine.started, isEmpty);
    });

    test('less than 30 MB free fails with "Not enough storage"', () async {
      final engine = FakeEngine()..free = 10 * 1024 * 1024;
      final h = await harness(engine: engine);
      final id = await h.add(request('a'));

      expect(h.task(id).status, DownloadStatus.failed);
      expect(h.task(id).error, 'Not enough storage');
      expect(engine.started, isEmpty);
    });

    test('exceptions thrown while starting are mapped by type', () async {
      final cases = <Object, String>{
        EngineException('unavailable', 'x'): 'Download engine is not available on this device',
        const SocketException('offline'): 'No internet connection',
        TimeoutException('slow'): 'Taking too long. Check your connection and try again.',
        StateError('surprise'): errorMessages[ErrorCode.unknown]!,
      };
      for (final e in cases.entries) {
        final engine = FakeEngine()..startError = e.key;
        final h = await harness(engine: engine);
        final id = await h.add(request('x_${e.key.runtimeType}'));

        expect(h.task(id).status, DownloadStatus.failed, reason: '${e.key}');
        expect(h.task(id).error, e.value, reason: '${e.key}');
      }
    });

    test('retry re-queues a failed download and clears the old error', () async {
      final h = await harness();
      final id = await h.add(request('a'));
      h.engine.emit({'type': 'error', 'taskId': id, 'code': 'network', 'message': ''});
      await settle();
      expect(h.task(id).error, isNotNull);

      h.notifier.retry(id);
      await settle();

      expect(h.task(id).status, DownloadStatus.downloading);
      expect(h.task(id).error, isNull);
      expect(h.startedIds, [id, id]);
    });

    test('retry all failed re-queues every failed download', () async {
      final h = await harness(prefs: {'max_downloads': 5});
      final a = await h.add(request('a'));
      final b = await h.add(request('b'));
      h.engine.emit({'type': 'error', 'taskId': a, 'code': 'network', 'message': ''});
      h.engine.emit({'type': 'error', 'taskId': b, 'code': 'network', 'message': ''});
      await settle();

      h.notifier.retryAllFailed();
      await settle();

      expect(h.task(a).status, DownloadStatus.downloading);
      expect(h.task(b).status, DownloadStatus.downloading);
    });
  });

  group('restart: stored queue, reconcile, restored completions', () {
    test('a download that was running when the app closed loads as paused', () async {
      final h = await harness(stored: [storedTask('1', DownloadStatus.downloading)]);

      expect(h.task('1').status, DownloadStatus.paused);
      expect(h.engine.started, isEmpty); // nothing restarts by itself
    });

    test('reconcile: a task the native engine still runs goes back to downloading, others stay paused', () async {
      final engine = FakeEngine()..running = ['1'];
      final h = await harness(
        engine: engine,
        stored: [storedTask('1', DownloadStatus.downloading, name: 'a'), storedTask('2', DownloadStatus.downloading, name: 'b')],
      );

      expect(h.task('1').status, DownloadStatus.downloading);
      expect(h.task('2').status, DownloadStatus.paused);
      expect(engine.started, isEmpty); // it is already running natively: no second start
    });

    test('a notification "Pause all" tapped while the app was closed is applied at start', () async {
      final engine = FakeEngine()
        ..running = ['1']
        ..pendingAction = (action: 'pauseAll', ids: ['1']);
      final h = await harness(engine: engine, stored: [storedTask('1', DownloadStatus.downloading)]);

      expect(h.task('1').status, DownloadStatus.paused);
      expect(engine.started, isEmpty);
    });

    test('restoreCompleted marks a stored task as completed and adds it to the Library', () async {
      final h = await harness(stored: [storedTask('1', DownloadStatus.downloading)]);
      final record = {'taskId': '1', 'uri': 'content://media/9', 'path': '/p/a.mp4', 'name': 'Clip x.mp4', 'mime': 'video/mp4', 'size': 99};

      h.notifier.restoreCompleted([record]);
      expect(h.task('1').status, DownloadStatus.completed);
      expect(h.task('1').outputUri, 'content://media/9');
      expect(h.container.read(libraryProvider).length, 1);

      h.notifier.restoreCompleted([record]); // reported again on the next launch
      expect(h.container.read(libraryProvider).length, 1);
    });

    test('restoreCompleted ignores records of unknown tasks and records without an id', () async {
      final h = await harness(stored: [storedTask('1', DownloadStatus.paused)]);

      h.notifier.restoreCompleted([
        {'taskId': 'ghost', 'uri': 'content://media/1', 'name': 'a.mp4'},
        {'uri': 'content://media/2', 'name': 'b.mp4'},
      ]);

      expect(h.task('1').status, DownloadStatus.paused);
      expect(h.container.read(libraryProvider), isEmpty);
    });

    test('the boot provider drains finished downloads from the engine and keeps unfinished temp files', () async {
      final engine = FakeEngine()
        ..completedRecords = [
          {'taskId': '1', 'uri': 'content://media/5', 'path': '/p/a.mp4', 'name': 'Clip a.mp4', 'mime': 'video/mp4'},
        ];
      final h = await harness(
        engine: engine,
        stored: [storedTask('1', DownloadStatus.downloading, name: 'a'), storedTask('2', DownloadStatus.failed, name: 'b')],
      );

      await h.container.read(engineBootProvider.future);

      expect(engine.initCalls, 1);
      expect(engine.drainCalls, 1);
      expect(h.task('1').status, DownloadStatus.completed);
      expect(engine.cleanedKeep, ['2']); // the finished one is not kept, the failed one can be retried
    });
  });

  group('foreground service and notification permission', () {
    test('the service notification follows the queue and stops when it is empty', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      expect(h.engine.serviceLog.any((l) => l.startsWith('update:1:')), isTrue);
      expect(h.engine.serviceLog.last, isNot('stop'));

      h.engine.emit({'type': 'done', 'taskId': a, 'uri': 'content://a', 'name': 'a.mp4'});
      await settle();

      expect(h.engine.serviceLog.last, 'stop');
    });

    test('with two running downloads the notification says how many', () async {
      final h = await harness(prefs: {'max_downloads': 2});
      await h.add(request('a'));
      await h.add(request('b'));

      expect(h.engine.serviceLog.any((l) => l.startsWith('update:2:') && l.endsWith(':2 downloads')), isTrue);
    });

    test('the notification permission is asked once, when the first download is added', () async {
      final h = await harness();
      expect(h.engine.notificationRequests, 0);

      await h.add(request('a'));
      await h.add(request('b'));

      expect(h.engine.notificationRequests, 1);
    });
  });

  group('persistence', () {
    test('the queue is saved and loads again in a new container', () async {
      final h = await harness();
      final a = await h.add(request('a'));
      final saved = (await SharedPreferences.getInstance()).getString('downloads_v1');
      expect(saved, isNotNull);

      final h2 = await harness(stored: [for (final t in jsonDecode(saved!) as List) Map<String, dynamic>.from(t as Map)]);
      expect(h2.ids, [a]);
      expect(h2.task(a).status, DownloadStatus.paused); // it was running: now it can be resumed
    });
  });
}
