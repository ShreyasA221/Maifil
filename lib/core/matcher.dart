/// Decides what a scanned file is. Plain Dart, no Flutter imports.
library;

import 'catalogue.dart';
import 'cleaning.dart';
import 'normaliser.dart';

class ScannedFile {
  const ScannedFile({
    required this.rootName,
    required this.relativePath,
    this.tags = const RawTags(),
  });

  /// Name of the folder the user picked.
  final String rootName;

  /// Path below that folder, using `/`.
  final String relativePath;
  final RawTags tags;

  String get fileName => relativePath.split('/').last;
  String get fullPath => '$rootName/$relativePath';
}

enum MatchSource { correction, path, title, tags, folder }

class MatchResult {
  const MatchResult({
    required this.details,
    required this.source,
    this.needsSorting = false,
    this.candidates = const [],
  });

  final SongDetails details;
  final MatchSource source;

  /// True when the file belongs in To sort. [details] is then a best guess.
  final bool needsSorting;

  /// The possible answers when a title fits several songs.
  final List<SongDetails> candidates;
}

/// Where a file sits, worked out from its folders alone.
class _Place {
  const _Place({
    this.lang,
    this.folder,
    this.geetmala = false,
    this.carvaan = false,
  });

  final String? lang;
  final String? folder;
  final bool geetmala;
  final bool carvaan;
}

class _Indexed {
  _Indexed(this.entry)
    : words = normaliseWords(entry.details.title),
      variants = _variantWords(entry.details.title);

  final CatalogueEntry entry;
  final List<String> words;
  final Set<String> variants;

  late final String key = words.join(' ');
  late final String joined = words.join();
  late final Set<String> creditWords = {
    for (final s in [
      ...entry.details.singers,
      ?entry.details.film,
      ?entry.details.music,
    ])
      ...normaliseWords(s),
  };

  SongDetails get details => entry.details;
}

/// Words that tell two recordings of one song apart. A looser match must
/// never lose or change one of these.
const _variantNames = {
  'male',
  'female',
  'duet',
  'sad',
  'happy',
  'remix',
  'reprise',
  'version',
  'unplugged',
  'part',
  'theme',
  'cover',
  'new',
  'live',
  'lofi',
  'slow',
  'instrumental',
  'karaoke',
};
final _hasDigit = RegExp(r'\d');

Set<String> _variantWords(String title) => {
  for (final w in plainWords(title))
    if (_variantNames.contains(w) || _hasDigit.hasMatch(w)) w,
};

bool _sameSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

/// `Lata` is `Lata Mangeshkar`, and `Chitra` is `K.S. Chithra`.
bool _samePerson(String a, String b) {
  Set<String> words(String s) {
    final all = normaliseWords(s).toSet();
    final long = all.where((w) => w.length > 2).toSet();
    return long.isEmpty ? all : long;
  }

  final x = words(a), y = words(b);
  if (x.isEmpty || y.isEmpty) return false;
  return x.containsAll(y) || y.containsAll(x);
}

class SongMatcher {
  SongMatcher(Catalogue catalogue, {this._corrections = const {}}) {
    for (final entry in catalogue.entries) {
      for (final file in entry.files) {
        _byPath[file.toLowerCase()] = entry;
      }
      final d = entry.details;
      if (d.folder != null) _folders[d.folder!.toLowerCase()] = d.folder!;
      final indexed = _Indexed(entry);
      (_byTitle[indexed.key] ??= []).add(indexed);
      (_byFirstWord[indexed.words.firstOrNull ?? ''] ??= []).add(indexed);
      _all.add(indexed);
      for (final s in d.singers) {
        _singers.putIfAbsent(normalise(s), () => s);
      }
      if (d.film != null) _films.putIfAbsent(normalise(d.film!), () => d.film!);
      if (d.music != null) {
        _directors.putIfAbsent(normalise(d.music!), () => d.music!);
      }
    }
  }

  final Map<String, SongDetails> _corrections;
  final _byPath = <String, CatalogueEntry>{};
  final _byTitle = <String, List<_Indexed>>{};
  final _byFirstWord = <String, List<_Indexed>>{};
  final _all = <_Indexed>[];
  final _folders = <String, String>{};
  final _singers = <String, String>{};
  final _films = <String, String>{};
  final _directors = <String, String>{};

  /// The key under which a user's correction for [file] is stored.
  static String correctionKey(ScannedFile file) => file.fullPath.toLowerCase();

  MatchResult match(ScannedFile file) {
    final corrected = _corrections[correctionKey(file)];
    if (corrected != null) {
      return MatchResult(details: corrected, source: MatchSource.correction);
    }

    final known = _matchPath(file);
    if (known != null) return _finish(known.details, MatchSource.path);

    final place = _placeOf(file);
    final code = place.carvaan ? carvaanCode(file.fileName) : null;
    final fileTitle = titleFromFileName(file.fileName, isCarvaan: code != null);
    final tags = CleanTags.from(file.tags);
    final kind = _kindOf(place, code, fileTitle, tags.title);

    final found = _matchTitle(place, kind, fileTitle, tags);
    if (found.length == 1) {
      return _finish(found.single.details, MatchSource.title);
    }
    if (found.length > 1) {
      return MatchResult(
        details: found.first.details,
        source: MatchSource.title,
        needsSorting: true,
        candidates: [for (final f in found) f.details],
      );
    }
    return _fromTags(place, kind, fileTitle, tags);
  }

  /// Compares by the end of the path, longest first, so it does not matter
  /// how far above or inside the collection the picked folder is.
  CatalogueEntry? _matchPath(ScannedFile file) {
    var path = file.fullPath.toLowerCase();
    while (true) {
      final entry = _byPath[path];
      if (entry != null) return entry;
      final slash = path.indexOf('/');
      if (slash < 0) return null;
      path = path.substring(slash + 1);
    }
  }

  _Place _placeOf(ScannedFile file) {
    final below = file.relativePath.split('/')..removeLast();
    for (final segment in [file.rootName, ...below]) {
      switch (segment.toLowerCase()) {
        case 'hindi':
          return const _Place(lang: 'hi');
        case 'marathi':
          return const _Place(lang: 'mr');
        case 'artist':
          return const _Place(lang: 'hi', carvaan: true);
        case 'geetmala':
          return const _Place(lang: 'hi', carvaan: true, geetmala: true);
        case final name when _folders.containsKey(name):
          return _Place(folder: _folders[name]);
      }
    }
    return _Place(folder: below.firstOrNull);
  }

  SongKind _kindOf(_Place place, String? code, String title, String? tagTitle) {
    if (place.folder != null) return SongKind.other;
    if (place.geetmala) return SongKind.geetmala;
    if (code != null) {
      if (code[6] == '7') return SongKind.instrumental;
      if (code[6] == '9') return SongKind.classical;
      return SongKind.song;
    }
    final words = {...plainWords(title), ...plainWords(tagTitle ?? '')};
    return words.contains('instrumental') || words.contains('karaoke')
        ? SongKind.instrumental
        : SongKind.song;
  }

  bool _allowed(_Indexed i, _Place place, SongKind kind) {
    final d = i.details;
    if (place.folder != null) return d.folder == place.folder;
    return d.folder == null &&
        d.kind == kind &&
        (place.lang == null || d.lang == place.lang);
  }

  /// Empty for no match, one entry for a settled match, several when the
  /// tags could not decide.
  List<_Indexed> _matchTitle(
    _Place place,
    SongKind kind,
    String fileTitle,
    CleanTags tags,
  ) {
    final titles = _titleForms([fileTitle, ?tags.title]);

    for (final title in titles) {
      final hits = [
        for (final i in _byTitle[normalise(title)] ?? const <_Indexed>[])
          if (_allowed(i, place, kind)) i,
      ];
      if (hits.isNotEmpty) return _settle(hits, tags);
    }
    for (final title in titles) {
      final hits = _titleThenCredits(title, place, kind);
      if (hits.isNotEmpty) return _settle(hits, tags);
    }
    for (final title in titles) {
      final hits = _nearly(title, place, kind, tags);
      if (hits.isNotEmpty) return _settle(hits, tags);
    }
    return const [];
  }

  static final _trackNumber = RegExp(r'^\d{1,3}(?:\s*[.\-)]\s*|\s+)(?=\S)');
  static final _brackets = RegExp(r'\s*[(\[][^)\]]*[)\]]');
  static final _instrumentalWord = RegExp(
    r'\b(?:instrumental|karaoke)\b',
    caseSensitive: false,
  );

  /// The title as written, then with a track number, brackets or text after
  /// ` - ` removed, unless that would lose a word such as "Female".
  static List<String> _titleForms(List<String> titles) {
    final forms = <String>{};
    for (final title in titles) {
      final noNumber = title.replaceFirst(_trackNumber, '');
      for (final t in {title, noNumber}) {
        forms
          ..add(t)
          ..add(cleanTitle(t.replaceAll(_instrumentalWord, ' ')));
      }
      final wanted = _variantWords(noNumber);
      for (final shorter in [
        noNumber.replaceAll(_brackets, ''),
        noNumber.split(' - ').first,
      ]) {
        if (_sameSet(_variantWords(shorter), wanted)) forms.add(shorter.trim());
      }
    }
    return [
      for (final f in forms)
        if (normalise(f).isNotEmpty) f,
    ];
  }

  /// Names like `Navika-Re-Vara-Vahe-Re-Suman-Kalyanpur`: a full title
  /// followed only by words from that song's own credits.
  List<_Indexed> _titleThenCredits(String title, _Place place, SongKind kind) {
    final words = normaliseWords(title);
    var longest = 0;
    var hits = <_Indexed>[];
    for (final i in _byFirstWord[words.first] ?? const <_Indexed>[]) {
      final n = i.words.length;
      if (n < 2 || n >= words.length || n < longest) continue;
      if (!_allowed(i, place, kind)) continue;
      if (words.take(n).join(' ') != i.key) continue;
      if (!words.skip(n).every(i.creditWords.contains)) continue;
      if (n > longest) hits = [];
      longest = n;
      hits.add(i);
    }
    return hits;
  }

  List<_Indexed> _nearly(
    String title,
    _Place place,
    SongKind kind,
    CleanTags tags,
  ) {
    if (plainWords(title).join().length < 8) return const [];
    final key = normaliseWords(title).join();
    final variants = _variantWords(title);
    var limit = key.length >= 14 ? 2 : 1;
    var hits = <_Indexed>[];
    for (final i in _all) {
      if ((i.joined.length - key.length).abs() > limit) continue;
      if (!_allowed(i, place, kind)) continue;
      if (!_sameSet(i.variants, variants)) continue;
      final d = editDistanceWithin(key, i.joined, limit);
      if (d == null || _contradicts(i.details, tags)) continue;
      if (d < limit) {
        limit = d;
        hits = [];
      }
      hits.add(i);
    }
    return hits;
  }

  /// A known singer in the tags who is not on this song. Used to reject
  /// near-misses only.
  bool _contradicts(SongDetails d, CleanTags tags) {
    if (d.singers.isEmpty) return false;
    final known = tags.singers.where((s) => _singers.containsKey(normalise(s)));
    return known.isNotEmpty &&
        !known.any((t) => d.singers.any((s) => _samePerson(s, t)));
  }

  List<_Indexed> _settle(List<_Indexed> hits, CleanTags tags) {
    if (hits.length > 1 && !_allSameSong(hits)) {
      final scores = [for (final h in hits) _evidence(h.details, tags)];
      final best = scores.reduce((a, b) => a > b ? a : b);
      if (best > 0) {
        hits = [
          for (final (n, h) in hits.indexed)
            if (scores[n] == best) h,
        ];
      }
    }
    if (hits.length > 1 && _allSameSong(hits)) {
      return [
        hits.reduce((a, b) => _known(b.details) > _known(a.details) ? b : a),
      ];
    }
    return hits;
  }

  static int _evidence(SongDetails d, CleanTags tags) {
    var score = 0;
    if (tags.film != null &&
        d.film != null &&
        normalise(tags.film!) == normalise(d.film!)) {
      score += 2;
    }
    final matched = tags.singers
        .where((t) => d.singers.any((s) => _samePerson(s, t)))
        .length;
    if (matched > 0) score += 2;
    // Prefer the solo version over the duet when the tag names one singer.
    if (matched > 0 && matched == d.singers.length) score += 1;
    return score;
  }

  static int _known(SongDetails d) =>
      (d.film != null ? 1 : 0) +
      (d.singers.isNotEmpty ? 1 : 0) +
      (d.music != null ? 1 : 0) +
      (d.year != null ? 1 : 0);

  static bool _allSameSong(List<_Indexed> hits) {
    for (var a = 0; a < hits.length; a++) {
      for (var b = a + 1; b < hits.length; b++) {
        if (!_sameSong(hits[a].details, hits[b].details)) return false;
      }
    }
    return true;
  }

  /// Two entries describe one song when nothing they both state differs and
  /// at least one of film and singers is stated by both. The catalogue spells
  /// some films two ways, which is forgiven when the singers agree.
  static bool _sameSong(SongDetails a, SongDetails b) {
    final singers = a.singers.isNotEmpty && b.singers.isNotEmpty;
    if (singers) {
      bool within(List<String> x, List<String> y) =>
          x.every((p) => y.any((q) => _samePerson(p, q)));
      if (!within(a.singers, b.singers) || !within(b.singers, a.singers)) {
        return false;
      }
    }
    final films = a.film != null && b.film != null;
    if (films) {
      final x = normalise(a.film!), y = normalise(b.film!);
      final slack = singers && x.length >= 6 && y.length >= 6 ? 2 : 0;
      if (editDistanceWithin(x, y, slack) == null) return false;
      if (!_sameSet(_variantWords(a.film!), _variantWords(b.film!))) {
        return false;
      }
    }
    return films || singers;
  }

  MatchResult _fromTags(
    _Place place,
    SongKind kind,
    String fileTitle,
    CleanTags tags,
  ) {
    String known(Map<String, String> names, String value) =>
        names[normalise(value)] ?? value;

    // An uploader's channel name looks just like a singer, so tags are only
    // trusted when the catalogue has heard of someone or something in them.
    final trusted =
        tags.singers.any((s) => _singers.containsKey(normalise(s))) ||
        tags.music.any((s) => _directors.containsKey(normalise(s))) ||
        (tags.film != null && _films.containsKey(normalise(tags.film!)));

    final details = SongDetails(
      title: tags.title ?? fileTitle,
      film: tags.film == null ? null : known(_films, tags.film!),
      singers: [for (final s in tags.singers) known(_singers, s)],
      music: tags.music.isEmpty
          ? null
          : [for (final m in tags.music) known(_directors, m)].join(', '),
      lang: place.lang,
      kind: kind,
      folder: place.folder,
    );
    return _finish(
      details,
      details.hasCredits ? MatchSource.tags : MatchSource.folder,
      doubtful: !trusted,
    );
  }

  /// Only sung Hindi and Marathi songs, and files whose folder says nothing,
  /// ever need sorting.
  static MatchResult _finish(
    SongDetails d,
    MatchSource source, {
    bool doubtful = false,
  }) => MatchResult(
    details: d,
    source: source,
    needsSorting:
        d.kind == SongKind.song &&
        d.folder == null &&
        (doubtful || !d.hasCredits),
  );
}

/// Whether two files are copies of one recording: same full title, same kind,
/// and lengths within a second. Different known singers are never copies.
bool isDuplicate({
  required SongDetails a,
  required Duration aLength,
  required SongDetails b,
  required Duration bLength,
}) =>
    a.kind == b.kind &&
    normalise(a.title) == normalise(b.title) &&
    (a.singers.isEmpty ||
        b.singers.isEmpty ||
        a.singers.any((s) => b.singers.any((t) => _samePerson(s, t)))) &&
    (aLength - bLength).abs() <= const Duration(seconds: 1);
