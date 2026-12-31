import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/core/cleaning.dart';

void main() {
  test('strips Carvaan codes only from Carvaan files', () {
    expect(
      titleFromFileName('40000031Chupchup Khade Ho.mp3', isCarvaan: true),
      'Chupchup Khade Ho',
    );
    expect(titleFromFileName('Deadbeef Song.mp3'), 'Deadbeef Song');
  });

  test('strips site names and bit rates from titles', () {
    expect(
      titleFromFileName('Baithiye - www.downloadming.com.mp3'),
      'Baithiye',
    );
    expect(cleanTitle('Tum Hi Ho [PagalWorld]'), 'Tum Hi Ho');
    expect(cleanTitle('Varaha Dev - (320 Kbps)'), 'Varaha Dev');
    expect(cleanTitle('Tum Hi Ho'), 'Tum Hi Ho');
  });

  test('discards tag values that name a site', () {
    final t = CleanTags.from(
      const RawTags(
        title: 'Tum Hi Ho - PagalWorld.com',
        artist: 'DownloadMing',
        album: 'www.songs.pk',
        composer: 'Mithoon',
      ),
    );
    expect(t.title, 'Tum Hi Ho');
    expect(t.singers, isEmpty);
    expect(t.film, isNull);
    expect(t.music, ['Mithoon']);
  });

  test('ignores an artist that repeats the title', () {
    final t = CleanTags.from(
      const RawTags(title: 'Daiva Jaat', artist: 'Daiva Jaat'),
    );
    expect(t.singers, isEmpty);
  });

  test('splits several singers', () {
    final t = CleanTags.from(
      const RawTags(artist: 'Lata Mangeshkar & Manna Dey, Anand'),
    );
    expect(t.singers, ['Lata Mangeshkar', 'Manna Dey', 'Anand']);
  });
}
