import 'dart:math';

import 'stations.dart';

typedef Found = ({
  List<Station> stations,
  List<Station> films,
  List<Song> songs,
});

/// Finds stations, films and songs by the start of any word, in any order.
/// Spelling is loose, as Hindi names have no single English one: "pyaar" finds
/// "Pyar" and "jindagi" finds "Zindagi".
class Search {
  Search(List<Station> stations, List<Station> movies)
    : _stations = [for (final s in stations) (s, _Text(s.name))],
      _films = [for (final m in movies) (m, _Text(m.name))],
      _songs =
          [
            for (final s in {for (final s in stations) ...s.songs})
              (s, _Text(s.title, [?s.film, ...s.singers].join(' '))),
          ]..sort(
            (a, b) =>
                a.$1.title.toLowerCase().compareTo(b.$1.title.toLowerCase()),
          );

  final List<(Station, _Text)> _stations;
  final List<(Station, _Text)> _films;
  final List<(Song, _Text)> _songs;

  Found find(String typed) {
    // Wrong letters are allowed only when nothing fits as typed.
    for (final loose in [false, true]) {
      final query = _Query(typed, loose);
      if (query.words.isEmpty) break;
      final found = (
        stations: _best(_stations, query),
        films: _best(_films, query),
        songs: _best(_songs, query),
      );
      if (found.stations.isNotEmpty ||
          found.films.isNotEmpty ||
          found.songs.isNotEmpty) {
        return found;
      }
    }
    return (stations: const [], films: const [], songs: const []);
  }

  /// Names that start with the query, then other names, then film or singer.
  static List<T> _best<T>(List<(T, _Text)> all, _Query query) {
    final ranks = <List<T>>[[], [], []];
    for (final (item, text) in all) {
      final rank = text.rank(query);
      if (rank != null) ranks[rank].add(item);
    }
    return [for (final r in ranks) ...r];
  }
}

class _Query {
  _Query(String typed, this.loose) : words = _words(typed);

  /// Whether a letter or two may be wrong.
  final bool loose;
  final List<String> words;
  late final String joined = words.join();
  final _fits = <(String, String), bool>{};

  /// Whether [word], one of [words], is the start of [whole].
  bool fits(String word, String whole) =>
      whole.startsWith(word) ||
      loose && (_fits[(word, whole)] ??= _nearly(word, whole));
}

class _Text {
  _Text(String name, [String about = ''])
    : _joined = _words(name).join(),
      _name = _allWords(name),
      _about = _allWords(about);

  final String _joined;
  final List<String> _name;
  final List<String> _about;

  /// "R.D. Burman" is found by "rd" and by "r d".
  static List<String> _allWords(String text) =>
      {..._words(text), ..._words(text.replaceAll('.', ' '))}.toList();

  int? rank(_Query query) {
    if (_joined.startsWith(query.joined)) return 0;
    bool inName(String w) => _name.any((n) => query.fits(w, n));
    if (query.words.every(inName)) return 1;
    // "tum hi" and "tumhi" are written both ways.
    if (query.joined.length >= 5 && _joined.contains(query.joined)) return 1;
    return query.words.every(
          (w) => inName(w) || _about.any((n) => query.fits(w, n)),
        )
        ? 2
        : null;
  }
}

final _dropped = RegExp("[.'’]");
final _gap = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _repeated = RegExp(r'(.)\1+');

/// The words of [text], with sounds that have several spellings spelt one way.
List<String> _words(String text) => [
  for (final word in text.toLowerCase().replaceAll(_dropped, '').split(_gap))
    if (word.isNotEmpty)
      word
          .replaceAll('ee', 'i')
          .replaceAll('oo', 'u')
          .replaceAll('ph', 'f')
          .replaceAll('w', 'v')
          .replaceAll('z', 'j')
          .replaceAll('q', 'k')
          .replaceAllMapped(_repeated, (m) => m[1]!),
];

/// Whether [word] is the start of [whole] but for one letter wrong, missing or
/// extra, or two in a long word. The first letter has to be right.
bool _nearly(String word, String whole) {
  if (word.length < 4 || word[0] != whole[0]) return false;
  final allowed = word.length < 7 ? 1 : 2;
  if (whole.length < word.length - allowed) return false;
  var row = [for (var j = 0; j <= whole.length; j++) j];
  for (var i = 1; i <= word.length; i++) {
    final next = [i];
    for (var j = 1; j <= whole.length; j++) {
      final swap = row[j - 1] + (word[i - 1] == whole[j - 1] ? 0 : 1);
      next.add(min(swap, 1 + min(row[j], next[j - 1])));
    }
    row = next;
  }
  return row.reduce(min) <= allowed;
}
