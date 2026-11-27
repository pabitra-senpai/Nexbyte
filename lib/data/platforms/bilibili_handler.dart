import '../engine/engine_channel.dart';
import '../engine/engine_errors.dart';
import '../models/media_models.dart';
import 'platform_handler.dart';
import 'redirect_resolver.dart';

/// Bilibili: videos (`BV...` and `av...` links, with `?p=` for one part of a series), `b23.tv`
/// short links, bangumi episodes, a person's videos, collections and lists, and the international
/// site `bilibili.tv`.
///
/// Without a login Bilibili only gives the lower qualities, and some videos are limited to
/// mainland China: those show the usual "not available in your country" message.
class BilibiliHandler extends PlatformHandler {
  const BilibiliHandler();

  @override
  String get id => 'bilibili';

  @override
  String get displayName => 'Bilibili';

  @override
  bool get enabled => true;

  static bool _isBiliHost(String h) =>
      h == 'bilibili.com' || h.endsWith('.bilibili.com') || h == 'bilibili.tv' || h.endsWith('.bilibili.tv');

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'b23.tv' || _isBiliHost(h);
  }

  static bool _isShort(Uri u) => u.host.toLowerCase() == 'b23.tv';

  static bool _isIntl(Uri u) {
    final h = u.host.toLowerCase();
    return h == 'bilibili.tv' || h.endsWith('.bilibili.tv');
  }

  static final _digits = RegExp(r'^\d+$');

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  /// Moves `m.` links to `www.` and removes tracking (`spm_id_from`, `vd_source`, `share_source`, ...).
  /// Only the numbers that change what is opened stay: `p` (part of a series), `sid` (collection)
  /// and `fid` (favourites list). Short links keep their host; they are resolved in [fetchInfo].
  @override
  Uri normalize(Uri uri) {
    final host = uri.host.toLowerCase();
    final seg = _segments(uri);
    final path = seg.isEmpty ? '' : '/${seg.join('/')}';
    if (_isShort(uri)) return Uri.https(host, path);
    if (_isIntl(uri)) return Uri.https('www.bilibili.tv', path);
    final keep = <String, String>{
      for (final k in const ['p', 'sid', 'fid'])
        if (_digits.hasMatch(uri.queryParameters[k] ?? '')) k: uri.queryParameters[k]!,
    };
    final h = (host == 'space.bilibili.com' || host == 'live.bilibili.com') ? host : 'www.bilibili.com';
    return Uri.https(h, path, keep.isEmpty ? null : keep);
  }

  /// A person's page, one of their collections, or a favourites / watch-later list.
  /// A series of parts opens as a list by itself, without being listed here.
  @override
  bool isPlaylist(Uri u) {
    if (!matches(u) || _isShort(u) || _isIntl(u)) return false;
    final seg = _segments(u);
    if (seg.isEmpty) return false;
    if (u.host.toLowerCase() == 'space.bilibili.com') return true;
    final first = seg.first.toLowerCase();
    return first == 'medialist' || first == 'list';
  }

  @override
  List<String> get playlistInfoArgs => playlistPageArgs(1, kPlaylistLimit);

  @override
  bool get supportsPaging => true;

  @override
  List<String> playlistPageArgs(int start, int end) =>
      ['--flat-playlist', '--playlist-start', '$start', '--playlist-end', '$end'];

  /// The cover pictures come from Bilibili's own servers.
  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.bilibili.com/'};

  // ------------------------------------------------------------------ short links

  /// Follows a `b23.tv` link to the real page. null = could not resolve.
  /// A static field so tests can replace it (no network in tests).
  static Future<Uri?> Function(Uri) resolver = _resolveShort;

  static Future<Uri?> _resolveShort(Uri u) => followRedirects(
        u,
        isDone: (next) => _isBiliHost(next.host.toLowerCase()),
      );

  @override
  Future<MediaInfo> fetchInfo(Uri uri, EngineChannel engine) async {
    if (!_isShort(uri)) return super.fetchInfo(uri, engine);
    var target = uri;
    try {
      final r = await resolver(uri);
      if (r != null && _isBiliHost(r.host.toLowerCase())) target = normalize(r);
    } catch (_) {
      target = uri; // fall back to the short link itself
    }
    try {
      return await super.fetchInfo(target, engine);
    } on EngineException catch (e) {
      // The resolved link failed: the short link is the last resort.
      if (target != uri && e.code != ErrorCode.network && e.code != ErrorCode.timeout) {
        try {
          return await super.fetchInfo(uri, engine);
        } on EngineException catch (e2) {
          throw _readable(e2);
        }
      }
      throw _readable(e);
    }
  }

  /// An unresolved short link would otherwise say "Site not supported yet", which is wrong.
  static EngineException _readable(EngineException e) =>
      e.code == ErrorCode.unsupported ? EngineException(ErrorCode.parse, e.message) : e;
}
