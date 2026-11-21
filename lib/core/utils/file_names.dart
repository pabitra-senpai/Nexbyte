/// Makes a title safe to use as a file name.
String safeFileName(String input, {int max = 80}) {
  var s = input
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.isEmpty) s = 'nexbyte';
  if (s.length > max) s = s.substring(0, max).trim();
  return s;
}
