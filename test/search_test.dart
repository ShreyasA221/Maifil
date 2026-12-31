import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/search.dart';
import 'package:maifil/stations.dart';

void main() {
  final stations = parseStations(
    File('assets/stations.json').readAsStringSync(),
  );
  final search = Search(stations, moviesOf(stations));
  List<String> songs(String q) => [
    for (final s in search.find(q).songs) s.title,
  ];
  List<String> films(String q) => [
    for (final s in search.find(q).films) s.name,
  ];
  List<String> names(String q) => [
    for (final s in search.find(q).stations) s.name,
  ];

  test('finds by title, film and singer together', () {
    expect(songs('lag ja gale').first, startsWith('Lag Ja Gale'));
    expect(films('aradhana').first, 'Aradhana');
    final both = search.find('kishore aradhana').songs;
    expect(both, isNotEmpty);
    expect(both.every((s) => s.film == 'Aradhana'), isTrue);
    expect(songs('kumar sanu'), isNotEmpty);
  });

  test('puts names that start with the query first', () {
    expect(songs('dil').first.toLowerCase(), startsWith('dil'));
  });

  test('forgives spelling, spacing and initials', () {
    expect(songs('pyaar hua'), songs('pyar hua'));
    expect(songs('jindagi'), songs('zindagi'));
    expect(films('aradhna'), ['Aradhana']);
    expect(films('barsat ki rat'), contains('Barsaat Ki Raat'));
    expect(names('mohamad rafi'), ['Mohammed Rafi']);
    for (final q in ['rd burman', 'r.d. burman', 'r d burman']) {
      expect(names(q), ['R.D. Burman'], reason: q);
    }
  });

  test('blank or unknown text finds nothing', () {
    for (final q in ['', ' . ', 'xxxxqq']) {
      expect(songs(q), isEmpty);
    }
  });

  test('is quick enough to run on every letter', () {
    search.find('warm up xq');
    final watch = Stopwatch()..start();
    for (final q in ['di', 'dil', 'kishore kumar', 'xxxxqq']) {
      search.find(q);
    }
    printOnFailure('${watch.elapsedMilliseconds} ms');
    expect(watch.elapsedMilliseconds, lessThan(400));
  });
}
