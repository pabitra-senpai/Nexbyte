final _urlRe = RegExp(r'https?://[^\s<>"\x27]+', caseSensitive: false);

/// Finds the first http(s) link inside shared text such as
/// "Watch this https://youtu.be/abc !".
String? extractFirstUrl(String text) {
  final m = _urlRe.firstMatch(text);
  if (m == null) return null;
  var u = m.group(0)!;
  while (u.isNotEmpty && '.,;:!?)]}'.contains(u[u.length - 1])) {
    u = u.substring(0, u.length - 1);
  }
  return u;
}

/// Turns pasted/shared text into a Uri, or null if it is not a link.
Uri? parseLink(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  var u = extractFirstUrl(t);
  if (u == null && !t.contains(RegExp(r'\s')) && t.contains('.') && t.contains('/')) {
    u = 'https://$t';
  }
  if (u == null) return null;
  final uri = Uri.tryParse(u);
  if (uri == null || uri.host.isEmpty || !uri.host.contains('.')) return null;
  return uri;
}
