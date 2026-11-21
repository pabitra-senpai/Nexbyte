import 'platform_handler.dart';

/// Placeholder. Set `enabled => true` when Instagram support is ready
/// (private posts may need cookie import first).
class InstagramHandler extends PlatformHandler {
  const InstagramHandler();

  @override
  String get id => 'instagram';

  @override
  String get displayName => 'Instagram';

  @override
  bool get enabled => false;

  @override
  bool matches(Uri uri) {
    final h = uri.host.toLowerCase();
    return h == 'instagram.com' || h.endsWith('.instagram.com') || h == 'instagr.am';
  }
}
