/// Languages offered as the default subtitle languages in Settings: (yt-dlp code, name).
/// Subtitles of a link use the codes the site reports (for example "en", "en-US", "pt-BR"),
/// so a default matches by the part before the dash.
const List<(String, String)> kSubtitleLanguages = [
  ('en', 'English'),
  ('bn', 'Bengali'),
  ('hi', 'Hindi'),
  ('ur', 'Urdu'),
  ('ar', 'Arabic'),
  ('es', 'Spanish'),
  ('fr', 'French'),
  ('de', 'German'),
  ('pt', 'Portuguese'),
  ('ru', 'Russian'),
  ('tr', 'Turkish'),
  ('id', 'Indonesian'),
  ('ja', 'Japanese'),
  ('ko', 'Korean'),
  ('zh', 'Chinese'),
  ('it', 'Italian'),
  ('th', 'Thai'),
  ('vi', 'Vietnamese'),
];

/// English name of a language code, or the code itself when it is not in the list.
String languageName(String code) {
  final base = code.split('-').first.toLowerCase();
  for (final l in kSubtitleLanguages) {
    if (l.$1 == base) return l.$2;
  }
  return code;
}
