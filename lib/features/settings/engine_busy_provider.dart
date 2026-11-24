import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True while yt-dlp is being updated. New downloads wait for it (see DownloadsNotifier._pump),
/// because the engine files are replaced during the update.
class EngineBusyNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final engineBusyProvider = NotifierProvider<EngineBusyNotifier, bool>(EngineBusyNotifier.new);
