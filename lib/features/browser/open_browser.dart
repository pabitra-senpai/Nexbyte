import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/messenger.dart';
import '../../data/platforms/platform_registry.dart';
import '../settings/cookies_provider.dart';

/// Opens the in-app browser (any site) and acts on its answer: a page the person chose to download
/// goes to the fetch screen like a pasted link, and the shield button opens the Logins screen.
/// [url] null = the browser's start page. Pass [openLogins] false from the Logins screen itself.
Future<void> openBrowserAndFetch(
  BuildContext context,
  WidgetRef ref, {
  String? url,
  bool openLogins = true,
}) async {
  final r = await ref.read(cookiesProvider.notifier).openBrowser(url: url);
  if (r == null || !context.mounted) return;
  if (r.openLogins) {
    if (openLogins) context.push('/logins');
    return;
  }
  final page = r.url;
  if (page == null) return;
  final link = resolveLink(page);
  if (link.isOk) {
    context.push('/format', extra: link.uri.toString());
  } else {
    showToast(link.message ?? 'This site is not supported yet');
  }
}
