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

/// Empty: every site is live now. Add an entry here to show a new site as "Soon".
const List<UpcomingHandler> upcomingHandlers = [];
