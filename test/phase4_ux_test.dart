import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/engine/engine_channel.dart' show engineProvider;
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/downloads/downloads_provider.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:nexbyte/features/settings/app_icon_picker.dart';
import 'package:nexbyte/shared/widgets/nx_template_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// Phase 4 (Downloads, Library, Settings): the logic behind the screen changes.

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

DownloadRequest _request(String name) => DownloadRequest(
      url: 'https://www.youtube.com/watch?v=$name',
      title: 'Clip $name',
      platformId: 'youtube',
      platformName: 'YouTube',
      kind: MediaKind.video,
      optionLabel: '720p · MP4',
    );

/// Counts how Library files are asked about: which ones, and how many at the same time.
class _CountingEngine extends FakeEngine {
  final asked = <String>[];
  final gone = <String>{};
  var _active = 0;
  var mostAtOnce = 0;

  @override
  Future<bool> fileExists(String uri, String path) async {
    asked.add(uri);
    _active++;
    if (_active > mostAtOnce) mostAtOnce = _active;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    _active--;
    return !gone.contains(uri);
  }
}

Future<(ProviderContainer, FakeEngine)> _boot({
  Map<String, Object> prefs = const {},
  List<Map<String, dynamic>> storedDownloads = const [],
  FakeEngine? engine,
}) async {
  SharedPreferences.setMockInitialValues({
    'auto_update_engine': false,
    'auto_retry': false,
    ...prefs,
    if (storedDownloads.isNotEmpty) 'downloads_v1': jsonEncode(storedDownloads),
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
  return (container, fake);
}

LibraryItem _item(int i) => LibraryItem(
      id: 'lib_$i',
      title: 'File $i',
      kind: MediaKind.video,
      meta: 'MP4 · YouTube',
      uri: 'content://file/$i',
      path: '',
      mime: 'video/mp4',
      createdAt: DateTime(2026, 12, 3, 10, i),
    );

void main() {
  // The code under test calls showToast(), which needs a binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('retry countdown (DownloadsNotifier)', () {
    tearDown(() => DownloadsNotifier.retryDelays = const [Duration(seconds: 10), Duration(seconds: 30), Duration(seconds: 90)]);

    test('retryMessage names the wait and the try, and says "now" at zero', () {
      expect(
        DownloadsNotifier.retryMessage(const Duration(seconds: 10), 1, 3),
        'Connection lost. Trying again in 10 s (1 of 3)',
      );
      expect(
        DownloadsNotifier.retryMessage(const Duration(seconds: 90), 3, 3),
        'Connection lost. Trying again in 90 s (3 of 3)',
      );
      expect(
        DownloadsNotifier.retryMessage(const Duration(seconds: 120), 3, 3),
        'Connection lost. Trying again in 2 min (3 of 3)',
      );
      expect(DownloadsNotifier.retryMessage(Duration.zero, 2, 3), contains('now'));
      expect(DownloadsNotifier.retryMessage(Duration.zero, 2, 3), contains('2 of 3'));
    });

    test('retryInfo is there while a retry waits, and gone when it is canceled', () async {
      DownloadsNotifier.retryDelays = const [Duration(seconds: 30)];
      final (c, engine) = await _boot(prefs: {'auto_retry': true});
      final n = c.read(downloadsProvider.notifier);
      await _settle();
      expect(n.add(_request('a')), isTrue);
      await _settle();
      final id = c.read(downloadsProvider).single.id;
      expect(n.retryInfo(id), isNull); // downloading, nothing to retry

      engine.emit({'type': 'error', 'taskId': id, 'code': 'network', 'message': 'boom'});
      await _settle();
      final info = n.retryInfo(id);
      expect(info, isNotNull);
      expect(info!.attempt, 1);
      expect(info.total, 1);
      final left = info.at.difference(DateTime.now());
      expect(left, greaterThan(const Duration(seconds: 25)));
      expect(left, lessThanOrEqualTo(const Duration(seconds: 30)));
      expect(
        c.read(downloadsProvider).single.message,
        DownloadsNotifier.retryMessage(const Duration(seconds: 30), 1, 1),
      );

      n.cancel(id);
      expect(n.retryInfo(id), isNull);
      expect(n.retryInfo('no-such-download'), isNull);
    });
  });

  group('removeWithUndo (DownloadsNotifier)', () {
    test('removes one finished or failed row, and Undo puts it back in its place', () async {
      final (c, engine) = await _boot(prefs: {'max_downloads': 3});
      final n = c.read(downloadsProvider.notifier);
      await _settle();
      for (final name in ['a', 'b', 'c']) {
        n.add(_request(name));
        await Future<void>.delayed(const Duration(milliseconds: 2));
        await _settle();
      }
      final ids = [for (final t in c.read(downloadsProvider)) t.id]; // newest first: c, b, a
      final failedId = ids[1];
      final doneId = ids[2];
      engine.emit({'type': 'error', 'taskId': failedId, 'code': 'private', 'message': ''});
      engine.emit({'type': 'done', 'taskId': doneId, 'uri': 'content://a', 'name': 'a.mp4'});
      await _settle();

      final token = n.removeWithUndo(failedId);
      expect(token, isNotNull);
      expect([for (final t in c.read(downloadsProvider)) t.id], [ids[0], ids[2]]);

      expect(n.undoClear(token!), isTrue);
      expect([for (final t in c.read(downloadsProvider)) t.id], ids);
      expect(n.undoClear(token), isFalse); // one undo per removal

      // A finished row goes the same way.
      final doneToken = n.removeWithUndo(doneId);
      expect(doneToken, isNotNull);
      expect(c.read(downloadsProvider).any((t) => t.id == doneId), isFalse);
    });

    test('a running download or an unknown id is not removed this way', () async {
      final (c, _) = await _boot();
      final n = c.read(downloadsProvider.notifier);
      await _settle();
      n.add(_request('a'));
      await _settle();
      final id = c.read(downloadsProvider).single.id;
      expect(n.removeWithUndo(id), isNull); // it is running: cancel() is for that
      expect(n.removeWithUndo('missing'), isNull);
      expect(c.read(downloadsProvider), hasLength(1));
    });
  });

  group('finished list limit', () {
    test('only the latest keepCompleted finished downloads are saved; the list in memory is not cut', () async {
      expect(DownloadsNotifier.keepCompleted, 20);
      final stored = [
        for (var i = 0; i < 23; i++)
          DownloadTask(id: 'done_$i', request: _request('v$i'), status: DownloadStatus.completed).toJson(),
      ];
      final (c, _) = await _boot(storedDownloads: stored);
      final n = c.read(downloadsProvider.notifier);
      await _settle();
      expect(c.read(downloadsProvider), hasLength(23));

      n.clearFailed(); // any change saves the list
      final saved = (await SharedPreferences.getInstance()).getString('downloads_v1');
      expect(saved, isNotNull);
      expect((jsonDecode(saved!) as List), hasLength(DownloadsNotifier.keepCompleted));
      expect(c.read(downloadsProvider), hasLength(23));
    });
  });

  group('Library: checking which files still exist', () {
    Future<(ProviderContainer, _CountingEngine, LibraryNotifier)> libraryWith(int count) async {
      final engine = _CountingEngine();
      final (c, _) = await _boot(engine: engine);
      final n = c.read(libraryProvider.notifier);
      for (var i = 0; i < count; i++) {
        n.add(_item(i));
      }
      return (c, engine, n);
    }

    test('every file is asked about once, a few at a time', () async {
      final (_, engine, n) = await libraryWith(14);
      await n.refreshExistence();
      expect(engine.asked.toSet(), hasLength(14));
      expect(engine.asked, hasLength(14));
      expect(engine.mostAtOnce, greaterThan(1));
      expect(engine.mostAtOnce, lessThanOrEqualTo(6));
    });

    test('a second check right away asks about nothing; force asks again', () async {
      final (_, engine, n) = await libraryWith(5);
      await n.refreshExistence();
      engine.asked.clear();

      await n.refreshExistence();
      expect(engine.asked, isEmpty);

      await n.refreshExistence(force: true);
      expect(engine.asked, hasLength(5));
    });

    test('two calls at the same time share one check', () async {
      final (_, engine, n) = await libraryWith(8);
      final first = n.refreshExistence();
      final second = n.refreshExistence();
      expect(identical(first, second), isTrue);
      await Future.wait([first, second]);
      expect(engine.asked, hasLength(8));
    });

    test('a deleted file is marked missing; a check that finds no change leaves the list as it was', () async {
      final (c, engine, n) = await libraryWith(4);
      engine.gone.add('content://file/2');
      await n.refreshExistence();
      final list = c.read(libraryProvider);
      expect([for (final i in list) if (i.missing) i.uri], ['content://file/2']);

      final before = c.read(libraryProvider);
      await n.refreshExistence(force: true);
      expect(identical(c.read(libraryProvider), before), isTrue, reason: 'nothing changed, so no new list');
    });

    test('a file that came back is no longer marked missing', () async {
      final (c, engine, n) = await libraryWith(2);
      engine.gone.add('content://file/0');
      await n.refreshExistence();
      expect(c.read(libraryProvider).where((i) => i.missing), hasLength(1));

      engine.gone.clear();
      await n.refreshExistence(force: true);
      expect(c.read(libraryProvider).where((i) => i.missing), isEmpty);
    });

    test('a file checked just before opening is not asked about again by the next list check', () async {
      final (c, engine, n) = await libraryWith(3);
      final first = c.read(libraryProvider).firstWhere((i) => i.id == 'lib_0');
      expect(await n.ensureExists(first), isTrue);
      engine.asked.clear();

      await n.refreshExistence();
      expect(engine.asked, isNot(contains(first.uri)));
      expect(engine.asked, hasLength(2));
    });
  });

  group('app icon picker', () {
    test('iconColumns: three on a phone popup, more when there is room, never fewer than two', () {
      expect(iconColumns(360), 3); // the popup is 400 wide with 20 px padding on each side
      expect(iconColumns(200), 2);
      expect(iconColumns(0), 2);
      expect(iconColumns(560), 5);
    });
  });

  group('file name popup', () {
    Future<void> open(WidgetTester tester, void Function(String?) onClosed) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => onClosed(await showTemplateDialog(context, current: '{title}')),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('an empty name is not saved and the reason is shown; a real name is saved', (tester) async {
      var closed = false;
      String? result;
      await open(tester, (v) {
        closed = true;
        result = v;
      });

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(closed, isFalse);
      expect(find.textContaining('Write a name'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '{title}_{date}');
      await tester.pump();
      expect(find.textContaining('Write a name'), findsNothing);
      expect(find.textContaining('Example:'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(result, '{title}_{date}');
    });
  });
}
