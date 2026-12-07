import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/features/home/home_recent.dart';
import 'package:nexbyte/features/library/library_provider.dart';

LibraryItem item(
  String id, {
  required DateTime at,
  String title = 'Clip',
  String meta = 'MP4 · YouTube',
  String mime = 'video/mp4',
  MediaKind kind = MediaKind.video,
  bool missing = false,
}) =>
    LibraryItem(
      id: id,
      title: title,
      kind: kind,
      meta: meta,
      uri: 'content://x/$id',
      path: '',
      mime: mime,
      createdAt: at,
      missing: missing,
    );

class _FakeLibrary extends LibraryNotifier {
  _FakeLibrary(this.items);
  final List<LibraryItem> items;

  @override
  List<LibraryItem> build() => items;
}

Future<void> pumpRecent(WidgetTester tester, List<LibraryItem> items) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
    overrides: [libraryProvider.overrideWith(() => _FakeLibrary(items))],
    child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: HomeRecent()))),
  ));
  await tester.pump();
}

void main() {
  final now = DateTime(2026, 12, 7, 12);

  group('homeRecentItems', () {
    test('newest first, without caption files and files that are gone', () {
      final list = homeRecentItems([
        item('old', at: now.subtract(const Duration(days: 2))),
        item('new', at: now),
        item('srt', at: now, mime: 'application/x-subrip', meta: 'SRT · English'),
        item('gone', at: now, missing: true),
        item('mid', at: now.subtract(const Duration(days: 1))),
      ]);
      expect([for (final i in list) i.id], ['new', 'mid', 'old']);
    });

    test('shows at most kHomeRecentMax files', () {
      final many = [for (var i = 0; i < 20; i++) item('f$i', at: now.subtract(Duration(minutes: i)))];
      final list = homeRecentItems(many);
      expect(list.length, kHomeRecentMax);
      expect(list.first.id, 'f0');
    });

    test('an empty Library gives an empty list', () {
      expect(homeRecentItems(const []), isEmpty);
    });
  });

  group('HomeRecent', () {
    testWidgets('empty Library: placeholder, no "See all"', (tester) async {
      await pumpRecent(tester, const []);
      expect(find.text('RECENT'), findsOneWidget);
      expect(find.text('Saved files appear here'), findsOneWidget);
      expect(find.text('See all'), findsNothing);
    });

    testWidgets('saved files: cards with title and details, no placeholder', (tester) async {
      await pumpRecent(tester, [
        item('a', at: now, title: 'Night drive'),
        item('b', at: now.subtract(const Duration(hours: 1)), title: 'Summer set', meta: 'MP3 · SoundCloud'),
      ]);
      expect(find.text('RECENT'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);
      expect(find.text('Night drive'), findsOneWidget);
      expect(find.text('MP4 · YouTube'), findsOneWidget);
      expect(find.text('Summer set'), findsOneWidget);
      expect(find.text('Saved files appear here'), findsNothing);
    });

    testWidgets('the header and the strip keep the same height with or without files', (tester) async {
      await pumpRecent(tester, const []);
      final empty = tester.getSize(find.byType(HomeRecent)).height;
      await pumpRecent(tester, [item('a', at: now)]);
      final filled = tester.getSize(find.byType(HomeRecent)).height;
      expect(filled, closeTo(empty, 1));
    });
  });
}
