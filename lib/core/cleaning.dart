/// Removes download-site names and other noise from file names and ID3 tags.
library;

import 'normaliser.dart';

final _site = RegExp(
  r'(?:https?://)?(?:www\.[\w-]+(?:\.[a-z]{2,4})*'
  r'|[\w-]+\.(?:com|net|org|info|mobi)\b'
  r'|\b(?:download\s?ming|pagal\s?world|songs?\.?\s?pk|mr\s?-?jatt|dj\s?maza|dj\s?punjab|web\s?music)\b)',
  caseSensitive: false,
);
final _bitrate = RegExp(
  r'[(\[]?\s*\b\d{2,3}\s*kbps\b(?:\s*cbr)?\s*[)\]]?',
  caseSensitive: false,
);
final _carvaanCode = RegExp(r'^[0-9a-f]{8}(?=.)', caseSensitive: false);
final _extension = RegExp(r'\.[a-z0-9]{2,4}$', caseSensitive: false);
final _emptyBrackets = RegExp(r'[(\[]\s*[)\]]');
final _edgeNoise = RegExp(r'^[\s\-_|~:.]+|[\s\-_|~:]+$');
final _spaces = RegExp(r'\s+');

/// The 8-digit code at the start of a Carvaan file name, or null.
String? carvaanCode(String fileName) => _carvaanCode.stringMatch(fileName);

String cleanTitle(String title) => title
    .replaceAll(_site, ' ')
    .replaceAll(_bitrate, ' ')
    .replaceAll(_emptyBrackets, ' ')
    .replaceAll('_', ' ')
    .replaceAll(_spaces, ' ')
    .replaceAll(_edgeNoise, '');

/// A readable title from a file name. Only strips a Carvaan code when
/// [isCarvaan], since a personal file could start with eight hex letters.
String titleFromFileName(String fileName, {bool isCarvaan = false}) {
  var name = fileName.replaceFirst(_extension, '');
  if (isCarvaan) name = name.replaceFirst(_carvaanCode, '');
  final cleaned = cleanTitle(name);
  return cleaned.isEmpty ? name.trim() : cleaned;
}

/// ID3 values as read from the file. Genre is left out on purpose: it is
/// wrong too often to be useful.
class RawTags {
  const RawTags({this.title, this.artist, this.album, this.composer});

  final String? title;
  final String? artist;
  final String? album;
  final String? composer;
}

class CleanTags {
  const CleanTags({
    this.title,
    this.singers = const [],
    this.film,
    this.music = const [],
  });

  factory CleanTags.from(RawTags raw) {
    final title = raw.title == null ? null : _orNull(cleanTitle(raw.title!));
    final titleKey = normalise(title ?? '');
    // Geet Ramayan files repeat the title as the artist.
    final singers = [
      for (final s in _people(raw.artist))
        if (normalise(s) != titleKey) s,
    ];
    return CleanTags(
      title: title,
      singers: singers,
      film: _value(raw.album),
      music: _people(raw.composer),
    );
  }

  final String? title;
  final List<String> singers;
  final String? film;
  final List<String> music;

  static final _peopleSeparator = RegExp(
    r'\s*(?:[,;/&]|\b(?:and|feat\.?|ft\.?)(?=\s))\s*',
    caseSensitive: false,
  );
  static final _placeholder = RegExp(
    r'^(?:unknown.*|various.*|<.*>|track \d+|n/?a)$',
    caseSensitive: false,
  );

  static String? _orNull(String s) => s.isEmpty ? null : s;

  // A value naming a site is discarded whole, not trimmed.
  static String? _value(String? raw) {
    if (raw == null || _site.hasMatch(raw)) return null;
    final v = raw.replaceAll(_spaces, ' ').trim();
    return v.isEmpty || _placeholder.hasMatch(v) ? null : v;
  }

  static List<String> _people(String? raw) => [
    for (final part in _value(raw)?.split(_peopleSeparator) ?? const <String>[])
      if (part.trim().isNotEmpty) part.trim(),
  ];
}
