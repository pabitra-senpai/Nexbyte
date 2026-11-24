/// Finds the real image type from the first bytes of a file (the "magic bytes").
/// The link's extension and the server's Content-Type can both be wrong or missing.
/// Returns jpg, png, webp, gif, heic or avif, or null when the bytes are not a known image.
String? sniffImageExt(List<int> b) {
  bool at(int i, List<int> sig) {
    if (b.length < i + sig.length) return false;
    for (var k = 0; k < sig.length; k++) {
      if (b[i + k] != sig[k]) return false;
    }
    return true;
  }

  if (at(0, const [0xFF, 0xD8, 0xFF])) return 'jpg';
  if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'png';
  if (at(0, const [0x47, 0x49, 0x46, 0x38])) return 'gif'; // GIF8
  if (at(0, const [0x52, 0x49, 0x46, 0x46]) && at(8, const [0x57, 0x45, 0x42, 0x50])) return 'webp'; // RIFF....WEBP
  if (at(4, const [0x66, 0x74, 0x79, 0x70]) && b.length >= 12) {
    // ISO media box: "ftyp" + brand
    final brand = String.fromCharCodes(b.sublist(8, 12)).toLowerCase();
    if (brand == 'avif' || brand == 'avis') return 'avif';
    if (const {'heic', 'heix', 'hevc', 'hevx', 'mif1', 'msf1'}.contains(brand)) return 'heic';
  }
  return null;
}
