import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/core/normaliser.dart';

void main() {
  for (final (a, b) in [
    ('Zindagi', 'Jindagi'),
    ('Pyaar Hua Iqrar', 'Pyar Hua Iqraar'),
    ('Ham Bane Tum Bane', 'Hum Bane Tum Bane'),
    ('Phoolon', 'Foolon'),
    ('Chaand', 'Chand'),
    ('Vaat', 'Waat'),
    ('Hi-Vaat_Door.Jaate', 'hi vaat door jaate'),
  ]) {
    test('$a = $b', () => expect(normalise(a), normalise(b)));
  }

  test('Meherbaan and Meharbaan differ, by a small distance', () {
    final a = normalise('Meherbaan'), b = normalise('Meharbaan');
    expect(a, isNot(b));
    expect(editDistanceWithin(a, b, 2), isNotNull);
  });

  test('keeps Devanagari', () {
    expect(normalise('केव्हा तरी पहाटे'), 'केव्हा तरी पहाटे');
  });

  test('edit distance', () {
    expect(editDistanceWithin('kitten', 'sitting', 3), 3);
    expect(editDistanceWithin('kitten', 'sitting', 2), isNull);
    expect(editDistanceWithin('same', 'same', 0), 0);
  });
}
