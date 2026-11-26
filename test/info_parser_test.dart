import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/engine/engine_errors.dart';
import 'package:nexbyte/data/engine/info_parser.dart';
import 'package:nexbyte/data/models/media_models.dart';

void main() {
  final video = <String, dynamic>{
    'id': 'abc',
    'title': ' My video ',
    'uploader': 'Some channel',
    'duration': 754,
    'thumbnail': 'https://i.ytimg.com/vi/abc/maxresdefault.jpg',
    'formats': [
      {'height': 1080, 'vcodec': 'avc1'},
      {'height': 720, 'vcodec': 'avc1'},
      {'height': 720, 'vcodec': 'vp9'},
      {'height': 360, 'vcodec': 'avc1'},
      {'height': null, 'vcodec': 'none'},
      {'height': 1440, 'vcodec': 'none'},
    ],
    'thumbnails': [
      {'url': 'https://i/a_small.jpg', 'width': 320, 'height': 180},
      {'url': 'https://i/a_hd.jpg', 'width': 1280, 'height': 720},
      {'url': 'https://i/a_max.jpg', 'width': 1920, 'height': 1080},
      {'url': 'https://i/a_max.webp', 'width': 1920, 'height': 1080},
    ],
  };

  test('parses a video', () {
    final info = parseMediaInfo(video, sourceUrl: 'u', platformId: 'youtube', platformName: 'YouTube');
    expect(info.title, 'My video');
    expect(info.author, 'Some channel');
    expect(info.duration, const Duration(seconds: 754));
    expect(info.videoHeights, [1080, 720, 360]);
    expect(info.hasVideo, isTrue);
    expect(info.kinds, [MediaKind.video, MediaKind.audio, MediaKind.image]);
    expect(info.images.single.original, 'https://i/a_max.jpg');
    expect(info.images.single.hd, 'https://i/a_hd.jpg');
    expect(info.images.single.standard, 'https://i/a_small.jpg');
    expect(info.optionsFor(MediaKind.video).first.tag, 'Best');
  });

  test('parses an image carousel (no video)', () {
    final info = parseMediaInfo(
      {
        'id': 'post',
        'title': 'Post',
        'entries': [
          {'url': 'https://i/1.jpg', 'ext': 'jpg'},
          {'url': 'https://i/2.jpg', 'ext': 'jpg'},
        ],
      },
      sourceUrl: 'u',
      platformId: 'x',
      platformName: 'X',
    );
    expect(info.hasVideo, isFalse);
    expect(info.kinds, [MediaKind.image]);
    expect(info.images.length, 2);
    expect(info.optionsFor(MediaKind.image).length, 1);
  });

  test('rejects live streams', () {
    expect(
      () => parseMediaInfo({'is_live': true}, sourceUrl: 'u', platformId: 'x', platformName: 'X'),
      throwsA(isA<EngineException>()),
    );
  });

  test('buildYtDlpArgs', () {
    const base = DownloadRequest(
      url: 'u',
      title: 't',
      platformId: 'youtube',
      platformName: 'YouTube',
      kind: MediaKind.video,
      optionLabel: '720p · MP4',
      height: 720,
      extraArgs: ['--no-playlist'],
    );
    final v = buildYtDlpArgs(base);
    expect(v, containsAll(['--no-playlist', '-f', '--merge-output-format', 'mp4']));
    expect(v.join(' '), contains('height<=720'));

    const mp3 = DownloadRequest(
      url: 'u',
      title: 't',
      platformId: 'youtube',
      platformName: 'YouTube',
      kind: MediaKind.audio,
      optionLabel: 'MP3',
      audioFormat: 'mp3',
      audioQuality: '192K',
    );
    expect(buildYtDlpArgs(mp3), containsAll(['-x', '--audio-format', 'mp3', '192K']));
  });

  test('friendlyError picks the message from the error code, not from the text', () {
    expect(friendlyError(EngineException('private', 'x')), 'Video is private or removed');
    expect(friendlyError(EngineException('login_required', 'x')), 'Age-restricted or login required');
    expect(friendlyError(EngineException('geo_blocked', 'x')), 'Not available in your country');
    expect(friendlyError(EngineException('network', 'x')), 'No internet connection');
    expect(friendlyError(EngineException('no_space', 'x')), 'Not enough storage');
    expect(friendlyError(EngineException('unsupported', 'x')), 'Site not supported yet');
    expect(friendlyError(EngineException('ig_private', 'x')), 'This Instagram post is private');
    expect(friendlyError(EngineException('fb_login', 'x')), errorMessages[ErrorCode.fbLogin]);
    // Raw yt-dlp wording no longer decides anything.
    expect(friendlyError(EngineException('ENGINE', 'ERROR: Private video. Sign in')), errorMessages[ErrorCode.unknown]);
    expect(friendlyError(EngineException('brand_new_code', 'x')), errorMessages[ErrorCode.unknown]);
    // Errors raised by Dart's own network code are recognised by type.
    expect(friendlyError(const SocketException('x')), 'No internet connection');
    expect(friendlyError(TimeoutException('x')), errorMessages[ErrorCode.timeout]);
  });
}
