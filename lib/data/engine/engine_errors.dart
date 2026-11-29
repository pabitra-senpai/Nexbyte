import 'dart:async';
import 'dart:io';

class EngineException implements Exception {
  EngineException(this.code, this.message);

  /// A stable error code (see [ErrorCode]). The native side classifies yt-dlp and system
  /// failures (ErrorClassifier.kt) and sends the code; the message is only raw detail.
  final String code;
  final String message;

  @override
  String toString() => 'EngineException($code): $message';
}

/// The error codes shared with the native side (ErrorClassifier.kt) and the app itself.
abstract final class ErrorCode {
  static const igPrivate = 'ig_private';
  static const igLogin = 'ig_login';
  static const fbLogin = 'fb_login';
  static const private = 'private';
  static const loginRequired = 'login_required';
  static const password = 'password';
  static const geoBlocked = 'geo_blocked';
  static const unsupported = 'unsupported';
  static const noSpace = 'no_space';
  static const network = 'network';
  static const live = 'live';
  static const timeout = 'timeout';
  static const unavailable = 'unavailable';
  static const storagePermission = 'storage_permission';
  static const http = 'http';
  static const parse = 'parse';
  static const noSubtitles = 'no_subtitles';
  static const unknown = 'unknown';
}

/// code -> message shown to the user. This is the one place to translate.
const Map<String, String> errorMessages = {
  ErrorCode.igPrivate: 'This Instagram post is private',
  ErrorCode.igLogin: 'Instagram needs a login for this link. Try again later or use a public post',
  ErrorCode.fbLogin: 'Facebook needs a login for this video. Use a public video',
  ErrorCode.private: 'Video is private or removed',
  ErrorCode.loginRequired: 'Age-restricted or login required',
  ErrorCode.password: 'This video is protected by a password. Password-protected videos are not supported yet',
  ErrorCode.geoBlocked: 'Not available in your country',
  ErrorCode.unsupported: 'Site not supported yet',
  ErrorCode.noSpace: 'Not enough storage',
  ErrorCode.network: 'No internet connection',
  ErrorCode.live: 'Live streams are not supported yet',
  ErrorCode.timeout: 'Taking too long. Check your connection and try again.',
  ErrorCode.unavailable: 'Download engine is not available on this device',
  ErrorCode.storagePermission: 'Allow storage access to save files, then tap Retry',
  ErrorCode.http: 'The site did not accept the download. Try again later',
  ErrorCode.parse: 'Could not read the details of this link',
  ErrorCode.noSubtitles: 'No subtitles were found for the languages you chose',
  ErrorCode.unknown: 'Something went wrong. Try updating the download engine in Settings.',
};

/// The code of an error. Errors raised by Dart's own network code get a code from their type.
/// Anything unrecognised is [ErrorCode.unknown].
String errorCodeOf(Object error) {
  if (error is EngineException) {
    return errorMessages.containsKey(error.code) ? error.code : ErrorCode.unknown;
  }
  if (error is TimeoutException) return ErrorCode.timeout;
  // Disk full while the app itself writes a file (images): errno 28 = ENOSPC.
  if (error is FileSystemException && error.osError?.errorCode == 28) return ErrorCode.noSpace;
  if (error is SocketException || error is TlsException || error is HttpException) return ErrorCode.network;
  return ErrorCode.unknown;
}

/// Message for a failed yt-dlp update. It says what went wrong and that downloads keep working
/// with the version that is already installed (the fallback), so a failed update is not alarming.
String friendlyEngineUpdateError(Object error) {
  const keepsWorking = 'Downloads still work with the version you have.';
  return switch (errorCodeOf(error)) {
    ErrorCode.network => 'Could not reach the update server. Check your internet connection and try again. $keepsWorking',
    ErrorCode.timeout => 'The update server took too long to answer. Try again in a while. $keepsWorking',
    ErrorCode.noSpace => 'Not enough storage to update the engine. Free some space and try again. $keepsWorking',
    _ => 'The engine update did not work. Try again later. $keepsWorking',
  };
}

/// Said after yt-dlp's own error for a site that has no handler in the app. Works for the user
/// and for us: it is honest that some failures are the site's rules, not a bug.
const String genericSiteNote = 'Some sites need a login or are limited to certain regions, which Nexbyte cannot get '
    'around. Updating the download engine in Settings can also fix sites that changed.';

/// yt-dlp's own words for a failure, cut down to one readable line: the part after "ERROR:",
/// without its "please report this issue" tail. Empty when there is nothing usable.
String engineDetail(String raw) {
  final lines = raw.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  if (lines.isEmpty) return '';
  var line = lines.firstWhere((l) => l.contains('ERROR:'), orElse: () => lines.first);
  final i = line.indexOf('ERROR:');
  if (i >= 0) line = line.substring(i + 'ERROR:'.length);
  line = line
      .replaceFirst(RegExp(r'[;.]?\s*(please report this issue|confirm you are on the latest version).*', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return line.length > 220 ? '${line.substring(0, 220).trimRight()}…' : line;
}

/// Plain-language message for an error, chosen by its code (no text matching).
///
/// [generic] = the link belongs to a site without its own handler. When such a read or download
/// fails in a way the app cannot name (unknown, or "unsupported"), yt-dlp's own error is shown
/// together with [genericSiteNote]. Errors with a clear message of their own (login, region,
/// network...) keep it.
String friendlyError(Object error, {bool generic = false}) {
  final code = errorCodeOf(error);
  if (generic && error is EngineException && (code == ErrorCode.unknown || code == ErrorCode.unsupported)) {
    final detail = engineDetail(error.message);
    return '${detail.isEmpty ? errorMessages[code]! : detail}\n\n$genericSiteNote';
  }
  return errorMessages[code] ?? errorMessages[ErrorCode.unknown]!;
}
