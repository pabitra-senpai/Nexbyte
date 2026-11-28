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

  group('sizes', () {
    test('a stream without a reported size is worked out from its bitrate and length', () {
      // Like Twitch: the sound is inside the video, the sizes come from the bitrate only.
      final info = parseMediaInfo({
        'id': '1',
        'title': 'VOD',
        'duration': 100,
        'formats': [
          {'height': 1080, 'vcodec': 'avc1', 'acodec': 'mp4a', 'tbr': 8000},
          {'height': 720, 'vcodec': 'avc1', 'acodec': 'mp4a', 'tbr': 4000},
          {'height': null, 'vcodec': 'none', 'acodec': 'mp4a', 'abr': 160, 'tbr': 160},
        ],
      }, sourceUrl: 'u', platformId: 'twitch', platformName: 'Twitch');
      expect(info.videoSizes[1080], 100000000); // 8000 kbps x 100 s, sound already included
      expect(info.videoSizes[720], 50000000);
      expect(info.audioBytes, 2000000);
    });

    test('a reported size wins, and separate audio is added to the video', () {
      final info = parseMediaInfo({
        'id': '1',
        'title': 'v',
        'duration': 100,
        'formats': [
          {'height': 720, 'vcodec': 'avc1', 'acodec': 'none', 'filesize': 10000000, 'tbr': 9999},
          {'height': null, 'vcodec': 'none', 'acodec': 'mp4a', 'filesize': 1000000},
        ],
      }, sourceUrl: 'u', platformId: 'youtube', platformName: 'YouTube');
      expect(info.videoSizes[720], 11000000);
    });

    test('audio options carry a size: MP3 from the bitrate, M4A from the stream or 128 kbps', () {
      final info = parseMediaInfo({
        'id': '1',
        'title': 'v',
        'duration': 200,
        'formats': [
          {'height': 360, 'vcodec': 'avc1'},
        ],
      }, sourceUrl: 'u', platformId: 'x', platformName: 'X');
      final audio = info.optionsFor(MediaKind.audio);
      expect(audio[1].sizeBytes, 4800000); // 192 kbps x 200 s
      expect(audio[2].sizeBytes, 3200000); // 128 kbps x 200 s
      expect(audio[0].sizeBytes, 3200000); // no stream size: 128 kbps assumed
    });

    test('no length, no size', () {
      final info = parseMediaInfo({
        'id': '1',
        'title': 'v',
        'formats': [
          {'height': 360, 'vcodec': 'avc1', 'tbr': 500},
        ],
        'thumbnail': 'https://i/a.jpg',
      }, sourceUrl: 'u', platformId: 'x', platformName: 'X');
      expect(info.videoSizes, isEmpty);
      expect(info.audioBytes, isNull);
    });
  });
}
