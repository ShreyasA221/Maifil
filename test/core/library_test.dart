import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/core/catalogue.dart';
import 'package:maifil/core/cleaning.dart';
import 'package:maifil/core/library.dart';
import 'package:maifil/core/matcher.dart';
import 'package:maifil/core/queries.dart';
import 'package:maifil/core/user_data.dart';

LibraryFile file(String path, {FileInfo? info, int size = 1}) => LibraryFile(
  path: path,
  uri: 'content://$path',
  size: size,
  modified: 1,
  info: info,
);

FileInfo seconds(int s) => FileInfo(length: Duration(seconds: s));

void main() {
  final catalogue = Catalogue.parse(
    File('assets/catalogue.json').readAsStringSync(),
  );
  final matcher = SongMatcher(catalogue);
  LibraryBuild build(List<LibraryFile> files) =>
      buildLibrary(matcher: matcher, rootName: 'Music', files: files);

  List<LibraryFile> filesOf(SongSet set) => [
    for (final e in catalogue.entries)
      if (e.set == set)
        for (final f in e.files) file(f),
  ];

  test('Carvaan: instrumental stays out of Hindi songs, sung one is in', () {
    final songs = build(filesOf(SongSet.carvaan)).songs;
    final hindi = songsIn(songs, 'hi', SongKind.song);
    final paths = {for (final s in hindi) s.path};
    expect(paths, contains('ARTIST/41010410Pyar Hua Iqrar Hua.mp3'));
    expect(paths, isNot(contains('ARTIST/00000070Pyaar Hua Iqrar Hua.mp3')));
    expect(hindi, hasLength(3754));
    expect(songsIn(songs, 'hi', SongKind.geetmala), hasLength(644));
  });

  test('My songs: languages and categories', () {
    final songs = build(filesOf(SongSet.personal)).songs;
    expect(songs, hasLength(1032));
    expect(foldersOf(songs), [
      'English',
      'Geet Ramayan',
      'Kathakathan',
      'Prabhakar Jog',
      'Stotra',
    ]);
    final ramayan = songsInFolder(songs, 'Geet Ramayan');
    expect(
      [for (final s in ramayan) s.details.order],
      [for (var i = 1; i <= 56; i++) i],
    );
  });

  test('only files the catalogue does not know are opened', () {
    final b = build([
      file('Hindi/Aa Jaane Jaan.mp3'),
      file('Hindi/Qwerty Uiop.mp3'),
    ]);
    expect(b.needInfo, {'Hindi/Qwerty Uiop.mp3'});
  });

  test('copies are shown once and kept as a spare', () {
    final b = build([
      file('Marathi/Hi Vaat Door Jaate.mp3', info: seconds(200)),
      file('Marathi/New/Hi Waat Dur Jaate.mp3', info: seconds(201)),
      file('Marathi/New/Hi Vaat Door Jaate.mp3', info: seconds(260)),
    ]);
    expect(b.songs, hasLength(2));
    expect(b.songs.first.spareUri, contains('Waat'));
  });

  test('damaged files are skipped', () {
    final b = build([
      file('Hindi/Broken.mp3', info: const FileInfo(damaged: true)),
    ]);
    expect(b.songs, isEmpty);
  });

  test('a rescan only forgets files that changed', () {
    final merged = mergeScan(
      [file('a.mp3', info: seconds(1)), file('b.mp3', info: seconds(2))],
      [file('a.mp3'), file('b.mp3', size: 9), file('c.mp3')],
    );
    expect([for (final f in merged) f.info != null], [true, false, false]);
  });

  test('index entries survive JSON', () {
    final f = file(
      'a.mp3',
      info: const FileInfo(
        tags: RawTags(title: 'T', artist: 'A'),
        length: Duration(seconds: 3),
      ),
    );
    final back = LibraryFile.fromJson(
      jsonDecode(jsonEncode(f.toJson())) as Map<String, dynamic>,
    );
    expect(back.toJson(), f.toJson());
  });

  test('an edit survives a rescan and saving', () {
    final key = SongMatcher.correctionKey(
      const ScannedFile(rootName: 'Music', relativePath: 'Hindi/X Y.mp3'),
    );
    final data = UserData(
      corrections: {
        key: const SongDetails(title: 'X', singers: ['S'], lang: 'hi'),
      },
      favourites: {key},
    );
    final back = UserData.fromJson(
      jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>,
    );
    final songs = buildLibrary(
      matcher: SongMatcher(catalogue, corrections: back.corrections),
      rootName: 'Music',
      files: [file('Hindi/X Y.mp3')],
    ).songs;
    expect(songs.single.details.singers, ['S']);
    expect(songs.single.needsSorting, isFalse);
    expect(back.favourites, contains(songs.single.key));
  });

  group('search', () {
    final songs = build(filesOf(SongSet.carvaan)).songs;

    test('forgives spelling and puts sung songs first', () {
      final r = searchSongs(songs, 'pyaar hua iqraar');
      expect(r.first.details.film, 'Shree 420');
      final firstOther = r.indexWhere((s) => s.details.kind != SongKind.song);
      expect(
        r.skip(firstOther).any((s) => s.details.kind == SongKind.song),
        isFalse,
      );
    });

    test('mixes title, singer and film', () {
      final r = searchSongs(songs, 'manna shree 420');
      expect(r.map((s) => s.details.film), everyElement('Shree 420'));
      expect(r, isNotEmpty);
    });
  });

  test('blank fields sort last', () {
    Song s(String t, String? film) => Song(
      key: t,
      path: t,
      uri: t,
      details: SongDetails(title: t, film: film),
    );
    final r = sortSongs([
      s('a', null),
      s('b', 'Z'),
      s('c', 'A'),
    ], SongSort.film);
    expect([for (final x in r) x.key], ['c', 'b', 'a']);
  });
}
