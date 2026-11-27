import 'platform_handler.dart';
import '../models/media_models.dart';

/// Vimeo: public videos, unlisted videos (links with a hash) and player links.
///
/// Password-protected and private videos cannot be read without the owner's permission,
/// so they show a clear message instead.
class VimeoHandler extends PlatformHandler {
  const VimeoHandler();

  @override
  String get id => 'vimeo';

  @override
  String get displayName => 'Vimeo';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'vimeo.com' || h.endsWith('.vimeo.com');
  }

  static final _digits = RegExp(r'^\d+$');

  /// The 10-character code that unlisted videos carry (`vimeo.com/<id>/<hash>`).
  static final _hash = RegExp(r'^[0-9a-f]{10}$');

  static List<String> _segments(Uri u) => u.pathSegments.where((s) => s.isNotEmpty).toList();

  static String? _hashOf(String? s) => s != null && _hash.hasMatch(s) ? s : null;

  /// The video id (and the hash of an unlisted video) of a link, or null.
  /// Understands `vimeo.com/<id>`, `vimeo.com/<id>/<hash>`, `player.vimeo.com/video/<id>?h=<hash>`
  /// and the channel, group, album and showcase forms of a single video.
  static ({String id, String? hash})? videoRef(Uri u) {
    final seg = _segments(u);
    if (seg.isEmpty) return null;
    final queryHash = _hashOf(u.queryParameters['h']);

    if (u.host.toLowerCase() == 'player.vimeo.com') {
      if (seg.length >= 2 && seg[0] == 'video' && _digits.hasMatch(seg[1])) {
        return (id: seg[1], hash: queryHash);
      }
      return null;
    }

    final first = seg[0].toLowerCase();
    if (_digits.hasMatch(first)) {
      return (id: first, hash: seg.length > 1 ? _hashOf(seg[1]) ?? queryHash : queryHash);
    }
    int? at;
    if (first == 'channels' && seg.length >= 3) {
      at = 2;
    } else if (first == 'groups' && seg.length >= 4 && seg[2] == 'videos') {
      at = 3;
    } else if ((first == 'album' || first == 'showcase') && seg.length >= 4 && seg[2] == 'video') {
      at = 3;
    }
    if (at != null && _digits.hasMatch(seg[at])) {
      return (id: seg[at], hash: seg.length > at + 1 ? _hashOf(seg[at + 1]) ?? queryHash : queryHash);
    }
    return null;
  }

  /// Removes tracking and extra path parts, so every video ends up as `https://vimeo.com/<id>`
  /// (`https://vimeo.com/<id>/<hash>` for an unlisted video: without the hash it cannot be read).
  /// Other links (lists, review links) only lose their query.
  @override
  Uri normalize(Uri uri) {
    final ref = videoRef(uri);
    if (ref != null) return Uri.https('vimeo.com', ref.hash == null ? '/${ref.id}' : '/${ref.id}/${ref.hash}');
    return Uri.https(uri.host.toLowerCase(), uri.path);
  }

  /// Pages that are not one video: showcases, albums, channels, groups and a person's own page.
  @override
  bool isPlaylist(Uri u) {
    if (!matches(u) || videoRef(u) != null) return false;
    final seg = _segments(u);
    if (seg.isEmpty) return false;
    final first = seg[0].toLowerCase();
    if (const {'showcase', 'album', 'channels', 'groups'}.contains(first)) return seg.length >= 2;
    if (_digits.hasMatch(first)) return false;
    // vimeo.com/<name> or vimeo.com/<name>/videos
    if (const {'watch', 'search', 'log_in', 'join', 'upload', 'features', 'solutions', 'help', 'ondemand', 'blog'}
        .contains(first)) {
      return false;
    }
    return seg.length == 1 || (seg.length == 2 && seg[1] == 'videos');
  }

  /// A list is read page by page, only ids and titles, like a YouTube playlist.
  @override
  List<String> get playlistInfoArgs => playlistPageArgs(1, kPlaylistLimit);

  @override
  bool get supportsPaging => true;

  @override
  List<String> playlistPageArgs(int start, int end) =>
      ['--flat-playlist', '--playlist-start', '$start', '--playlist-end', '$end'];
}
