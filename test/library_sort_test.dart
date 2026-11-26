import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/features/library/library_provider.dart';

LibraryItem item(String id, String title, MediaKind kind, {int? size, bool missing = false}) => LibraryItem(
      id: id,
      title: title,
      kind: kind,
      meta: 'x',
      uri: 'content://$id',
      path: '',
      mime: '*/*',
      createdAt: DateTime(2026, 1, 1),
      sizeBytes: size,
      missing: missing,
    );

void main() {
  // The list is kept newest first, so index 0 is the newest file.
  final list = [
    item('a', 'banana', MediaKind.audio, size: 300),
    item('b', 'Apple', MediaKind.video, size: 900),
    item('c', 'cherry', MediaKind.video),
    item('d', 'date', MediaKind.image, size: 50),
  ];
  List<String> ids(List<LibraryItem> l) => [for (final i in l) i.id];

  test('newest keeps the list order, oldest reverses it', () {
    expect(ids(sortLibrary(list, LibrarySort.newest)), ['a', 'b', 'c', 'd']);
    expect(ids(sortLibrary(list, LibrarySort.oldest)), ['d', 'c', 'b', 'a']);
  });

  test('title ignores letter case', () {
    expect(ids(sortLibrary(list, LibrarySort.title)), ['b', 'a', 'c', 'd']);
  });

  test('size puts the largest first and unknown sizes last', () {
    expect(ids(sortLibrary(list, LibrarySort.size)), ['b', 'a', 'd', 'c']);
  });

  test('type groups video, audio, image and keeps the order inside a group', () {
    expect(ids(sortLibrary(list, LibrarySort.kind)), ['b', 'c', 'a', 'd']);
  });

  test('sorting does not change the original list', () {
    sortLibrary(list, LibrarySort.size);
    expect(ids(list), ['a', 'b', 'c', 'd']);
  });

  test('stats add up per type and leave missing files out of the sizes', () {
    final s = libraryStats([...list, item('e', 'gone', MediaKind.video, size: 5000, missing: true)]);
    expect(s.bytes[MediaKind.video], 900);
    expect(s.bytes[MediaKind.audio], 300);
    expect(s.bytes[MediaKind.image], 50);
    expect(s.totalBytes, 1250);
    expect(s.counts[MediaKind.video], 2);
    expect(s.missing, 1);
    expect(s.unknownSize, 1);
  });

  test('empty library has empty stats', () {
    final s = libraryStats(const []);
    expect(s.totalBytes, 0);
    expect(s.missing, 0);
  });
}
