import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';

void main() {
  const request = DownloadRequest(
    url: 'https://www.youtube.com/watch?v=abc',
    title: 'Clip',
    platformId: 'youtube',
    platformName: 'YouTube',
    kind: MediaKind.video,
    optionLabel: '720p · MP4',
  );

  test('requeued() clears everything left from the previous run', () {
    final old = const DownloadTask(id: '1', request: request, status: DownloadStatus.failed).copyWith(
      progress: 0.8,
      speed: '2 MB/s',
      etaSeconds: 30,
      message: 'Merging…',
      error: 'Taking too long',
      outputUri: 'content://x',
      outputMime: 'video/mp4',
    );
    final fresh = old.requeued();
    expect(fresh.id, '1');
    expect(fresh.request, same(request));
    expect(fresh.status, DownloadStatus.queued);
    expect(fresh.progress, 0);
    expect(fresh.speed, isNull);
    expect(fresh.etaSeconds, isNull);
    expect(fresh.message, isNull);
    expect(fresh.error, isNull);
    expect(fresh.outputUri, isNull);
    expect(fresh.outputMime, isNull);
  });

  test('copyWith(clearInfo) keeps the values it is given (the error of a failed task)', () {
    final failed = const DownloadTask(id: '1', request: request, status: DownloadStatus.downloading, progress: 0.4)
        .copyWith(status: DownloadStatus.failed, clearInfo: true, error: 'No internet connection');
    expect(failed.error, 'No internet connection');
    expect(failed.progress, 0.4); // progress is not part of clearInfo
  });
}
