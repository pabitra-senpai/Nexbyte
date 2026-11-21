import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/repositories/update_repository.dart';

void main() {
  const assets = [
    ReleaseAsset(name: 'nexbyte-v1.1.0-armeabi-v7a.apk', url: 'u1', size: 1),
    ReleaseAsset(name: 'nexbyte-v1.1.0-arm64-v8a.apk', url: 'u2', size: 1),
    ReleaseAsset(name: 'nexbyte-v1.1.0-x86_64.apk', url: 'u3', size: 1),
    ReleaseAsset(name: 'SHA256SUMS.txt', url: 'u4', size: 1),
  ];

  test('pickApk follows the phone ABI preference order', () {
    expect(UpdateRepository.pickApk(assets, ['arm64-v8a', 'armeabi-v7a'])?.url, 'u2');
    expect(UpdateRepository.pickApk(assets, ['armeabi-v7a'])?.url, 'u1');
    expect(UpdateRepository.pickApk(assets, ['x86_64'])?.url, 'u3');
  });

  test('pickApk returns null when nothing fits', () {
    expect(UpdateRepository.pickApk(assets, ['mips']), isNull);
    expect(UpdateRepository.pickApk(const [], ['arm64-v8a']), isNull);
  });

  test('pickApk falls back to a universal APK', () {
    const list = [ReleaseAsset(name: 'nexbyte-v1.0.0-universal.apk', url: 'x', size: 1)];
    expect(UpdateRepository.pickApk(list, ['arm64-v8a'])?.url, 'x');
  });

  test('parseRelease reads tag, notes and assets; ignores prereleases', () {
    final r = UpdateRepository.parseRelease({
      'tag_name': 'v1.2.3',
      'body': 'Notes',
      'draft': false,
      'prerelease': false,
      'assets': [
        {'name': 'a.apk', 'browser_download_url': 'https://x/a.apk', 'size': 10},
        {'name': 'SHA256SUMS.txt', 'browser_download_url': 'https://x/s.txt', 'size': 1},
      ],
    });
    expect(r?.version, '1.2.3');
    expect(r?.notes, 'Notes');
    expect(r?.assets.length, 2);
    expect(r?.checksums?.url, 'https://x/s.txt');
    expect(UpdateRepository.parseRelease({'tag_name': 'v2.0.0', 'prerelease': true}), isNull);
  });
}
