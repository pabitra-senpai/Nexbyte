import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/core/app_log.dart';
import 'package:nexbyte/core/backup.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/library/library_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

LibraryItem item(String id, String uri, {int at = 1000}) => LibraryItem(
      id: id,
      title: 'Clip $id',
      kind: MediaKind.video,
      meta: 'MP4 · YouTube',
      uri: uri,
      path: '',
      mime: 'video/mp4',
      createdAt: DateTime.fromMillisecondsSinceEpoch(at),
    );

void main() {
  group('AppLog', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AppLog.attach(await SharedPreferences.getInstance());
      await AppLog.clear();
    });

    test('hides web links and keeps one entry on one line', () {
      AppLog.add('download failed', 'ERROR: see https://example.com/watch?v=abc\nand content://media/1 now');
      final line = AppLog.entries.single;
      expect(line, contains('download failed'));
      expect(line, contains('<link>'));
      expect(line, isNot(contains('example.com')));
      expect(line, isNot(contains('content://')));
      expect(line, isNot(contains('\n')));
    });

    test('keeps only the last 100 entries and cuts very long ones', () {
      for (var i = 0; i < 130; i++) {
        AppLog.add('k', 'entry $i');
      }
      expect(AppLog.length, AppLog.maxEntries);
      expect(AppLog.entries.last, contains('entry 129'));
      expect(AppLog.entries.first, contains('entry 30'));

      AppLog.add('k', 'x' * 2000);
      expect(AppLog.entries.last.length, lessThanOrEqualTo(AppLog.maxEntryLength + 1));
    });

    test('export has the versions on top and lists the newest entry first', () {
      AppLog.add('a', 'first');
      AppLog.add('b', 'second');
      final text = AppLog.export(appVersion: '1.2.3', engineVersion: '2026.01.01');
      expect(text, startsWith('Nexbyte 1.2.3 · yt-dlp 2026.01.01'));
      expect(text.indexOf('second'), lessThan(text.indexOf('first')));
    });

    test('an empty log says so', () {
      expect(AppLog.export(appVersion: '1', engineVersion: '2'), contains('No errors recorded.'));
    });

    test('is saved and loaded again', () async {
      AppLog.add('a', 'saved');
      await Future<void>.delayed(Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      AppLog.attach(prefs); // like a new start of the app
      expect(AppLog.entries.where((e) => e.contains('saved')).length, 1);
    });
  });

  group('Backup', () {
    test('settings and Library survive a round trip', () {
      final prefs = <String, Object>{
        'quality': '720p',
        'wifi_only': true,
        'max_downloads': 3,
        'sub_langs': ['en', 'hi'],
        'save_tree_uri': 'content://tree/secret', // not part of a backup
      };
      final text = Backup.build(
        readPref: (k) => prefs[k],
        library: [item('a', 'content://a'), item('b', 'content://b')],
        appVersion: '1.1.124',
      );
      expect(text, isNot(contains('save_tree_uri')));
      expect(text, isNot(contains('secret')));

      final back = Backup.parse(text);
      expect(back.settings['quality'], '720p');
      expect(back.settings['wifi_only'], true);
      expect(back.settings['max_downloads'], 3);
      expect(back.settings['sub_langs'], ['en', 'hi']);
      expect(back.settings.containsKey('save_tree_uri'), isFalse);
      expect([for (final i in back.library) i.uri], ['content://a', 'content://b']);
    });

    test('a file that is not a backup is refused with a readable message', () {
      expect(() => Backup.parse('hello'), throwsA(isA<FormatException>()));
      expect(() => Backup.parse('{"format":"other","version":1}'), throwsA(isA<FormatException>()));
      expect(() => Backup.parse('[1,2]'), throwsA(isA<FormatException>()));
    });

    test('a backup from a newer version is refused', () {
      final text = jsonEncode({'format': Backup.format, 'version': Backup.version + 1});
      expect(
        () => Backup.parse(text),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('newer'))),
      );
    });

    test('wrong types, unknown keys and broken rows are skipped; limits are kept', () {
      final text = jsonEncode({
        'format': Backup.format,
        'version': Backup.version,
        'settings': {
          'wifi_only': 'yes', // wrong type
          'unknown_key': true,
          'max_downloads': 99,
          'theme_mode': 'light',
        },
        'library': [
          item('ok', 'content://ok').toJson(),
          {'id': 'broken'},
          'nonsense',
        ],
      });
      final back = Backup.parse(text);
      expect(back.settings.containsKey('wifi_only'), isFalse);
      expect(back.settings.containsKey('unknown_key'), isFalse);
      expect(back.settings['max_downloads'], 5);
      expect(back.settings['theme_mode'], 'light');
      expect(back.library.single.id, 'ok');
    });

    test('file name carries the date', () {
      expect(Backup.fileName(DateTime(2026, 11, 8)), 'nexbyte-backup-2026-11-08.json');
    });
  });

  group('Library merge', () {
    test('adds only files that are not listed yet, newest first', () async {
      SharedPreferences.setMockInitialValues({});
      final sp = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(sp)]);
      addTearDown(c.dispose);
      final lib = c.read(libraryProvider.notifier);
      lib.add(item('a', 'content://a', at: 2000));

      final added = lib.merge([item('a2', 'content://a', at: 500), item('b', 'content://b', at: 3000), item('c', 'content://c', at: 100)]);

      expect(added, 2);
      expect([for (final i in c.read(libraryProvider)) i.id], ['b', 'a', 'c']);
      expect(lib.merge([item('b2', 'content://b')]), 0);
    });
  });

  group('engine update message', () {
    test('says why and that downloads still work', () {
      for (final e in [
        EngineException('network', 'x'),
        const SocketException('offline'),
        TimeoutException('slow'),
        EngineException('no_space', 'x'),
        EngineException('ENGINE', 'ERROR: something odd'),
      ]) {
        expect(friendlyEngineUpdateError(e), contains('Downloads still work'), reason: '$e');
      }
      expect(friendlyEngineUpdateError(const SocketException('x')), contains('internet'));
      expect(friendlyEngineUpdateError(EngineException('no_space', 'x')), contains('storage'));
      expect(friendlyEngineUpdateError(EngineException('ENGINE', 'ERROR: something odd')), isNot(contains('ERROR')));
    });
  });
}
