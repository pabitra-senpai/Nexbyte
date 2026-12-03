import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/utils/doc_markup.dart';
import 'package:nexbyte/data/repositories/docs_repository.dart';
import 'package:nexbyte/data/repositories/prefs.dart';
import 'package:nexbyte/features/about/doc_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Settings > About: the text reader and where the text comes from.

Future<SharedPreferences> _prefs([Map<String, Object> saved = const {}]) {
  SharedPreferences.setMockInitialValues(saved);
  return SharedPreferences.getInstance();
}

Future<String> _offline(Uri url) async => throw const SocketException('offline');

void main() {
  group('parseDoc', () {
    test('reads headings, lists and wrapped lines', () {
      final blocks = parseDoc('# Title\n\nOne line\nwrapped.\n\n- first\n  more\n2. second\n\n---\n');
      expect(blocks.map((b) => b.type), [
        DocBlockType.heading,
        DocBlockType.paragraph,
        DocBlockType.bullet,
        DocBlockType.bullet,
        DocBlockType.divider,
      ]);
      expect(blocks[1].text, 'One line wrapped.');
      expect(blocks[2].text, 'first more');
      expect(blocks[3].marker, '2.');
    });

    test('plain text: a line of dashes makes a heading, a leading number does not make a list', () {
      final blocks = parseDoc('Third party\n-----------\n\nsince\n2007. Text\n', markdown: false);
      expect(blocks.first.type, DocBlockType.heading);
      expect(blocks.first.text, 'Third party');
      expect(blocks.last.type, DocBlockType.paragraph);
      expect(blocks.last.text, 'since 2007. Text');
    });

    test('only https links can be opened', () {
      final spans = parseInline('**See** [site](https://a.example/x), [file](docs/A.md) and <https://b.example>.');
      expect(spans.first.bold, isTrue);
      expect([for (final s in spans) if (s.url != null) s.url], ['https://a.example/x', 'https://b.example']);
      expect(spans.map((s) => s.text).join(), 'See site, file and https://b.example.');
    });
  });

  group('DocsRepository', () {
    test('shows the packed copy, then the newest text, and keeps it', () async {
      final prefs = await _prefs();
      final asked = <Uri>[];
      final repo = DocsRepository(prefs, asset: (p) async => 'packed', fetch: (u) async {
        asked.add(u);
        return 'new';
      });
      final seen = await repo.watch(AppDoc.privacy).toList();
      expect(seen.map((s) => s.text), ['packed', 'new']);
      expect(seen.map((s) => s.status), [DocStatus.checking, DocStatus.latest]);
      expect(asked.single.toString(), endsWith('/main/docs/PRIVACY.md'));
      expect(prefs.getString(DocsRepository.cacheKey(AppDoc.privacy)), 'new');
    });

    test('offline keeps the text fetched earlier', () async {
      final prefs = await _prefs({DocsRepository.cacheKey(AppDoc.help): 'earlier'});
      final repo = DocsRepository(prefs, asset: (p) async => 'packed', fetch: _offline);
      final last = await repo.watch(AppDoc.help).last;
      expect(last.text, 'earlier');
      expect(last.status, DocStatus.saved);
    });

    test('with nothing saved and no connection the page reports an error', () async {
      final repo = DocsRepository(await _prefs(), asset: (p) async => throw StateError('missing'), fetch: _offline);
      await expectLater(repo.watch(AppDoc.terms).toList(), throwsA(isA<SocketException>()));
    });

    test('every page has its files in the repository and in pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final doc in AppDoc.values) {
        for (final path in doc.paths) {
          expect(File(path).existsSync(), isTrue, reason: path);
          expect(pubspec, contains('- $path'));
        }
      }
    });
  });

  testWidgets('a page shows the saved copy when GitHub cannot be reached', (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        docsRepositoryProvider.overrideWithValue(
          DocsRepository(prefs, asset: (p) async => '# Privacy policy\n\nNo tracking.', fetch: _offline),
        ),
      ],
      child: const MaterialApp(home: DocScreen(doc: AppDoc.privacy)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('Showing saved copy'), findsOneWidget);
    expect(find.text('No tracking.', findRichText: true), findsOneWidget);
  });
}
