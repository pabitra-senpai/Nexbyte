List<int>? _parse(String v) {
  final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)').firstMatch(v.trim());
  if (m == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
}

/// Negative if the first version is older, zero if equal or unknown,
/// positive if the first version is newer.
int compareVersions(String a, String b) {
  final x = _parse(a);
  final y = _parse(b);
  if (x == null || y == null) return 0;
  for (var i = 0; i < 3; i++) {
    final c = x[i].compareTo(y[i]);
    if (c != 0) return c;
  }
  return 0;
}

bool isNewerVersion(String candidate, String current) => compareVersions(candidate, current) > 0;
