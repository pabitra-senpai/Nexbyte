import 'platform_handler.dart';

/// A site that is shown as "Soon" on the Home screen. Nothing is downloaded yet.
/// To turn one on: write its own `<site>_handler.dart` (like YouTube / Instagram),
/// swap it into the list in `platform_registry.dart` and remove it from here.
class UpcomingHandler extends PlatformHandler {
  const UpcomingHandler({required this.id, required this.displayName, required this.hosts});

  @override
  final String id;

  @override
  final String displayName;

  final List<String> hosts;

  @override
  bool get enabled => false;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return hosts.any((x) => h == x || h.endsWith('.$x'));
  }
}

const List<UpcomingHandler> upcomingHandlers = [
  UpcomingHandler(id: 'tiktok', displayName: 'TikTok', hosts: ['tiktok.com']),
  UpcomingHandler(id: 'x', displayName: 'X (Twitter)', hosts: ['x.com', 'twitter.com', 't.co']),
  UpcomingHandler(id: 'reddit', displayName: 'Reddit', hosts: ['reddit.com', 'redd.it']),
  UpcomingHandler(id: 'pinterest', displayName: 'Pinterest', hosts: ['pinterest.com', 'pin.it']),
  UpcomingHandler(id: 'vimeo', displayName: 'Vimeo', hosts: ['vimeo.com']),
  UpcomingHandler(id: 'dailymotion', displayName: 'Dailymotion', hosts: ['dailymotion.com', 'dai.ly']),
  UpcomingHandler(id: 'twitch', displayName: 'Twitch', hosts: ['twitch.tv']),
  UpcomingHandler(id: 'soundcloud', displayName: 'SoundCloud', hosts: ['soundcloud.com']),
  UpcomingHandler(id: 'threads', displayName: 'Threads', hosts: ['threads.net', 'threads.com']),
  UpcomingHandler(id: 'snapchat', displayName: 'Snapchat', hosts: ['snapchat.com']),
  UpcomingHandler(id: 'linkedin', displayName: 'LinkedIn', hosts: ['linkedin.com', 'lnkd.in']),
  UpcomingHandler(id: 'bilibili', displayName: 'Bilibili', hosts: ['bilibili.com', 'b23.tv']),
];
