import 'package:flutter_test/flutter_test.dart';
import 'package:nexbyte/data/models/media_models.dart';

PlaylistEntry _e(String url) => PlaylistEntry(title: url, url: url);

DownloadTask _t(String id, DownloadStatus s, {String? batch, double p = 0}) => DownloadTask(
      id: id,
      status: s,
      progress: p,
      request: DownloadRequest(
        url: 'u$id',
        title: 't$id',
        platformId: 'youtube',
        platformName: 'YouTube',
        kind: MediaKind.video,
        optionLabel: 'Best',
        batchId: batch,
        batchTitle: batch == null ? null : 'My list',
      ),
    );

void main() {
  test('newPlaylistEntries skips videos that are already loaded', () {
    final fresh = newPlaylistEntries([_e('a'), _e('b')], [_e('b'), _e('c'), _e('c'), _e('d')]);
    expect(fresh.map((e) => e.url), ['c', 'd']);
  });

  test('BatchSummary counts each state and averages progress', () {
    final list = BatchSummary.from([
      _t('1', DownloadStatus.completed, batch: 'x'),
      _t('2', DownloadStatus.downloading, batch: 'x', p: 0.5),
      _t('3', DownloadStatus.failed, batch: 'x'),
      _t('4', DownloadStatus.queued, batch: 'x'),
      _t('5', DownloadStatus.completed), // not in a batch
    ]);
    expect(list.length, 1);
    final b = list.single;
    expect([b.total, b.completed, b.downloading, b.failed, b.queued], [4, 1, 1, 1, 1]);
    expect(b.failedIds, ['3']);
    expect(b.downloadingIds, ['2']);
    expect(b.queuedIds, ['4']);
    expect(b.hasActive, isTrue);
    // Cancel all never includes finished or failed downloads.
    expect(b.cancelableIds, ['2', '4']);
    expect(b.progress, closeTo((1 + 0.5) / 4, 1e-9));
    expect(b.title, 'My list');
    expect(b.isFinished, isFalse);
  });

  test('paused downloads can be canceled, finished ones cannot', () {
    final b = BatchSummary.from([
      _t('1', DownloadStatus.completed, batch: 'x'),
      _t('2', DownloadStatus.paused, batch: 'x', p: 0.3),
      _t('3', DownloadStatus.paused, batch: 'x'),
    ]).single;
    expect(b.hasActive, isFalse);
    expect(b.pausedIds, ['2', '3']);
    expect(b.cancelableIds, ['2', '3']);
  });

  test('a batch with a single video in the list has no summary', () {
    expect(BatchSummary.from([_t('1', DownloadStatus.queued, batch: 'x')]), isEmpty);
  });

  test('DownloadRequest keeps batch fields through JSON, and old JSON still loads', () {
    final r = _t('1', DownloadStatus.queued, batch: 'x').request;
    final back = DownloadRequest.fromJson(r.toJson());
    expect(back.batchId, 'x');
    expect(back.batchTitle, 'My list');
    final old = r.toJson()
      ..remove('batchId')
      ..remove('batchTitle');
    expect(DownloadRequest.fromJson(old).batchId, isNull);
  });
}
