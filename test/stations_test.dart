import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/stations.dart';

import 'fakes.dart';

void main() {
  final stations = parseStations(
    File('assets/stations.json').readAsStringSync(),
  );

  test('every station has its count, in order', () {
    expect(
      {for (final s in stations) s.name: (s.group, s.songs.length)},
      {
        'Lata Mangeshkar': ('Singers', 1023),
        'Kishore Kumar': ('Singers', 495),
        'Asha Bhosle': ('Singers', 515),
        'Mohammed Rafi': ('Singers', 655),
        'Mukesh': ('Singers', 209),
        'Hemant Kumar & Geeta Dutt': ('Singers', 88),
        'Manna Dey': ('Singers', 102),
        'Jagjit Singh': ('Singers', 209),
        'Talat Mahmood': ('Singers', 106),
        'S.D. Burman': ('Composers', 182),
        'R.D. Burman': ('Composers', 310),
        'Laxmikant-Pyarelal': ('Composers', 419),
        'Kalyanji-Anandji': ('Composers', 198),
        'Naushad': ('Composers', 95),
        'Shankar-Jaikishan': ('Composers', 377),
        'O.P. Nayyar': ('Composers', 112),
        'Madan Mohan': ('Composers', 138),
        'Gulzar': ('Lyricists', 139),
        'Javed Akhtar & Kaifi Azmi': ('Lyricists', 146),
        'Sahir Ludhianvi': ('Lyricists', 176),
        'Anand Bakshi': ('Lyricists', 510),
        'Majrooh Sultanpuri': ('Lyricists', 327),
        'Top 300': ('Moods and hits', 300),
        'Romantic': ('Moods and hits', 819),
        'Sad': ('Moods and hits', 498),
        'Happy': ('Moods and hits', 946),
        'Ghazal': ('More', 442),
        'Film Instrumental': ('More', 456),
        'Hindustani Classical': ('More', 171),
        'Geetmala': ('More', 644),
      },
    );
    expect({for (final s in stations) ...s.songs}, hasLength(4535));
  });

  test('nothing devotional or Sufi, by station or by file code', () {
    for (final s in stations) {
      expect(
        s.name.toLowerCase(),
        isNot(matches('shakti|spiritual|sufi|devotional')),
      );
      for (final song in s.songs) {
        final [folder, name] = song.file.split('/');
        if (folder == 'GEETMALA') continue;
        // The second-last digit of the code: 5 Shakti, 6 Spiritual, 8 Sufi.
        expect(name[6], isNot(anyOf('5', '6', '8')), reason: song.file);
      }
    }
  });

  test('movies hold every film song once, and no albums', () {
    final movies = moviesOf(stations);
    expect(movies, hasLength(1021));
    int songsIn(String film) =>
        movies.singleWhere((m) => m.name == film).songs.length;
    expect(songsIn('1942 A Love Story'), 7);
    expect(songsIn('Naya Daur'), 7);
    // Two different films, not a misspelling.
    expect(songsIn('Sharaabi'), 5);
    expect(songsIn('Sharabi'), 3);
    final songs = [for (final m in movies) ...m.songs];
    expect(songs, hasLength(2822));
    expect(songs.toSet(), hasLength(2822));
    expect(
      movies.singleWhere((m) => m.name.startsWith('Woh Kaun Thi')).songs.length,
      greaterThan(1),
    );
    final ghazals = stations.singleWhere((s) => s.name == 'Ghazal').songs;
    expect(songs.toSet().intersection(ghazals.toSet()), isEmpty);
  });

  test('file addresses are built from the chosen folder', () {
    expect(
      cardFolder.uriOf('ARTIST/40000031Chupchup Khade Ho.mp3'),
      '${cardFolder.uri}/document/1A2B-3C4D%3AMusic%2FCarvaan%2FARTIST%2F40000031Chupchup%20Khade%20Ho.mp3',
    );
    expect(cardFolder.uriOf('GEETMALA/x.mp3'), endsWith('GEETMALA%2Fx.mp3'));
    expect(cardFolder.name, 'SD card: Music/Carvaan');
  });
}
