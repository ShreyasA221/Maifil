/// Spelling-tolerant comparison of Hindi and Marathi titles written in
/// English letters. Plain Dart: used by both the matcher and search.
library;

final _separators = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _repeats = RegExp(r'(.)\1+', unicode: true);

// Order matters: each rule sees the result of the one before it.
const _vowels = [
  ('aa', 'a'),
  ('ee', 'i'),
  ('oo', 'u'),
  ('ei', 'e'),
  ('ey', 'e'),
  ('ai', 'e'),
  ('ay', 'e'),
  ('y', 'i'),
];

String _normaliseWord(String word) {
  if (word.startsWith('ham')) word = 'hum${word.substring(3)}';
  for (final (from, to) in _vowels) {
    word = word.replaceAll(from, to);
  }
  word = word[0] + word.substring(1).replaceAll('h', '');
  word = word.replaceAll('w', 'v').replaceAll('z', 'j').replaceAll('f', 'p');
  return word.replaceAllMapped(_repeats, (m) => m[1]!);
}

/// Splits [text] into lowercase words without changing their spelling.
List<String> plainWords(String text) => [
  for (final w in text.toLowerCase().split(_separators))
    if (w.isNotEmpty) w,
];

List<String> normaliseWords(String text) => [
  for (final w in plainWords(text)) _normaliseWord(w),
];

/// Two titles are the same when their normalised forms are equal.
String normalise(String text) => normaliseWords(text).join(' ');

/// Edit distance between [a] and [b], or `null` once it exceeds [max].
int? editDistanceWithin(String a, String b, int max) {
  if ((a.length - b.length).abs() > max) return null;
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, i);
    var best = i;
    for (var j = 1; j <= b.length; j++) {
      final same = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1);
      var d = previous[j - 1] + (same ? 0 : 1);
      if (previous[j] + 1 < d) d = previous[j] + 1;
      if (current[j - 1] + 1 < d) d = current[j - 1] + 1;
      current[j] = d;
      if (d < best) best = d;
    }
    if (best > max) return null;
    previous = current;
  }
  return previous.last <= max ? previous.last : null;
}
