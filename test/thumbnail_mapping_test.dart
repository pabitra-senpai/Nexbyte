import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexbyte/core/utils/local_thumbs.dart';
import 'package:nexbyte/core/utils/thumb_source.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/shared/widgets/nx_thumb.dart';

const _cover = 'https://cdn.test/post-cover.jpg';

DownloadRequest _images(List<String> urls, {String? thumb = _cover, MediaKind kind = MediaKind.image}) => DownloadRequest(
      url: 'https://site.test/p/1',
      title: 'Post by someone',
      platformId: 'instagram',
      platformName: 'Instagram',
      kind: kind,
      optionLabel: 'Original',
      thumbnailUrl: thumb,
      imageUrls: urls,
    );

MediaInfo _info(int count) => MediaInfo(
      id: 'p1',
      author: 'someone',
      sourceUrl: 'https://site.test/p/1',
      platformId: 'instagram',
      platformName: 'Instagram',
      title: 'Post by someone',
      thumbnailUrl: _cover,
      images: [
        for (var i = 0; i < count; i++)
          ImageAsset(original: 'https://cdn.test/img$i-full.jpg', hd: 'https://cdn.test/img$i-hd.jpg'),
      ],
    );

/// A valid 1x1 PNG, so Image.memory can really decode it.
final Uint8List _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, //
  0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0, //
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, //
  0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82, //
]);

void main() {
  group('libraryThumbnailFor', () {
    test('every picture of a post gets its OWN address, not the shared cover', () {
      final r = _images(['https://cdn.test/a.jpg', 'https://cdn.test/b.jpg', 'https://cdn.test/c.jpg']);
      final thumbs = [for (var i = 0; i < 3; i++) libraryThumbnailFor(r, imageIndex: i)];
      expect(thumbs, ['https://cdn.test/a.jpg', 'https://cdn.test/b.jpg', 'https://cdn.test/c.jpg']);
      expect(thumbs.toSet().length, 3);
      expect(thumbs, isNot(contains(_cover)));
    });

    test('an unknown picture shows the icon (null), never another picture', () {
      final r = _images(['https://cdn.test/a.jpg']);
      expect(libraryThumbnailFor(r, imageIndex: 5), isNull);
      expect(libraryThumbnailFor(r, imageIndex: -1), isNull);
    });

    test('a video, audio or subtitle item keeps the thumbnail of its request', () {
      final v = _images(const [], kind: MediaKind.video);
      expect(libraryThumbnailFor(v), _cover);
      expect(libraryThumbnailFor(_images(const ['x'], kind: MediaKind.audio)), _cover);
    });
  });

  group('requestThumbnailFor', () {
    test('uses the first SELECTED picture, not the cover', () {
      expect(requestThumbnailFor(_info(4), MediaKind.image, {2, 3}), 'https://cdn.test/img2-hd.jpg');
      expect(requestThumbnailFor(_info(4), MediaKind.image, {3, 1}), 'https://cdn.test/img1-hd.jpg');
    });

    test('ignores indexes that do not exist; nothing valid selected = no thumbnail', () {
      expect(requestThumbnailFor(_info(2), MediaKind.image, {7}), isNull);
      expect(requestThumbnailFor(_info(2), MediaKind.image, <int>{}), isNull);
    });

    test('video and audio keep the page thumbnail', () {
      expect(requestThumbnailFor(_info(2), MediaKind.video, {0}), _cover);
      expect(requestThumbnailFor(_info(2), MediaKind.audio, <int>{}), _cover);
    });
  });

  group('LocalThumbs', () {
    final calls = <String>[];
    setUp(() {
      LocalThumbs.clear();
      calls.clear();
      LocalThumbs.loader = (uri, path, size) async {
        calls.add('$uri|$path|$size');
        return uri.contains('gone') ? null : Uint8List.fromList([...uri.codeUnits]);
      };
    });

    test('different files give different previews; the same file is made once', () async {
      final a = await LocalThumbs.get('content://m/1', '');
      final b = await LocalThumbs.get('content://m/2', '');
      final a2 = await LocalThumbs.get('content://m/1', '');
      expect(a, isNot(equals(b)));
      expect(a2, a);
      expect(calls, ['content://m/1||256', 'content://m/2||256']);
    });

    test('simultaneous requests for one file share one native call', () async {
      final both = await Future.wait([LocalThumbs.get('content://m/9', ''), LocalThumbs.get('content://m/9', '')]);
      expect(both[0], both[1]);
      expect(calls.length, 1);
    });

    test('a missing file or a failing loader gives null, not a crash or a wrong picture', () async {
      expect(await LocalThumbs.get('content://gone/1', ''), isNull);
      LocalThumbs.loader = (_, __, ___) async => throw StateError('boom');
      expect(await LocalThumbs.get('content://m/3', ''), isNull);
    });

    test('memory is bounded: the oldest previews are dropped', () async {
      for (var i = 0; i < 100; i++) {
        await LocalThumbs.get('content://m/lru$i', '');
      }
      expect(LocalThumbs.peek('content://m/lru0', '', 256), isNull);
      expect(LocalThumbs.peek('content://m/lru99', '', 256), isNotNull);
    });
  });

  group('NxThumb on a picture', () {
    setUp(() {
      LocalThumbs.clear();
    });

    Future<void> pump(WidgetTester t, Widget child) =>
        t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: child))));

    testWidgets('shows the saved file, and ignores the (possibly wrong) shared cover address', (t) async {
      final asked = <String>[];
      LocalThumbs.loader = (uri, path, size) async {
        asked.add(uri);
        return _png;
      };
      await pump(
        t,
        const NxThumb(width: 72, height: 54, kind: MediaKind.image, url: _cover, localUri: 'content://m/1'),
      );
      await t.pumpAndSettle();
      expect(asked, ['content://m/1']);
      expect(find.byType(Image), findsOneWidget);
      expect((t.widget<Image>(find.byType(Image)).image as MemoryImage).bytes, _png);
    });

    testWidgets('a card whose file is gone shows the icon, not the cover', (t) async {
      LocalThumbs.loader = (uri, path, size) async => null;
      await pump(
        t,
        const NxThumb(width: 72, height: 54, kind: MediaKind.image, url: _cover, localUri: 'content://gone/1'),
      );
      await t.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(kindIcon(MediaKind.image)), findsOneWidget);
    });

    testWidgets('when the same card widget is reused for another file it shows the new file', (t) async {
      final other = Uint8List.fromList([..._png, 0]); // different bytes, still a PNG
      LocalThumbs.loader = (uri, path, size) async => uri.endsWith('/1') ? _png : other;
      Widget card(String uri) => NxThumb(width: 72, height: 54, kind: MediaKind.image, url: _cover, localUri: uri);

      await pump(t, card('content://m/1'));
      await t.pumpAndSettle();
      expect((t.widget<Image>(find.byType(Image)).image as MemoryImage).bytes, _png);

      await pump(t, card('content://m/2'));
      await t.pumpAndSettle();
      expect((t.widget<Image>(find.byType(Image)).image as MemoryImage).bytes, other);
    });
  });
}
