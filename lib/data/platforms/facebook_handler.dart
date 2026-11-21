import 'platform_handler.dart';

/// Placeholder. Set `enabled => true` when Facebook support is ready.
class FacebookHandler extends PlatformHandler {
  const FacebookHandler();

  @override
  String get id => 'facebook';

  @override
  String get displayName => 'Facebook';

  @override
  bool get enabled => false;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'facebook.com' || h.endsWith('.facebook.com') || h == 'fb.watch' || h == 'fb.com';
  }
}
