import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_log.dart';
import '../../core/messenger.dart';
import '../../core/utils/file_names.dart';
import '../../core/utils/image_type.dart';
import '../../core/utils/thumb_cache.dart';
import '../../core/utils/thumb_source.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/engine/engine_errors.dart';
import '../../data/engine/info_parser.dart';
import '../../data/models/media_models.dart';
import '../../data/platforms/platform_registry.dart';
import '../../data/repositories/record_store.dart';
import '../library/library_provider.dart';
import '../settings/engine_busy_provider.dart';
import '../settings/settings_provider.dart';

/// Queue + progress + saving. Video/audio run in yt-dlp (native);
/// images are fetched over HTTP here and saved with MediaStore (native).
class DownloadsNotifier extends Notifier<List<DownloadTask>> {
  StreamSubscription<Map<String, dynamic>>? _sub;
  StreamSubscription<NetworkState>? _netSub;
  Timer? _retryTimer;
  Timer? _eventRetryTimer;

  /// Last id handed out. A monotonic clock keeps playlist rows unique even when several are
  /// added in the same microsecond, and keeps ids numeric for the native temp-file names.
  static int _lastId = 0;
  int _lastNotifKey = -1;
  bool _serviceMaybeRunning = true; // unknown at launch: the service may be left over from before
  bool _askedNotification = false;

  /// In-flight image HTTP requests, so cancel() can stop the transfer in Dart too.
  final Map<String, HttpClientRequest> _imageRequests = {};

  /// Canceled downloads that can still be restored with Undo.
  /// Partial files are kept until the undo window closes.
  static const undoWindow = Duration(seconds: 6);
  final Map<String, _PendingCancel> _pendingCancels = {};

  /// Finished or failed rows removed with "Clear" that can still be brought back with Undo.
  /// Only the list entries are removed; downloaded files are never touched.
  final Map<int, _PendingClear> _pendingClears = {};
  int _clearSeq = 0;

  /// How long a download waits before each automatic retry (see "Retry automatically").
  /// The wait grows each time; after the last one the download is marked failed.
  /// A plain field so tests can use short waits.
  static List<Duration> retryDelays = const [Duration(seconds: 10), Duration(seconds: 30), Duration(seconds: 90)];

  /// How many finished downloads the list keeps (and saves). Older ones drop off the list, but their files
  /// stay on the phone and in the Library. The Downloads screen says so when the list is full.
  static const keepCompleted = 20;

  /// Only errors that a new try can fix. A private video or a full disk would fail again.
  static const _retryCodes = {ErrorCode.network, ErrorCode.timeout};

  final Map<String, int> _attempts = {}; // automatic retries used so far, per download
  final Map<String, DateTime> _notBefore = {}; // a queued download waits until this moment
  Timer? _backoffTimer;

  EngineChannel get _engine => ref.read(engineProvider);

  /// Subscribes to native progress. A broken stream would otherwise leave running tasks
  /// with no "done"/"error" event at all, so they are requeued and the stream is retried.
  void _listenEvents() {
    unawaited(_sub?.cancel());
    _sub = _engine.events.listen(_onEvent, onError: (_) {
      AppLog.add('engine', 'Progress events stopped; requeued running downloads');
      for (final t in [...state]) {
        if (t.status == DownloadStatus.downloading) {
          _update(t.id, (x) => x.copyWith(status: DownloadStatus.queued, clearInfo: true));
        }
      }
      _pump();
      _eventRetryTimer?.cancel();
      _eventRetryTimer = Timer(const Duration(seconds: 2), () {
        _eventRetryTimer = null;
        _listenEvents();
      });
    });
  }

  /// When a download that lost its connection will try again, and which try that is.
  /// Null when the download is not waiting for an automatic retry. The Downloads screen counts
  /// the seconds down from [RetryInfo.at] on its own.
  RetryInfo? retryInfo(String id) {
    final at = _notBefore[id];
    final used = _attempts[id];
    if (at == null || used == null) return null;
    return RetryInfo(at: at, attempt: used, total: retryDelays.length);
  }

  /// The line shown while a download waits for an automatic retry.
  static String retryMessage(Duration wait, int attempt, int total) => wait <= Duration.zero
      ? 'Connection lost. Trying again now ($attempt of $total)'
      : 'Connection lost. Trying again in ${_wait(wait)} ($attempt of $total)';

  @override
  List<DownloadTask> build() {
    _listenEvents();
    // The native download pool follows the "Max downloads" setting.
    // Raising it also starts queued downloads at once, without waiting for a running one to end.
    ref.listen<int>(settingsProvider.select((s) => s.maxDownloads), (_, n) {
      _quiet(_engine.setMaxDownloads(n));
      _pump();
    });
    // Turning "Retry automatically" off ends the retries that are still waiting.
    ref.listen<bool>(settingsProvider.select((s) => s.autoRetry), (prev, next) {
      if (prev == true && !next) _cancelWaitingRetries();
    });
    // Downloads wait while yt-dlp is being updated, and go on right after.
    ref.listen<bool>(engineBusyProvider, (_, busy) {
      if (!busy) _pump();
    });
    // The moment the connection changes (Wi-Fi back, internet verified), waiting downloads go on.
    _netSub = _engine.networkEvents.listen((net) {
      _retryTimer?.cancel();
      _retryTimer = null;
      // The connection is back: downloads waiting to retry do not need to wait any longer.
      if (net.online) {
        _notBefore.clear();
        // Thumbnails that could not be loaded while offline try again now.
        ThumbCache.retryFailed();
      }
      _pump();
    }, onError: (_) {
      // Keep the last known state; the per-download Wi-Fi check still applies.
      AppLog.add('engine', 'Network events stopped; keeping the last known state');
    });
    // Taken now: while the provider is being disposed it can no longer be read through [ref].
    final engineAtStart = _engine;
    ref.onDispose(() {
      _sub?.cancel();
      _netSub?.cancel();
      _retryTimer?.cancel();
      _eventRetryTimer?.cancel();
      _backoffTimer?.cancel();
      for (final p in _pendingCancels.values) {
        p.timer.cancel();
        _quiet(engineAtStart.cancelDownload(p.task.id, deleteTemp: true));
      }
      _pendingCancels.clear();
      for (final p in _pendingClears.values) {
        p.timer.cancel();
      }
      _pendingClears.clear();
    });
    final loaded = _load();
    Future.microtask(() async {
      _quiet(_engine.setMaxDownloads(ref.read(settingsProvider).maxDownloads));
      // Downloads still running in the native engine (the app was closed mid-download)
      // go back to "downloading" instead of staying paused, and the notification
      // left over from a previous run is refreshed or cleared.
      await _reconcileWithEngine();
      await _applyPendingNotificationAction();
      _syncService();
      _pump();
    });
    return loaded;
  }

  /// Puts tasks the native engine is still working on back into "downloading".
  Future<void> _reconcileWithEngine() async {
    List<String> running;
    try {
      running = await _engine.runningTaskIds();
    } catch (_) {
      return; // not running on Android, or the engine is not ready yet
    }
    if (running.isEmpty) return;
    final ids = running.toSet();
    final list = [...state];
    var changed = false;
    for (var i = 0; i < list.length; i++) {
      final t = list[i];
      if (t.status == DownloadStatus.paused && ids.contains(t.id)) {
        list[i] = t.copyWith(status: DownloadStatus.downloading, clearInfo: true);
        changed = true;
      }
    }
    if (changed) state = list;
  }

  /// A notification button (Pause all / Cancel all) was tapped while the app screen was closed:
  /// the native side stopped the downloads then, and the same action is applied to the list now,
  /// before the queue starts again.
  Future<void> _applyPendingNotificationAction() async {
    try {
      final pending = await _engine.takePendingAction();
      if (pending != null) _applyNotificationAction(pending.action, alsoIds: pending.ids, announce: false);
    } catch (_) {
      // not running on Android, or the engine is not ready yet
    }
  }

  /// Downloads that finished while the app was closed, reported by the native side
  /// (see `nx_done.jsonl` in EngineBridge.kt).
  void restoreCompleted(List<Map<String, dynamic>> records) {
    for (final r in records) {
      final id = r['taskId'] as String?;
      if (id != null) _finishNative(id, r);
    }
    _persist();
  }

  // ---------- storage ----------

  List<DownloadTask> _load() {
    final rows = ref.read(recordStoreProvider).load(kDownloadsCollection);
    final list = <DownloadTask>[];
    for (final e in rows) {
      try {
        list.add(DownloadTask.fromJson(e));
      } catch (_) {
        // One damaged row must not hide (and later overwrite) every other download.
        AppLog.add('storage', 'Skipped one unreadable download row');
      }
    }
    // The app was closed while these were running: let the user resume them.
    return [
      for (final t in list)
        t.status == DownloadStatus.downloading ? t.copyWith(status: DownloadStatus.paused, clearInfo: true) : t,
    ];
  }

  void _persist() {
    var completed = 0;
    final keep = <DownloadTask>[];
    for (final t in state) {
      if (t.status == DownloadStatus.completed) {
        completed++;
        if (completed > keepCompleted) continue;
      }
      keep.add(t);
    }
    ref.read(recordStoreProvider).save(kDownloadsCollection, [for (final t in keep) t.toJson()]);
  }

  // ---------- public actions ----------

  /// Returns false if the same download is already in the list.
  bool add(DownloadRequest request) {
    final duplicate = state.any((t) =>
        t.request.url == request.url &&
        t.request.optionLabel == request.optionLabel &&
        t.request.imageUrls.join() == request.imageUrls.join() &&
        t.status != DownloadStatus.completed &&
        t.status != DownloadStatus.failed);
    if (duplicate) return false;

    final now = DateTime.now().microsecondsSinceEpoch;
    final id = now > _lastId ? now : _lastId + 1;
    _lastId = id;
    final task = DownloadTask(
      id: id.toString(),
      request: request,
      status: DownloadStatus.queued,
    );
    state = [task, ...state];
    _persist();
    // Save the thumbnail now, so it also shows later without internet.
    final thumb = request.thumbnailUrl;
    if (thumb != null && thumb.isNotEmpty) unawaited(ThumbCache.get(thumb));
    // Ask for the notification permission at the moment it is first needed,
    // not when the app opens (people deny a dialog they do not understand yet).
    if (!_askedNotification) {
      _askedNotification = true;
      unawaited(_engine.requestNotificationPermission().catchError((_) {}));
    }
    _pump();
    return true;
  }

  void togglePause(String id) {
    final t = _find(id);
    if (t == null) return;
    if (t.status == DownloadStatus.downloading) {
      // yt-dlp cannot truly pause: stop the process, keep partial files,
      // and let "Resume" continue from them.
      _forgetRetry(id);
      _update(id, (x) => x.copyWith(status: DownloadStatus.paused, clearInfo: true));
      _quiet(_engine.cancelDownload(id, deleteTemp: false));
      _pump();
    } else if (t.status == DownloadStatus.paused || t.status == DownloadStatus.failed) {
      _forgetRetry(id); // a hand-made retry starts with a fresh set of automatic retries
      _update(id, (x) => x.requeued());
      _pump();
    }
  }

  void retry(String id) => togglePause(id);

  /// Pauses everything that is running or waiting (only the tasks in [only], when given).
  /// Partial files are kept, so "Resume" continues.
  void pauseAll({Set<String>? only, bool pump = true}) {
    final list = [...state];
    var changed = false;
    for (var i = 0; i < list.length; i++) {
      final t = list[i];
      if (only != null && !only.contains(t.id)) continue;
      if (t.status == DownloadStatus.downloading) {
        _quiet(_engine.cancelDownload(t.id, deleteTemp: false));
      } else if (t.status != DownloadStatus.queued) {
        continue;
      }
      _forgetRetry(t.id);
      list[i] = t.copyWith(status: DownloadStatus.paused, clearInfo: true);
      changed = true;
    }
    if (!changed) return;
    state = list;
    _persist();
    _syncService();
    // A slot may have freed up: start the next queued task (cancelAll handles that itself).
    if (pump) _pump();
  }

  /// Continues every paused download (only the tasks in [only], when given).
  void resumeAll({Set<String>? only}) {
    for (final t in [...state]) {
      if (t.status != DownloadStatus.paused) continue;
      if (only != null && !only.contains(t.id)) continue;
      togglePause(t.id);
    }
  }

  /// Cancels everything that is running or waiting (and the downloads in [alsoIds]).
  /// With [only], just the tasks in that set; [includePaused] also takes paused ones.
  /// Finished and failed downloads are never touched, and files already saved stay.
  /// Same as canceling each one: the partial files stay for [undoWindow], so Undo can bring them back.
  /// Returns the ids that were canceled.
  List<String> cancelAll({Iterable<String> alsoIds = const [], Set<String>? only, bool includePaused = false}) {
    final extra = alsoIds.toSet();
    // Remember each place BEFORE anything is removed: canceling one at a time shortens
    // the list, so a later index would no longer be the task's original position.
    final targets = [
      for (var i = 0; i < state.length; i++)
        if ((only == null || only.contains(state[i].id)) &&
            (state[i].status == DownloadStatus.downloading ||
                state[i].status == DownloadStatus.queued ||
                (includePaused && state[i].status == DownloadStatus.paused) ||
                (state[i].status != DownloadStatus.completed &&
                    state[i].status != DownloadStatus.failed &&
                    extra.contains(state[i].id))))
          (id: state[i].id, index: i),
    ];
    if (targets.isEmpty) return const [];
    // Pause first, so canceling one does not let the queue start the next one.
    pauseAll(only: {for (final t in targets) t.id}, pump: false);
    return [for (final t in targets) if (cancel(t.id, restoreIndex: t.index)) t.id];
  }

  /// "Cancel all" of one playlist card: its unfinished downloads go, with one Undo.
  void cancelBatch(Iterable<String> ids) {
    final canceled = cancelAll(only: ids.toSet(), includePaused: true);
    _announceCanceled(canceled);
  }

  void _announceCanceled(List<String> ids) {
    if (ids.isEmpty) return;
    showUndoToast('Canceled ${ids.length} download${ids.length == 1 ? '' : 's'}', () {
      var back = 0;
      for (final id in ids) {
        if (undoCancel(id)) back++;
      }
      if (back == 0) showToast('Too late to undo');
    }, undoWindow: undoWindow);
  }

  /// A button of the progress notification was tapped ("pauseAll" or "cancelAll").
  void _applyNotificationAction(String? action, {Iterable<String> alsoIds = const [], bool announce = true}) {
    switch (action) {
      case 'pauseAll':
        pauseAll();
        if (announce) showToast('Downloads paused');
      case 'cancelAll':
        final ids = cancelAll(alsoIds: alsoIds);
        if (announce) _announceCanceled(ids);
    }
  }

  /// Removes the download but keeps its partial files for [undoWindow],
  /// so [undoCancel] can bring it back and resume. Returns false if not found.
  bool cancel(String id, {int? restoreIndex}) {
    final index = state.indexWhere((x) => x.id == id);
    if (index < 0) return false;
    final task = state[index];
    _forgetRetry(id);
    state = [...state]..removeAt(index);
    // Stop the native process and any Dart-side image transfer (it does not know about
    // the native cancel) so a cancelled picture is not saved after the cancel.
    final imageReq = _imageRequests.remove(id);
    if (imageReq != null) {
      try {
        imageReq.abort();
      } catch (_) {}
    }
    _quiet(_engine.cancelDownload(id, deleteTemp: false));
    _pendingCancels[id]?.timer.cancel();
    _pendingCancels[id] = _PendingCancel(task, restoreIndex ?? index, Timer(undoWindow, () => _finalizeCancel(id)));
    _persist();
    _syncService();
    _pump();
    return true;
  }

  /// Restores a just-canceled download and resumes it from its partial files.
  /// Returns false if the undo window has already closed.
  bool undoCancel(String id) {
    final p = _pendingCancels.remove(id);
    if (p == null) return false;
    p.timer.cancel();
    final list = [...state];
    list.insert(p.index.clamp(0, list.length), p.task.requeued());
    state = list;
    _persist();
    _pump();
    return true;
  }

  void _finalizeCancel(String id) {
    if (_pendingCancels.remove(id) == null) return;
    _quiet(_engine.cancelDownload(id, deleteTemp: true));
  }

  void clearFinished() {
    state = state.where((t) => t.status != DownloadStatus.completed).toList();
    _persist();
  }

  /// Removes only the downloads that failed, so they do not pile up forever.
  void clearFailed() {
    state = state.where((t) => t.status != DownloadStatus.failed).toList();
    _persist();
  }

  /// Removes every row with [status] from the list, like [clearFinished] / [clearFailed], but keeps
  /// them for [undoWindow] so [undoClear] can bring them back in their old places.
  /// Returns the id to pass to [undoClear], or null if there was nothing to remove.
  int? clearWithUndo(DownloadStatus status) {
    final tasks = <DownloadTask>[];
    final indexes = <int>[];
    for (var i = 0; i < state.length; i++) {
      if (state[i].status == status) {
        tasks.add(state[i]);
        indexes.add(i);
      }
    }
    if (tasks.isEmpty) return null;
    state = state.where((t) => t.status != status).toList();
    _persist();
    final token = ++_clearSeq;
    _pendingClears[token] = _PendingClear(tasks, indexes, Timer(undoWindow, () => _pendingClears.remove(token)));
    return token;
  }

  /// Removes one finished or failed row from the list, with the same Undo as [clearWithUndo].
  /// Only the list entry goes; a saved file stays. Returns the token for [undoClear], or null when
  /// there is no such row (or it is still running, which is canceled with [cancel] instead).
  int? removeWithUndo(String id) {
    final index = state.indexWhere((t) => t.id == id);
    if (index < 0) return null;
    final task = state[index];
    if (task.status != DownloadStatus.completed && task.status != DownloadStatus.failed) return null;
    state = [...state]..removeAt(index);
    _persist();
    final token = ++_clearSeq;
    _pendingClears[token] = _PendingClear([task], [index], Timer(undoWindow, () => _pendingClears.remove(token)));
    return token;
  }

  /// Puts back the rows removed by [clearWithUndo]. Returns false if the undo window has closed.
  bool undoClear(int token) {
    final p = _pendingClears.remove(token);
    if (p == null) return false;
    p.timer.cancel();
    final list = [...state];
    final known = {for (final t in list) t.id};
    for (var i = 0; i < p.tasks.length; i++) {
      if (known.contains(p.tasks[i].id)) continue;
      list.insert(p.indexes[i].clamp(0, list.length), p.tasks[i]);
    }
    state = list;
    _persist();
    return true;
  }

  /// Re-queues every failed download at once.
  void retryAllFailed() {
    for (final t in [...state]) {
      if (t.status == DownloadStatus.failed) togglePause(t.id);
    }
  }

  // ---------- queue ----------

  DownloadTask? _find(String id) {
    for (final t in state) {
      if (t.id == id) return t;
    }
    return null;
  }

  bool _isActive(String id) => _find(id)?.status == DownloadStatus.downloading;

  void _pump() {
    if (ref.read(engineBusyProvider)) return; // yt-dlp is being updated
    final max = ref.read(settingsProvider).maxDownloads;
    var running = state.where((t) => t.status == DownloadStatus.downloading).length;
    final now = DateTime.now();
    for (final t in state.where((t) => t.status == DownloadStatus.queued).toList()) {
      if (running >= max) break;
      if (_find(t.id)?.status != DownloadStatus.queued) continue;
      final due = _notBefore[t.id];
      if (due != null && due.isAfter(now)) continue; // waiting to retry
      _notBefore.remove(t.id);
      running++;
      _start(t);
    }
  }

  Future<void> _start(DownloadTask t) async {
    _update(t.id, (x) => x.copyWith(status: DownloadStatus.downloading, clearInfo: true));
    try {
      // Wi-Fi only: needs Wi-Fi that really reaches the internet (a Wi-Fi without internet waits too).
      final net = ref.read(settingsProvider).wifiOnly ? await _engine.networkState() : null;
      if (net != null && (!net.wifi || !net.online)) {
        if (_isActive(t.id)) {
          _update(
            t.id,
            (x) => x.copyWith(
              status: DownloadStatus.queued,
              message: net.wifi ? 'Waiting for internet' : 'Waiting for Wi-Fi',
            ),
          );
        }
        // Safety net: the network event above normally restarts the queue sooner.
        _retryTimer ??= Timer(const Duration(seconds: 10), () {
          _retryTimer = null;
          _pump();
        });
        return;
      }
      final storageOk = await _engine.ensureStoragePermission();
      if (!_isActive(t.id)) return; // paused or canceled while the permission dialog was open
      if (!storageOk) {
        throw EngineException('storage_permission', 'Storage permission is not granted');
      }
      final free = await _engine.freeBytesFor(ref.read(settingsProvider).saveTreeUri);
      if (free != null && free < 30 * 1024 * 1024) {
        throw EngineException(ErrorCode.noSpace, 'No space left on device');
      }
      if (!_isActive(t.id)) return; // paused or canceled while checking

      if (t.request.kind == MediaKind.image) {
        await _runImages(t);
      } else {
        final s = ref.read(settingsProvider);
        await _engine.startDownload(
          taskId: t.id,
          url: t.request.url,
          args: buildYtDlpArgs(t.request, defaultSubLangs: ref.read(settingsProvider).subLangs),
          displayBase: fileBaseName(t.request, s.fileNameTemplate),
          treeUri: s.saveTreeUri,
          title: t.request.title,
          kind: t.request.kind.name,
          thumbnailUrl: t.request.thumbnailUrl,
          platformName: t.request.platformName,
        );
      }
    } catch (e) {
      _fail(t.id, e);
    }
  }

  // ---------- images (HTTP) ----------

  Future<void> _runImages(DownloadTask t) async {
    final urls = t.request.imageUrls;
    if (urls.isEmpty) throw EngineException('image', 'No image selected');
    final cache = await _engine.cacheDir();
    // The site's own headers (for example Instagram's Referer) go with every image request.
    // Handler values fill in for older queued tasks that were saved without them.
    final site = platformRegistry.find(Uri.tryParse(t.request.url) ?? Uri());
    final headers = {...?site?.requestHeaders, ...t.request.httpHeaders};
    final client = HttpClient()
      ..userAgent = t.request.userAgent ?? site?.userAgent ?? 'Nexbyte'
      ..connectionTimeout = const Duration(seconds: 15);
    String? lastUri;
    String? lastMime;
    final settings = ref.read(settingsProvider);
    final base = fileBaseName(t.request, settings.fileNameTemplate);
    try {
      for (var i = 0; i < urls.length; i++) {
        if (!_isActive(t.id)) return;
        final req = await client.getUrl(Uri.parse(urls[i]));
        _imageRequests[t.id] = req;
        headers.forEach(req.headers.set);
        final res = await req.close();
        if (res.statusCode >= 400) {
          await res.drain<void>();
          throw EngineException('http', 'Download failed (${res.statusCode})');
        }
        final tmp = File('$cache/${t.id}_$i.part');
        // Fail after 30 s of silence instead of keeping the download "running" forever.
        await res.timeout(const Duration(seconds: 30)).pipe(tmp.openWrite());
        if (!_isActive(t.id)) {
          _deleteQuietly(tmp);
          return;
        }
        // The file type comes from the file's own bytes, not from the link or the server.
        final ext = await _detectImageExt(tmp, urls[i], res.headers.contentType?.mimeType);
        // A cancel can arrive while the file type is inspected: never publish it afterwards.
        if (!_isActive(t.id)) {
          _deleteQuietly(tmp);
          return;
        }
        final suffix = urls.length > 1 ? '_${i + 1}' : (t.request.isThumbnail ? '_thumbnail' : '');
        final name = '$base$suffix.$ext';
        final saved = await _engine.saveToPublic(tmp.path, name, _imageMime(ext), treeUri: settings.saveTreeUri);
        _deleteQuietly(tmp);
        _noteFallback(saved);
        // Each picture gets its OWN thumbnail (the old code gave every picture of a post the same cover).
        final item = _libraryItem(t, saved, imageIndex: i);
        // A retry re-downloads the whole batch. The picture URL is the stable identity of
        // one image, so do not add a second Library row for a picture already listed.
        final library = ref.read(libraryProvider.notifier);
        final alreadyListed = library.state.any((x) =>
            x.kind == MediaKind.image &&
            x.title == item.title &&
            x.thumbnailUrl != null &&
            x.thumbnailUrl == item.thumbnailUrl);
        if (!alreadyListed) library.add(item);
        lastUri = item.uri;
        lastMime = item.mime;
        _update(t.id, (x) => x.copyWith(progress: (i + 1) / urls.length));
      }
      if (_isActive(t.id)) _markCompleted(t.id, lastUri, lastMime);
    } finally {
      _imageRequests.remove(t.id);
      client.close(force: true);
    }
  }

  /// Real type of a downloaded image (magic bytes first). If the bytes are unknown, falls back
  /// to the server's type and the link, but a text or JSON answer is an error page, not an image.
  Future<String> _detectImageExt(File f, String url, String? mime) async {
    final raf = await f.open();
    final List<int> head;
    try {
      head = await raf.read(16);
    } finally {
      await raf.close();
    }
    final sniffed = sniffImageExt(head);
    if (sniffed != null) return sniffed;
    if (mime != null && (mime.startsWith('text/') || mime.contains('json'))) {
      _deleteQuietly(f);
      throw EngineException('http', 'The site did not return an image');
    }
    return _imageExt(url, mime);
  }

  String _imageExt(String url, String? mime) {
    final path = url.toLowerCase().split('?').first;
    for (final e in const ['jpg', 'jpeg', 'png', 'webp']) {
      if (path.endsWith('.$e')) return e == 'jpeg' ? 'jpg' : e;
    }
    return switch (mime) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
  }

  String _imageMime(String ext) => switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'heic' => 'image/heic',
        'avif' => 'image/avif',
        _ => 'image/jpeg',
      };

  void _deleteQuietly(File f) {
    try {
      f.deleteSync();
    } catch (_) {}
  }

  // ---------- engine events ----------

  void _onEvent(Map<String, dynamic> e) {
    // A button of the notification (no task id): "pauseAll" / "cancelAll".
    if (e['type'] == 'action') {
      _applyNotificationAction(e['action'] as String?);
      return;
    }
    final id = e['taskId'] as String?;
    if (id == null || !_isActive(id)) return; // late event for a paused/removed task

    switch (e['type']) {
      case 'progress':
        final pct = ((e['progress'] as num?) ?? 0).toDouble();
        final secs = (e['eta'] as num?)?.toInt();
        _update(
          id,
          (x) => x.copyWith(
            progress: (pct / 100).clamp(0.0, 1.0),
            speed: e['speed'] as String?,
            etaSeconds: (secs == null || secs <= 0) ? -1 : secs,
            message: '',
          ),
        );
      case 'status':
        _update(id, (x) => x.copyWith(message: e['message'] as String?));
      case 'done':
        _finishNative(id, Map<String, dynamic>.from(e));
      case 'error':
        _fail(id, EngineException((e['code'] ?? 'engine').toString(), (e['message'] ?? '').toString()));
    }
  }

  void _finishNative(String id, Map<String, dynamic> saved) {
    final t = _find(id);
    if (t == null || t.status == DownloadStatus.completed) return; // already recorded
    _noteFallback(saved);
    final item = _libraryItem(t, saved);
    ref.read(libraryProvider.notifier).add(item);
    _markCompleted(id, item.uri, item.mime);
  }

  /// The chosen folder could not be written to (deleted, access taken away, SD card removed):
  /// the file went to Download/Nexbyte instead. Say so once, so it is not a surprise.
  void _noteFallback(Map<String, dynamic> saved) {
    if (saved['fallback'] == true) {
      showToast('The folder you chose is not available. Saved in Downloads/Nexbyte instead');
    }
  }

  void _markCompleted(String id, String? uri, String? mime) {
    _forgetRetry(id);
    _update(
      id,
      (x) => x.copyWith(
        status: DownloadStatus.completed,
        progress: 1,
        clearInfo: true,
        outputUri: uri,
        outputMime: mime,
      ),
    );
    _pump();
  }

  void _fail(String id, Object error) {
    if (!_isActive(id)) return;
    final task = _find(id);
    final code = errorCodeOf(error);
    final raw = error is EngineException ? error.message : '$error';
    AppLog.add('download failed', '${task?.request.platformName ?? 'unknown site'} · $code · $raw');

    final used = _attempts[id] ?? 0;
    if (ref.read(settingsProvider).autoRetry && _retryCodes.contains(code) && used < retryDelays.length) {
      final delay = retryDelays[used];
      _attempts[id] = used + 1;
      _notBefore[id] = DateTime.now().add(delay);
      _update(
        id,
        (x) => x.copyWith(
          status: DownloadStatus.queued,
          message: retryMessage(delay, used + 1, retryDelays.length),
        ),
      );
      _armBackoffTimer();
      _pump();
      return;
    }
    _attempts.remove(id);
    _notBefore.remove(id);
    _update(id, (x) => x.copyWith(status: DownloadStatus.failed, clearInfo: true, error: friendlyError(error, generic: task?.request.platformId == 'generic')));
    _pump();
  }

  static String _wait(Duration d) => d.inSeconds >= 60 && d.inSeconds % 60 == 0 ? '${d.inMinutes} min' : '${d.inSeconds} s';

  /// Wakes the queue when the earliest waiting retry is due.
  void _armBackoffTimer() {
    _backoffTimer?.cancel();
    _backoffTimer = null;
    final now = DateTime.now();
    DateTime? next;
    for (final at in _notBefore.values) {
      if (at.isAfter(now) && (next == null || at.isBefore(next))) next = at;
    }
    if (next == null) return;
    _backoffTimer = Timer(next.difference(now) + const Duration(milliseconds: 50), () {
      _backoffTimer = null;
      _pump();
      _armBackoffTimer();
    });
  }

  /// "Retry automatically" was turned off: a download that is waiting for its next try is
  /// marked failed now (with the usual "Retry" button), instead of trying once more later.
  void _cancelWaitingRetries() {
    _backoffTimer?.cancel();
    _backoffTimer = null;
    final waiting = _notBefore.keys.toList();
    _attempts.clear();
    _notBefore.clear();
    for (final id in waiting) {
      final task = _find(id);
      if (task == null || task.status != DownloadStatus.queued) continue;
      _update(
        id,
        (x) => x.copyWith(
          status: DownloadStatus.failed,
          clearInfo: true,
          error: friendlyError(EngineException(ErrorCode.network, 'connection lost'), generic: task.request.platformId == 'generic'),
        ),
      );
    }
    _pump();
  }

  /// Forget the retry state of a download (done, canceled or restarted by hand).
  void _forgetRetry(String id) {
    _attempts.remove(id);
    _notBefore.remove(id);
  }

  LibraryItem _libraryItem(DownloadTask t, Map<String, dynamic> saved, {int? imageIndex}) {
    final name = (saved['name'] as String?) ?? t.title;
    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : '';
    final r = t.request;
    final label = r.kind == MediaKind.image && r.isThumbnail ? 'Thumbnail' : r.platformName;
    return LibraryItem(
      id: 'lib_${DateTime.now().microsecondsSinceEpoch}',
      title: r.title,
      kind: r.kind,
      meta: ext.isEmpty ? label : '$ext · $label',
      uri: (saved['uri'] as String?) ?? '',
      path: (saved['path'] as String?) ?? '',
      mime: (saved['mime'] as String?) ?? '*/*',
      createdAt: DateTime.now(),
      thumbnailUrl: libraryThumbnailFor(r, imageIndex: imageIndex),
      sizeBytes: (saved['size'] as num?)?.toInt(),
    );
  }

  // ---------- state helpers ----------

  void _update(String id, DownloadTask Function(DownloadTask) change) {
    final list = [...state];
    final i = list.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final old = list[i];
    final next = change(old);
    list[i] = next;
    state = list;
    if (next.status != old.status) _persist();
    _syncService();
  }

  /// Keeps the foreground-service notification in step with the queue.
  void _syncService() {
    final active = state.where((t) => t.status == DownloadStatus.downloading).toList();
    // A Wi-Fi/internet wait is queued, but the process (and its network listener) must
    // stay alive until the link is back, so it keeps the foreground service running too.
    final waiting = state.where((t) =>
        t.status == DownloadStatus.queued &&
        (t.message == 'Waiting for Wi-Fi' || t.message == 'Waiting for internet')).toList();
    if (active.isEmpty && waiting.isEmpty) {
      if (_serviceMaybeRunning) {
        _serviceMaybeRunning = false;
        _lastNotifKey = -1;
        _quiet(_engine.stopService());
      }
      return;
    }
    final pct = active.isEmpty
        ? 0
        : (active.map((t) => t.progress).reduce((a, b) => a + b) / active.length * 100).round();
    final key = active.isEmpty ? 1000000 + waiting.length : active.length * 1000 + pct;
    if (key == _lastNotifKey) return;
    _lastNotifKey = key;
    _serviceMaybeRunning = true;
    _quiet(_engine.updateService(
      count: active.isEmpty ? waiting.length : active.length,
      percent: pct,
      text: active.isEmpty
          ? (waiting.first.message ?? 'Waiting for Wi-Fi')
          : (active.length == 1 ? active.first.title : '${active.length} downloads'),
    ));
  }

  void _quiet(Future<void> f) => unawaited(f.catchError((_) {}));
}

/// An automatic retry that is waiting: it starts at [at]; this is try [attempt] of [total].
class RetryInfo {
  const RetryInfo({required this.at, required this.attempt, required this.total});

  final DateTime at;
  final int attempt;
  final int total;
}

class _PendingCancel {
  _PendingCancel(this.task, this.index, this.timer);
  final DownloadTask task;
  final int index;
  final Timer timer;
}

class _PendingClear {
  _PendingClear(this.tasks, this.indexes, this.timer);
  final List<DownloadTask> tasks;
  final List<int> indexes;
  final Timer timer;
}

final downloadsProvider =
    NotifierProvider<DownloadsNotifier, List<DownloadTask>>(DownloadsNotifier.new);
