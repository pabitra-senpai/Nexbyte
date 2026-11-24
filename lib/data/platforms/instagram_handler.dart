import 'platform_handler.dart';

/// Instagram: reels, video posts, photo posts, carousels and IGTV.
///
/// Public posts work without a login. Private accounts, stories and profile
/// pages need a logged-in session, so they show a clear message instead.
class InstagramHandler extends PlatformHandler {
  const InstagramHandler();

  @override
  String get id => 'instagram';

  @override
  String get displayName => 'Instagram';

  @override
  bool get enabled => true;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'instagram.com' || h.endsWith('.instagram.com') || h == 'instagr.am';
  }

  /// Instagram's CDN wants to see the site as the referrer.
  /// `--ignore-no-formats-error` lets photo-only posts through: they have no video,
  /// and without this flag yt-dlp stops with "No video formats found".
  @override
  List<String> get infoArgs => const [
        '--add-header',
        'Referer:https://www.instagram.com/',
        '--ignore-no-formats-error',
      ];

  @override
  List<String> get downloadArgs => const ['--add-header', 'Referer:https://www.instagram.com/'];

  /// Photos are fetched by the app itself (not yt-dlp), so they need the same Referer
  /// and a browser-like User-Agent. Without them the CDN can answer 403.
  @override
  Map<String, String> get requestHeaders => const {'Referer': 'https://www.instagram.com/'};

  @override
  String? get userAgent =>
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  /// `reel`, `reels`, `p`, `tv` links carry the post id as the next segment.
  /// Also handles `/<username>/reel/<id>/` links shared from the app.
  static ({String kind, String id})? _post(Uri u) {
    final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
    for (var i = 0; i < seg.length - 1; i++) {
      final s = seg[i].toLowerCase();
      if (const {'p', 'reel', 'reels', 'tv'}.contains(s)) {
        final id = seg[i + 1];
        if (id.isEmpty || id == 'audio') return null;
        return (kind: s == 'reels' ? 'reel' : s, id: id);
      }
    }
    return null;
  }

  /// Removes tracking (`igsh`, `utm_*`, `img_index`), the username part and
  /// short hosts, so every link ends up as `https://www.instagram.com/<kind>/<id>/`.
  @override
  Uri normalize(Uri uri) {
    final p = _post(uri);
    if (p == null) return uri.replace(query: '', fragment: '');
    return Uri.https('www.instagram.com', '/${p.kind}/${p.id}/');
  }
}
