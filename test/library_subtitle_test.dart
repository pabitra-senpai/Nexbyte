import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';

LibraryItem file(String mime, String meta) => LibraryItem(
      id: 'a',
      title: 'My video',
      kind: MediaKind.video,
      meta: meta,
      uri: 'content://x',
      path: '',
      mime: mime,
      createdAt: DateTime(2026, 11, 28),
    );

void main() {
  group('LibraryItem.isSubtitle', () {
    test('a .srt or .vtt file is a subtitle', () {
      expect(file('application/x-subrip', 'SRT · YouTube').isSubtitle, isTrue);
      expect(file('text/vtt', 'VTT · YouTube').isSubtitle, isTrue);
    });

    test('an older caption file is found by its type label even without the mime', () {
      expect(file('*/*', 'SRT · YouTube').isSubtitle, isTrue);
    });

    test('video, audio and image files are not subtitles', () {
      expect(file('video/mp4', 'MP4 · YouTube').isSubtitle, isFalse);
      expect(file('audio/mpeg', 'MP3 · YouTube').isSubtitle, isFalse);
      expect(file('image/jpeg', 'JPG · Pinterest').isSubtitle, isFalse);
    });
  });
}
