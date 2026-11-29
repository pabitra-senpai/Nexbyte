import '../../core/utils/url_utils.dart';
import 'bilibili_handler.dart';
import 'facebook_handler.dart';
import 'dailymotion_handler.dart';
import 'generic_handler.dart';
import 'instagram_handler.dart';
import 'linkedin_handler.dart';
import 'pinterest_handler.dart';
import 'platform_handler.dart';
import 'reddit_handler.dart';
import 'snapchat_handler.dart';
import 'soundcloud_handler.dart';
import 'threads_handler.dart';
import 'tiktok_handler.dart';
import 'twitch_handler.dart';
import 'upcoming_handlers.dart';
import 'vimeo_handler.dart';
import 'x_handler.dart';
import 'youtube_handler.dart';

class PlatformRegistry {
  const PlatformRegistry(this.handlers);

  /// Every handler in matching order. The generic fallback is the last one.
  final List<PlatformHandler> handlers;

  /// The curated sites shown on the Home screen (everything except the generic fallback).
  List<PlatformHandler> get listed => [for (final h in handlers) if (!h.isGeneric) h];

  PlatformHandler? find(Uri uri) {
    for (final h in handlers) {
      if (h.matches(uri)) return h;
    }
    return null;
  }
}

/// Add new sites here (one line each). The order matters: the first handler that matches wins,
/// so the generic fallback (any http/https link) must stay last.
const platformRegistry = PlatformRegistry([
  YoutubeHandler(),
  InstagramHandler(),
  FacebookHandler(),
  PinterestHandler(),
  VimeoHandler(),
  DailymotionHandler(),
  SoundcloudHandler(),
  TiktokHandler(),
  RedditHandler(),
  TwitchHandler(),
  BilibiliHandler(),
  XHandler(),
  ThreadsHandler(),
  SnapchatHandler(),
  LinkedinHandler(),
  ...upcomingHandlers,
  GenericHandler(),
]);

enum LinkStatus { empty, invalid, unsupported, soon, ok }

class LinkResult {
  const LinkResult(this.status, {this.handler, this.uri});

  final LinkStatus status;
  final PlatformHandler? handler;
  final Uri? uri; // normalized, only when status == ok

  bool get isOk => status == LinkStatus.ok;

  String? get message => switch (status) {
        LinkStatus.empty => null,
        LinkStatus.invalid => "That doesn't look like a link",
        LinkStatus.unsupported => 'Site not supported yet',
        LinkStatus.soon => '${handler?.displayName ?? 'This site'} support is coming soon',
        LinkStatus.ok => null,
      };
}

/// Turns pasted or shared text into a usable, normalized link.
LinkResult resolveLink(String text) {
  if (text.trim().isEmpty) return const LinkResult(LinkStatus.empty);
  final uri = parseLink(text);
  if (uri == null) return const LinkResult(LinkStatus.invalid);
  final handler = platformRegistry.find(uri);
  if (handler == null) return const LinkResult(LinkStatus.unsupported);
  if (!handler.enabled) return LinkResult(LinkStatus.soon, handler: handler);
  return LinkResult(LinkStatus.ok, handler: handler, uri: handler.normalize(uri));
}
