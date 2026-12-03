/// 754 seconds -> "12:34", 3725 seconds -> "1:02:05".
String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
}

/// The time that is left, without a label: 65 -> "1 min", 3725 -> "1 hr 2 min", 42 -> "42 sec".
/// `null` when unknown. The caller adds its own words ("2 min left" in a list row, a "Time left"
/// heading above "2 min" in a card), so a label is never said twice.
String? formatEta(int? seconds) {
  if (seconds == null || seconds <= 0) return null;
  if (seconds < 60) return '$seconds sec';
  final m = seconds ~/ 60;
  if (m < 60) return '$m min';
  final h = m ~/ 60;
  final rest = m % 60;
  return rest == 0 ? '$h hr' : '$h hr $rest min';
}

/// 20 s -> "just now", 5 min -> "5 min ago", 3 h -> "3 h ago", 2 days -> "2 days ago".
String formatAgo(DateTime then, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(then);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return d.inDays == 1 ? '1 day ago' : '${d.inDays} days ago';
}
