class EngineException implements Exception {
  EngineException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'EngineException($code): $message';
}

/// Turns raw yt-dlp / system errors into plain-language messages.
String friendlyError(Object error) {
  final raw = (error is EngineException ? error.message : error.toString()).toLowerCase();
  bool has(List<String> keys) => keys.any(raw.contains);

  if (error is EngineException && error.code == 'timeout') {
    return 'Taking too long. Check your connection and try again.';
  }

  if ((error is EngineException && error.code == 'storage_permission') || has(['storage permission'])) {
    return 'Allow storage access to save files, then tap Retry';
  }

  if (has(['instagram']) && has(['private', 'only available for registered users', 'follow this account'])) {
    return 'This Instagram post is private';
  }
  if (has(['instagram']) && has(['rate-limit', 'rate limit', 'too many requests', '429', 'login required', 'restricted video', 'locked behind the login'])) {
    return 'Instagram needs a login for this link. Try again later or use a public post';
  }
  if (has(['private video', 'video is private', 'video unavailable', 'has been removed', 'this video is not available', 'does not exist'])) {
    return 'Video is private or removed';
  }
  if (has(['sign in', 'log in', 'login required', 'age-restricted', 'confirm your age', 'cookies'])) {
    return 'Age-restricted or login required';
  }
  if (has(['not available in your country', 'blocked it in your country', 'geo restrict', 'geo-restrict'])) {
    return 'Not available in your country';
  }
  if (has(['unsupported url'])) return 'Site not supported yet';
  if (has(['no space', 'enospc'])) return 'Not enough storage';
  if (has(['unable to resolve host', 'unknownhost', 'network is unreachable', 'timed out', 'connection reset', 'failed to connect', 'socketexception'])) {
    return 'No internet connection';
  }
  if (has(['live stream', 'is_live', 'livestream'])) return 'Live streams are not supported yet';
  if (error is EngineException && error.code == 'unavailable') {
    return 'Download engine is not available on this device';
  }
  return 'Something went wrong. Try updating the download engine in Settings.';
}
