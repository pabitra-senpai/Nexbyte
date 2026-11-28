import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/messenger.dart';
import '../../data/engine/engine_channel.dart';
import '../../data/models/media_models.dart';

/// What the built-in player needs to play one saved file.
class PlayerArgs {
  const PlayerArgs({
    required this.uri,
    required this.mime,
    required this.title,
    required this.kind,
    this.thumbnailUrl,
  });

  final String uri; // content:// URI of the saved file
  final String mime;
  final String title;
  final MediaKind kind;
  final String? thumbnailUrl;

  /// Audio files show the cover instead of a picture.
  bool get isAudio => mime.toLowerCase().startsWith('audio/') || kind == MediaKind.audio;
}

/// True for files the built-in player can play: video and audio. Images and caption
/// files (.srt / .vtt) are opened by another app, as before.
bool isPlayableMedia(String mime) {
  final m = mime.toLowerCase();
  return m.startsWith('video/') || m.startsWith('audio/');
}

/// Opens a saved file. Video and audio play inside the app; everything else is handed to
/// another app. Callers check that the file still exists before they call this.
Future<void> openSavedFile(
  BuildContext context,
  WidgetRef ref, {
  required String uri,
  required String mime,
  required String title,
  required MediaKind kind,
  String? thumbnailUrl,
}) async {
  if (isPlayableMedia(mime)) {
    context.push<void>(
      '/player',
      extra: PlayerArgs(uri: uri, mime: mime, title: title, kind: kind, thumbnailUrl: thumbnailUrl),
    );
    return;
  }
  try {
    await ref.read(engineProvider).openFile(uri, mime);
  } catch (_) {
    showToast('No app can open this file');
  }
}
