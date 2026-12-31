/// The only data that cannot be rebuilt: his corrections and favourites.
library;

import 'catalogue.dart';

class UserData {
  UserData({Map<String, SongDetails>? corrections, Set<String>? favourites})
    : corrections = corrections ?? {},
      favourites = favourites ?? {};

  factory UserData.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw FormatException('Unknown user data version: ${json['version']}');
    }
    return UserData(
      corrections: {
        for (final e in (json['corrections'] as Map).entries)
          e.key as String: SongDetails.fromJson(
            (e.value as Map).cast<String, dynamic>(),
          ),
      },
      favourites: (json['favourites'] as List).cast<String>().toSet(),
    );
  }

  final Map<String, SongDetails> corrections;
  final Set<String> favourites;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'corrections': {
      for (final e in corrections.entries) e.key: e.value.toJson(),
    },
    'favourites': favourites.toList(),
  };
}
