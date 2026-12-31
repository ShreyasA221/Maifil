import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/core/catalogue.dart';
import 'package:maifil/core/cleaning.dart';
import 'package:maifil/core/matcher.dart';

void main() {
  final catalogue = Catalogue.parse(
    File('assets/catalogue.json').readAsStringSync(),
  );
  final matcher = SongMatcher(catalogue);

  MatchResult at(
    String path, {
    String root = 'Music',
    RawTags tags = const RawTags(),
  }) => matcher.match(
    ScannedFile(rootName: root, relativePath: path, tags: tags),
  );

  test('catalogue loads', () => expect(catalogue.entries, hasLength(8318)));

  test('every catalogue path resolves to its own entry', () {
    var paths = 0;
    for (final entry in catalogue.entries) {
      for (final file in entry.files) {
        paths++;
        for (final path in [file, 'Songs/${file.toUpperCase()}']) {
          final result = at(path);
          expect(result.source, MatchSource.path, reason: path);
          expect(result.details, same(entry.details), reason: path);
        }
      }
    }
    expect(paths, 6096);
  });

  test('works when the picked folder is Hindi itself', () {
    final r = at('Aa Jaane Jaan.mp3', root: 'Hindi');
    expect(r.source, MatchSource.path);
    expect(r.details.film, 'Inteqam');
  });

  test('a wanted song sorts itself when added', () {
    final r = at('Marathi/Airanichya Deva.mp3');
    expect(r.source, MatchSource.title);
    expect(r.needsSorting, isFalse);
    expect(r.details.singers, ['Lata Mangeshkar']);
  });

  group('instrumentals stay apart', () {
    test('Pyaar Hua Iqrar Hua from Carvaan', () {
      final inst = at('ARTIST/00000070Pyaar Hua Iqrar Hua.mp3');
      final sung = at('ARTIST/41010410Pyar Hua Iqrar Hua.mp3');
      expect(inst.details.kind, SongKind.instrumental);
      expect(sung.details.kind, SongKind.song);
    });

    test('a new sung file never takes the instrumental entry', () {
      final r = at('Hindi/Pyaar Hua Iqraar Hua.mp3');
      expect(r.details.kind, SongKind.song);
      expect(r.details.film, 'Shree 420');
    });

    test('a new instrumental never takes the sung entry', () {
      for (final path in [
        'Hindi/Pyar Hua Iqrar Hua (Instrumental).mp3',
        'ARTIST/00000170Pyar Hua Iqrar Hua.mp3',
      ]) {
        final r = at(path);
        expect(r.details.kind, SongKind.instrumental, reason: path);
        expect(r.needsSorting, isFalse, reason: path);
      }
    });
  });

  group('several songs share a title', () {
    // Two versions in Lahu Ke Do Rang: K.J. Yesudas and Lata Mangeshkar.
    const path = 'Hindi/Zid Na Karo Ab To Ruko.mp3';

    test('without tags it goes to To sort with the choices', () {
      final r = at(path);
      expect(r.needsSorting, isTrue);
      expect(r.details.film, 'Lahu Ke Do Rang');
      expect(r.candidates, hasLength(2));
    });

    test('the singer tag decides', () {
      final r = at(path, tags: const RawTags(artist: 'Lata Mangeshkar'));
      expect(r.needsSorting, isFalse);
      expect(r.details.singers, ['Lata Mangeshkar']);
    });

    test('two entries for the same song are not ambiguous', () {
      final r = at('Hindi/New/Jab Deep Jale Aana.mp3');
      expect(r.needsSorting, isFalse);
      expect(r.details.film, 'Chitchor');
    });
  });

  group('messy names', () {
    test('track number and site name', () {
      final r = at('Hindi/New/07 Aa Jaane Jaan - www.downloadming.com.mp3');
      expect(r.needsSorting, isFalse);
      expect(r.details.singers, ['Lata Mangeshkar']);
    });

    test('credits after the title', () {
      final r = at('Marathi/New/Navika-Re-Vara-Vahe-Re-Suman-Kalyanpur.mp3');
      expect(r.details.title, 'Navika Re Vara Vahe Re');
      expect(r.needsSorting, isFalse);
    });

    test('small spelling differences in long titles', () {
      final r = at('Marathi/New/Kase Kase Hasayche.mp3');
      expect(r.source, MatchSource.title);
      expect(r.details.title, 'Kase Kase Hasayache');
    });

    test('language folder limits the match', () {
      final r = at('Hindi/Airanichya Deva.mp3');
      expect(r.source, isNot(MatchSource.title));
      expect(r.needsSorting, isTrue);
    });
  });

  group('tags', () {
    test('known names are used, in catalogue spelling', () {
      final r = at(
        'Hindi/Qwerty Uiop.mp3',
        tags: const RawTags(
          title: 'Qwerty Uiop',
          artist: 'Lata Mangeskar, Kishor Kumar, Kishore Kumar',
        ),
      );
      expect(r.source, MatchSource.tags);
      expect(r.needsSorting, isFalse);
      expect(r.details.singers.last, 'Kishore Kumar');
    });

    test('an unknown channel name is only a guess', () {
      final r = at(
        'Marathi/Qwerty Uiop.mp3',
        tags: const RawTags(artist: 'Best Clips Channel'),
      );
      expect(r.needsSorting, isTrue);
      expect(r.details.singers, ['Best Clips Channel']);
    });
  });

  test('a new top-level folder becomes a category', () {
    final r = at('Punjabi/Album/Some Song.mp3');
    expect(r.details.folder, 'Punjabi');
    expect(r.details.kind, SongKind.other);
    expect(r.needsSorting, isFalse);
  });

  test('new Geetmala episodes stay out of songs', () {
    final r = at('GEETMALA/00009901New Episode.mp3');
    expect(r.details.kind, SongKind.geetmala);
    expect(r.details.title, 'New Episode');
    expect(r.needsSorting, isFalse);
  });

  test('a correction beats everything', () {
    const file = ScannedFile(
      rootName: 'Music',
      relativePath: 'Hindi/Aa Jaane Jaan.mp3',
    );
    const mine = SongDetails(title: 'Mine', film: 'My film', lang: 'hi');
    final r = SongMatcher(
      catalogue,
      corrections: {SongMatcher.correctionKey(file): mine},
    ).match(file);
    expect(r.source, MatchSource.correction);
    expect(r.details, same(mine));
  });

  test('duplicates need the same full title and length', () {
    bool same(String a, String b, int seconds) => isDuplicate(
      a: SongDetails(title: a),
      aLength: const Duration(seconds: 200),
      b: SongDetails(title: b),
      bLength: Duration(seconds: 200 + seconds),
    );
    expect(same('Hi Vaat Door Jaate', 'Hi Waat Door Jate', 1), isTrue);
    expect(same('Hi Vaat Door Jaate', 'Hi Vaat Door Jaate', 2), isFalse);
    expect(same('Dil Deewana (Male)', 'Dil Deewana (Female)', 0), isFalse);
  });

  // Moves each personal song to a new folder, so its path no longer helps.
  // Its name must then lead to the right song or to To sort, never elsewhere.
  test('names alone never lead to a different song', () {
    final wrong = <String>[];
    var sorted = 0, total = 0;
    for (final e in catalogue.entries) {
      final d = e.details;
      if (e.set != SongSet.personal || d.kind != SongKind.song) continue;
      for (final file in e.files) {
        total++;
        final parts = file.split('/');
        final r = at('${parts.first}/Moved Here/${parts.last}');
        if (r.needsSorting) continue;
        sorted++;
        final sameSinger = r.details.singers.any(d.singers.contains);
        if (!sameSinger && r.details.film != d.film) {
          wrong.add('$file -> ${r.details.title} / ${r.details.film}');
        }
      }
    }
    expect(wrong, isEmpty);
    expect(sorted / total, greaterThan(0.85));
  });
}
