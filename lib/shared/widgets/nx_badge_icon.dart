import 'package:material_ui/material_ui.dart';

/// Simple brand badges (brand colour + one glyph) for sites that are not live yet.
/// Returns null for an unknown id so the caller can use its own fallback.
Widget? nxBadgeIcon(String id, {String label = '', double size = 22}) {
  final b = _badges[id];
  if (b == null) return null;
  return Semantics(
    image: true,
    label: label,
    child: ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: b.bg, borderRadius: BorderRadius.circular(size * 0.28)),
        child: Text(
          b.glyph,
          style: TextStyle(fontSize: size * 0.62, fontWeight: FontWeight.w800, color: b.fg, height: 1),
        ),
      ),
    ),
  );
}

const Map<String, ({Color bg, Color fg, String glyph})> _badges = {
  'tiktok': (bg: Color(0xFF25F4EE), fg: Color(0xFF000000), glyph: 'T'),
  'x': (bg: Color(0xFFFFFFFF), fg: Color(0xFF000000), glyph: 'X'),
  'reddit': (bg: Color(0xFFFF4500), fg: Color(0xFFFFFFFF), glyph: 'R'),
  'pinterest': (bg: Color(0xFFE60023), fg: Color(0xFFFFFFFF), glyph: 'P'),
  'vimeo': (bg: Color(0xFF1AB7EA), fg: Color(0xFFFFFFFF), glyph: 'V'),
  'dailymotion': (bg: Color(0xFF0066DC), fg: Color(0xFFFFFFFF), glyph: 'd'),
  'twitch': (bg: Color(0xFF9146FF), fg: Color(0xFFFFFFFF), glyph: 'T'),
  'soundcloud': (bg: Color(0xFFFF5500), fg: Color(0xFFFFFFFF), glyph: 'S'),
  'threads': (bg: Color(0xFFFFFFFF), fg: Color(0xFF000000), glyph: '@'),
  'snapchat': (bg: Color(0xFFFFFC00), fg: Color(0xFF000000), glyph: 'S'),
  'linkedin': (bg: Color(0xFF0A66C2), fg: Color(0xFFFFFFFF), glyph: 'in'),
  'bilibili': (bg: Color(0xFF00A1D6), fg: Color(0xFFFFFFFF), glyph: 'B'),
};
