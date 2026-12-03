import 'package:flutter/services.dart';

import '../../core/app_log.dart';
import '../../core/messenger.dart';
import '../../core/router.dart';
import '../../data/platforms/platform_registry.dart';
import '../onboarding/welcome_screen.dart';
import 'home_prefill.dart';

/// Receives links shared from other apps (Android Share sheet -> Nexbyte).
/// Kotlin side: MainActivity.kt, channel "nexbyte/share".
class ShareIntake {
  static const _channel = MethodChannel('nexbyte/share');
  static String? _pending;
  static bool _started = false;

  static Future<void> init() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onShared') handle(call.arguments as String?);
    });
    firstRunAccepted.addListener(() {
      final p = _pending;
      if (firstRunAccepted.value && p != null) {
        _pending = null;
        handle(p);
      }
    });
    try {
      handle(await _channel.invokeMethod<String>('getInitialText'));
    } on MissingPluginException {
      // Not running on Android (tests / desktop): there is no shared text to read.
    } catch (e) {
      // A real channel error: the app goes on, but it is written to the error log.
      AppLog.add('share', 'Could not read the shared text: $e');
    }
  }

  static void handle(String? text) {
    if (text == null || text.trim().isEmpty) return;
    if (!firstRunAccepted.value) {
      _pending = text; // show the welcome notice first
      return;
    }
    final result = resolveLink(text);
    if (result.isOk) {
      appRouter.push('/format', extra: result.uri.toString());
    } else {
      // Home's link field gets what was shared, so it can be fixed or checked, then the reason is shown.
      homePrefill.value = text.trim();
      appRouter.go('/');
      showToast(result.message ?? 'Unsupported link');
    }
  }
}
