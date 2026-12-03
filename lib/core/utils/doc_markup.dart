/// A very small reader for the text files shown under Settings > About. It understands only what
/// those files use: headings, bullet and numbered lists, paragraphs, dividers, **bold**,
/// `code` and links. Anything else is shown as ordinary text.
library;

enum DocBlockType { heading, bullet, paragraph, divider }

class DocBlock {
  const DocBlock(this.type, [this.text = '', this.level = 0, this.marker = '•']);

  final DocBlockType type;
  final String text;

  /// Heading level (1 = "#").
  final int level;

  /// What stands in front of a list item: a dot, or "1." for a numbered list.
  final String marker;
}

class DocSpan {
  const DocSpan(this.text, {this.bold = false, this.url});

  final String text;
  final bool bold;

  /// Set for a link that can be opened (https only).
  final String? url;
}

final _heading = RegExp(r'^(#{1,6})\s+(.*)$');
final _bullet = RegExp(r'^\s*[-*]\s+(.*)$');
final _numbered = RegExp(r'^\s*(\d+\.)\s+(.*)$');
final _rule = RegExp(r'^\s*(-{3,}|\*{3,})\s*$');
final _comment = RegExp(r'<!--[\s\S]*?-->');
final _spaces = RegExp(r'\s{2,}');

/// Splits [source] into blocks. Lines that were only wrapped in the file are joined again.
/// With [markdown] false (the license texts) "#" has no special meaning, and a line of dashes
/// turns the line above it into a heading.
List<DocBlock> parseDoc(String source, {bool markdown = true}) {
  final out = <DocBlock>[];
  DocBlockType? open;
  var marker = '•';
  final lines = <String>[];

  void close() {
    final type = open;
    if (type != null) {
      out.add(DocBlock(type, lines.join(' ').replaceAll(_spaces, ' '), 0, marker));
    }
    open = null;
    marker = '•';
    lines.clear();
  }

  final text = source.replaceAll('\r', '').replaceAll(_comment, '');
  for (final raw in text.split('\n')) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      close();
      continue;
    }
    if (_rule.hasMatch(line)) {
      if (!markdown && open == DocBlockType.paragraph && lines.length == 1) {
        final title = lines.single;
        open = null;
        lines.clear();
        out.add(DocBlock(DocBlockType.heading, title, 2));
      } else {
        close();
        out.add(const DocBlock(DocBlockType.divider));
      }
      continue;
    }
    final h = markdown ? _heading.firstMatch(line) : null;
    if (h != null) {
      close();
      out.add(DocBlock(DocBlockType.heading, h.group(2)!, h.group(1)!.length));
      continue;
    }
    final b = _bullet.firstMatch(line);
    final n = _numbered.firstMatch(line);
    // In wrapped license text a line can start with a number by chance, so numbers only
    // start a list in markdown.
    if (b != null || (markdown && n != null)) {
      close();
      open = DocBlockType.bullet;
      if (b == null) marker = n!.group(1)!;
      lines.add((b != null ? b.group(1)! : n!.group(2)!).trim());
      continue;
    }
    open ??= DocBlockType.paragraph;
    lines.add(line.trim());
  }
  close();
  return out;
}

final _inline = RegExp(
  r'\*\*(.+?)\*\*' // 1: bold
  r'|`([^`]+)`' // 2: code
  r'|\[([^\]]+)\]\(([^)\s]+)\)' // 3, 4: [label](url)
  r'|<(https://[^>\s]+)>' // 5: <url>
  r'|(https://[^\s<>()]*[^\s<>().,;:])', // 6: bare url
);

/// The pieces of one line of text.
List<DocSpan> parseInline(String text, {bool bold = false}) {
  final out = <DocSpan>[];
  var from = 0;
  for (final m in _inline.allMatches(text)) {
    if (m.start > from) out.add(DocSpan(text.substring(from, m.start), bold: bold));
    if (m.group(1) != null) {
      out.addAll(parseInline(m.group(1)!, bold: true));
    } else if (m.group(2) != null) {
      out.add(DocSpan(m.group(2)!, bold: bold));
    } else if (m.group(3) != null) {
      final url = m.group(4)!;
      // Links inside the repository ("docs/RELEASING.md") are shown as text only.
      out.add(DocSpan(m.group(3)!, bold: bold, url: url.startsWith('https://') ? url : null));
    } else {
      final url = m.group(5) ?? m.group(6)!;
      out.add(DocSpan(url, bold: bold, url: url));
    }
    from = m.end;
  }
  if (from < text.length) out.add(DocSpan(text.substring(from), bold: bold));
  return out;
}
