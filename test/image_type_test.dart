import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/core/utils/image_type.dart';
import 'package:nexbyte/data/models/media_models.dart';
import 'package:nexbyte/data/platforms/instagram_handler.dart';

void main() {
  test('sniffImageExt reads the real type from the first bytes', () {
    expect(sniffImageExt([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0]), 'jpg');
    expect(sniffImageExt([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]), 'png');
    expect(sniffImageExt('RIFF\u0000\u0000\u0000\u0000WEBPVP8 '.codeUnits), 'webp');
    expect(sniffImageExt('GIF89a'.codeUnits), 'gif');
    expect(sniffImageExt([0, 0, 0, 0x18, ...'ftypavif'.codeUnits]), 'avif');
    expect(sniffImageExt([0, 0, 0, 0x18, ...'ftypheic'.codeUnits]), 'heic');
    expect(sniffImageExt('<!DOCTYPE html>'.codeUnits), isNull);
    expect(sniffImageExt(const []), isNull);
  });

  test('Instagram sends a Referer and a browser User-Agent for images', () {
    const h = InstagramHandler();
    expect(h.requestHeaders['Referer'], 'https://www.instagram.com/');
    expect(h.userAgent, isNotNull);
  });

  test('DownloadRequest keeps headers and reads old saved tasks', () {
    const r = DownloadRequest(
      url: 'https://www.instagram.com/p/x/',
      title: 't',
      platformId: 'instagram',
      platformName: 'Instagram',
      kind: MediaKind.image,
      optionLabel: 'Original',
      httpHeaders: {'Referer': 'https://www.instagram.com/'},
      userAgent: 'UA',
    );
    final back = DownloadRequest.fromJson(r.toJson());
    expect(back.httpHeaders, r.httpHeaders);
    expect(back.userAgent, 'UA');

    final old = r.toJson()..remove('httpHeaders')..remove('userAgent');
    final legacy = DownloadRequest.fromJson(old);
    expect(legacy.httpHeaders, isEmpty);
    expect(legacy.userAgent, isNull);
  });
}
