import '../../core/utils/languages.dart';
import '../models/media_models.dart';
import 'engine_errors.dart';

const _imageExts = ['jpg', 'jpeg', 'png', 'webp'];

String _extOf(String url) {
  final path = url.toLowerCase().split('?').first;
  final dot = path.lastIndexOf('.');
  return dot < 0 ? '' : path.substring(dot + 1);
}

int _w(Map t) => ((t['width'] as num?) ?? 0).toInt();
int _area(Map t) => _w(t) * ((t['height'] as num?) ?? 0).toInt();

/// Builds an [ImageAsset] from a yt-dlp `thumbnails` list (or `thumbnail`).
ImageAsset? thumbnailAsset(Map<String, dynamic> j) {
  var list = (j['thumbnails'] as List?)?.whereType<Map>().where((t) => t['url'] is String).toList() ?? <Map>[];
  final plain = list.where((t) {
    final e = _extOf(t['url'] as String);
    return e == 'jpg' || e == 'jpeg' || e == 'png';
  }).toList();
  if (plain.isNotEmpty) list = plain;

  if (list.isEmpty) {
    final t = j['thumbnail'];
    return t is String && t.isNotEmpty ? ImageAsset(original: t) : null;
  }

  if (list.every((t) => _area(t) == 0)) {
    // yt-dlp lists thumbnails from worst to best when sizes are unknown.
    list = list.reversed.toList();
  } else {
    list.sort((a, b) => _area(b).compareTo(_area(a)));
  }

  String? widest(int max) {
    for (final t in list) {
      final w = _w(t);
      if (w > 0 && w <= max) return t['url'] as String;
    }
    return null;
  }

  return ImageAsset(original: list.first['url'] as String, hd: widest(1280), standard: widest(640));
}

String? _entryImageUrl(Map<String, dynamic> e) {
  final url = e['url'];
  final ext = (e['ext'] as String?)?.toLowerCase() ?? (url is String ? _extOf(url) : '');
  if (url is String && _imageExts.contains(ext)) return url;
  return thumbnailAsset(e)?.original;
}

/// A multi-item post (Instagram carousel): yt-dlp returns `_type: playlist`, but the
/// entries are already fully read items (no `ie_key`, no `_type: url`) instead of links.
bool _isCarouselJson(Map<String, dynamic> j, List<dynamic> entries) {
  if (entries.isEmpty || entries.any((e) => e is! Map)) return false;
  return entries.every((e) {
    final m = e as Map;
    final ieKey = m['ie_key'];
    return m['_type'] != 'url' && (ieKey is! String || ieKey.isEmpty);
  });
}

/// True when a carousel item is a video (it has playable formats).
bool _isVideoItem(Map e) {
  final formats = e['formats'];
  if (formats is List && formats.any((f) => f is Map && f['url'] is String)) return true;
  return false;
}

/// Best direct video link of one carousel item (highest resolution).
String? _bestVideoUrl(Map e) {
  final formats = (e['formats'] as List?)?.whereType<Map>().where((f) => f['url'] is String).toList() ?? <Map>[];
  if (formats.isEmpty) return e['url'] is String ? e['url'] as String : null;
  formats.sort((a, b) => _area(b).compareTo(_area(a)));
  return formats.first['url'] as String;
}

/// yt-dlp marks playlists, channels and search results with `_type: playlist`.
/// A carousel of images (Instagram, Facebook) also uses `entries` but is not a list of videos.
bool _isPlaylistJson(Map<String, dynamic> j, List<dynamic> entries) {
  if (_isCarouselJson(j, entries)) {
    // Photos only -> image carousel. Any video inside -> list of the videos.
    return entries.any((e) => _isVideoItem(e as Map));
  }
  if (j['_type'] == 'playlist') return true;
  if (entries.isEmpty || entries.first is! Map) return false;
  final first = entries.first as Map;
  final ieKey = first['ie_key'];
  return first['_type'] == 'url' || (ieKey is String && ieKey.isNotEmpty);
}

String? _fallbackEntryUrl(Map<String, dynamic> m) {
  final w = m['webpage_url'];
  if (w is String && w.startsWith('http')) return w;
  final u = m['url'];
  if (u is String && u.startsWith('http')) return u;
  return null;
}

/// Bytes of one stream: the size the site reports, else bitrate x length (streams cut into
/// pieces, like Twitch, TikTok or Reddit, report no size at all).
int? _streamBytes(Map f, num? duration) {
  final size = (f['filesize'] as num?) ?? (f['filesize_approx'] as num?);
  if (size != null && size > 0) return size.toInt();
  final kbps = (f['tbr'] as num?) ?? (f['abr'] as num?);
  if (kbps == null || kbps <= 0 || duration == null || duration <= 0) return null;
  return (kbps * 1000 / 8 * duration).round();
}

/// Approximate bytes per height (the video stream plus the audio stream it will be merged with,
/// unless the video already carries its sound) and of the best audio-only stream.
({Map<int, int> video, int? audio}) _streamSizes(List<dynamic> formats, num? duration) {
  final video = <int, int>{};
  final muxed = <int>{}; // heights whose biggest stream has its own sound
  var audio = 0;
  for (final f in formats) {
    if (f is! Map) continue;
    final bytes = _streamBytes(f, duration);
    if (bytes == null) continue;
    final vcodec = f['vcodec'];
    final h = f['height'];
    final hasVideo = vcodec != null && vcodec != 'none';
    if (h is int && h >= 144 && hasVideo) {
      final prev = video[h];
      if (prev == null || bytes > prev) {
        video[h] = bytes;
        final acodec = f['acodec'];
        if (acodec is String && acodec.isNotEmpty && acodec != 'none') {
          muxed.add(h);
        } else {
          muxed.remove(h);
        }
      }
    } else if (!hasVideo) {
      if (bytes > audio) audio = bytes;
    }
  }
  final withAudio = audio <= 0
      ? video
      : {for (final e in video.entries) e.key: muxed.contains(e.key) ? e.value : e.value + audio};
  return (video: withAudio, audio: audio > 0 ? audio : null);
}

bool _hasCaptions(Map<String, dynamic> j) {
  final s = j['subtitles'];
  if (s is Map && s.isNotEmpty) return true;
  final a = j['automatic_captions'];
  return a is Map && a.isNotEmpty;
}

/// Subtitle languages of a link: written subtitles first (all of them), then machine captions.
/// YouTube lists a machine caption for every language it can translate to; only the one in the
/// spoken language ("-orig") is real speech recognition, so only that one is offered.
List<SubtitleLang> parseSubtitleLangs(Map<String, dynamic> j) {
  String nameOf(Object? tracks, String code) {
    if (tracks is List && tracks.isNotEmpty && tracks.first is Map) {
      final n = (tracks.first as Map)['name'];
      if (n is String && n.trim().isNotEmpty) return n.trim().replaceAll(RegExp(r'\s*\((Original|original)\)'), '');
    }
    return languageName(code);
  }

  final manual = <SubtitleLang>[];
  final subs = j['subtitles'];
  if (subs is Map) {
    for (final e in subs.entries) {
      final code = e.key.toString();
      if (code == 'live_chat') continue; // chat replay of a live stream, not subtitles
      manual.add(SubtitleLang(code, nameOf(e.value, code)));
    }
  }
  manual.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  final auto = <SubtitleLang>[];
  final caps = j['automatic_captions'];
  if (caps is Map) {
    final orig = caps.keys.map((k) => k.toString()).where((c) => c.endsWith('-orig')).toList();
    // Other sites list only a few real languages; take those when there is no "-orig".
    final codes = orig.isNotEmpty ? orig : (caps.length <= 5 ? caps.keys.map((k) => k.toString()).toList() : <String>[]);
    for (final code in codes) {
      // A written caption already offers this language. Without this, YouTube's
      // "en-orig" appears next to a manual "en" and "Subtitles only" writes two files.
      final base = code.split('-').first.toLowerCase();
      if (manual.any((m) => m.base == base)) continue;
      auto.add(SubtitleLang(code, nameOf(caps[code], code), auto: true));
    }
    auto.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
  return [...manual, ...auto];
}

/// Converts yt-dlp JSON into the app's [MediaInfo].
MediaInfo parseMediaInfo(
  Map<String, dynamic> j, {
  required String sourceUrl,
  required String platformId,
  required String platformName,
  String? Function(Map<String, dynamic>)? entryUrl,
  String? Function(Map<String, dynamic>)? entryThumb,
}) {
  if (j['is_live'] == true) {
    throw EngineException('live', 'Live streams are not supported yet');
  }

  final formats = (j['formats'] as List?) ?? const [];
  final heights = <int>{};
  for (final f in formats) {
    if (f is! Map) continue;
    final vcodec = f['vcodec'];
    final h = f['height'];
    if (h is int && h >= 144 && vcodec != null && vcodec != 'none') heights.add(h);
  }
  final sortedHeights = heights.toList()..sort((a, b) => b.compareTo(a));

  final entries = (j['entries'] as List?) ?? const [];
  var images = <ImageAsset>[];
  var playlist = <PlaylistEntry>[];

  if (_isPlaylistJson(j, entries)) {
    // A list of videos: never show it as an image carousel.
    final carousel = _isCarouselJson(j, entries);
    var n = 0;
    for (final e in entries) {
      if (e is! Map) continue;
      final m = Map<String, dynamic>.from(e);
      if (carousel && !_isVideoItem(m)) continue; // photos of a mixed post are skipped
      final url = carousel ? _bestVideoUrl(m) : (entryUrl?.call(m) ?? _fallbackEntryUrl(m));
      if (url == null || url.isEmpty) continue;
      n++;
      final rawTitle = (m['title'] as String?)?.trim();
      playlist.add(PlaylistEntry(
        title: carousel
            ? '${((j['title'] as String?)?.trim().isNotEmpty ?? false) ? (j['title'] as String).trim() : 'Post'} · $n'
            : ((rawTitle == null || rawTitle.isEmpty) ? 'Untitled' : rawTitle),
        url: url,
        thumbnailUrl: thumbnailAsset(m)?.original ?? entryThumb?.call(m),
        duration: m['duration'] is num ? Duration(seconds: (m['duration'] as num).toInt()) : null,
      ));
    }
  } else if (entries.isNotEmpty) {
    for (final e in entries) {
      if (e is! Map) continue;
      final u = _entryImageUrl(Map<String, dynamic>.from(e));
      if (u != null) images.add(ImageAsset(original: u));
    }
  } else {
    final single = thumbnailAsset(j);
    if (single != null) images = [single];
  }

  final durationSec = j['duration'];
  final sizes = _streamSizes(formats, durationSec is num ? durationSec : null);
  final hasVideo = sortedHeights.isNotEmpty || durationSec is num;
  final thumb = (j['thumbnail'] as String?) ??
      (playlist.isNotEmpty ? playlist.first.thumbnailUrl : null) ??
      (images.isNotEmpty ? images.first.preview : null);

  return MediaInfo(
    id: (j['id'] ?? '').toString(),
    sourceUrl: sourceUrl,
    platformId: platformId,
    platformName: platformName,
    title: ((j['title'] as String?)?.trim().isNotEmpty ?? false) ? (j['title'] as String).trim() : 'Untitled',
    author: ((j['uploader'] ?? j['channel'] ?? j['uploader_id'] ?? '') as Object).toString(),
    duration: durationSec is num && hasVideo ? Duration(seconds: durationSec.toInt()) : null,
    thumbnailUrl: thumb,
    videoHeights: sortedHeights,
    images: images,
    playlist: playlist,
    videoSizes: sizes.video,
    audioBytes: sizes.audio,
    hasSubtitles: _hasCaptions(j),
    subtitleLangs: parseSubtitleLangs(j),
  );
}

/// The --sub-langs value. Requests saved before the language chooser existed have no languages;
/// they use the languages from Settings ([defaults], matched with a wildcard like the old
/// "en.*,bn.*"), or English and Bengali when none are set.
String _subLangArg(DownloadRequest r, List<String> defaults) {
  if (r.subtitleLangs.isNotEmpty) return r.subtitleLangs.join(',');
  final langs = defaults.isEmpty ? const ['en', 'bn'] : defaults;
  return langs.map((l) => '$l.*').join(',');
}

/// yt-dlp arguments for a download request (video / audio only; images use HTTP).
/// [defaultSubLangs] = the subtitle languages from Settings, used only by requests that carry none.
List<String> buildYtDlpArgs(DownloadRequest r, {List<String> defaultSubLangs = const ['en', 'bn']}) {
  final args = <String>['--newline', '--no-warnings', ...r.extraArgs];
  switch (r.kind) {
    case MediaKind.video:
      final h = r.height;
      final selector = h == null
          ? 'bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b'
          : 'bv*[height<=$h][ext=mp4]+ba[ext=m4a]/b[height<=$h][ext=mp4]/bv*[height<=$h]+ba/b[height<=$h]';
      if (r.subtitlesOnly) {
        // No video at all: just the caption files, converted to .srt. A language the link does
        // not have is skipped by yt-dlp (the native side reports "no subtitles" if none is left).
        args.addAll(['--skip-download', '--write-subs', '--write-auto-subs', '--sub-langs', _subLangArg(r, defaultSubLangs), '--convert-subs', 'srt']);
        break;
      }
      args.addAll(['-f', selector, '--merge-output-format', 'mp4']);
      if (r.subtitles) {
        // Embedded into the file, so the captions travel with the video. A language that is not
        // available is skipped: the video is still saved, just without that caption.
        args.addAll(['--write-subs', '--write-auto-subs', '--sub-langs', _subLangArg(r, defaultSubLangs), '--embed-subs']);
      }
    case MediaKind.audio:
      if (r.audioFormat == 'mp3') {
        args.addAll(['-f', 'bestaudio/best', '-x', '--audio-format', 'mp3', '--audio-quality', r.audioQuality ?? '192K']);
      } else {
        args.addAll(['-f', 'bestaudio[ext=m4a]/bestaudio', '-x', '--audio-format', 'm4a']);
      }
    case MediaKind.image:
      break;
  }
  return args;
}
