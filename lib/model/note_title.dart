// Spec `note.title`.

bool _isTrim(int c) =>
    (c >= 0x09 && c <= 0x0D) ||
    c == 0x20 ||
    c == 0xA0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200A) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0x3000 ||
    c == 0xFEFF;

const maxTitleLength = 100;

/// The normalized title, or null when it is longer than 100 code points.
/// An empty title becomes `$fallback n` (a canvas passes [canvasDefaultName]).
String? normalizeTitle(
  String title,
  Iterable<String> existingTitles, {
  String fallback = '이름 없는 노트',
}) {
  final r = title.runes.toList();
  var a = 0, b = r.length;
  while (a < b && _isTrim(r[a])) {
    a++;
  }
  while (b > a && _isTrim(r[b - 1])) {
    b--;
  }
  if (b - a > maxTitleLength) return null;
  if (b > a) return String.fromCharCodes(r.sublist(a, b));
  final taken = existingTitles.toSet();
  var n = 1;
  while (taken.contains('$fallback $n')) {
    n++;
  }
  return '$fallback $n';
}

/// The title trim set as a public test, for rules that trim other names.
bool isTitleTrim(int codePoint) => _isTrim(codePoint);

/// Spec `canvas.newName`: the default title base of a canvas.
const canvasDefaultName = '이름 없는 캔버스';
