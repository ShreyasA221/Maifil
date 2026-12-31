# Maifil

A private, offline Android player, written in Flutter, for one person's Carvaan 2.0 Hindi song collection. You open it, tap a station, and play it. Installed from an APK, not the Play Store.

**This replaces the earlier plan** for a general music library. Do not build a library, folder scan, song sorting, tag reading, editing, playlists or extra collections. If `assets/catalogue.json` is in the repo, delete it: `assets/stations.json` replaces it.

## First run and folder

- On first launch only, ask the user to pick the main song folder: the one that contains `ARTIST` and `GEETMALA`.
- Check the choice by looking for those two folders. If they are missing, say so and let him pick again.
- Save the folder with permission that survives restarts, and never show this screen again.
- Settings has "Change song folder".
- If the folder cannot be reached later, for example because the SD card is out, show a short message on the normal screen with "Try again" and "Change song folder". Do not restart setup.

## Stations

`assets/stations.json` is the only source for stations and songs. Do not parse the songlist PDF: it is long, its columns extract badly, and this file was already built from it and matched to the real file names.

```
{"version": 1,
 "stations": [{"name": "Mukesh", "group": "Singers", "songs": [12, 40, ...]}],
 "songs": [{"file": "ARTIST/...mp3", "title": "...", "film": "...", "singers": ["..."], "altFile": "..."}]}
```

`songs` in a station are positions in the main `songs` list, already in songlist order. `file` is relative to the chosen folder. Try `altFile`, when present, if `file` is missing. `film` and `singers` can be absent.

There are 30 stations and 4,535 songs. Keep the groups and order below.

| Group | Stations (songs) |
|---|---|
| Singers | Lata Mangeshkar (1023), Kishore Kumar (495), Asha Bhosle (515), Mohammed Rafi (655), Mukesh (209), Hemant Kumar & Geeta Dutt (88), Manna Dey (102), Jagjit Singh (209), Talat Mahmood (106) |
| Composers | S.D. Burman (182), R.D. Burman (310), Laxmikant-Pyarelal (419), Kalyanji-Anandji (198), Naushad (95), Shankar-Jaikishan (377), O.P. Nayyar (112), Madan Mohan (138) |
| Lyricists | Gulzar (139), Javed Akhtar & Kaifi Azmi (146), Sahir Ludhianvi (176), Anand Bakshi (510), Majrooh Sultanpuri (327) |
| Moods and hits | Top 300 (300), Romantic (819), Sad (498), Happy (946) |
| More | Ghazal (442), Film Instrumental (456), Hindustani Classical (171), Geetmala (644) |

The devotional stations (Shakti, Spiritual) and Sufi are left out on purpose. Their files are still in the folder, so never list files by scanning it. Geetmala tracks are radio episodes with commentary.

## Screens

1. **Stations (home):** every station in the list, under its group heading. Tapping one opens it and must not start playing; only Play or a song does. Shuffle is an on/off switch, the same one as in Now playing, and starts nothing. Films are the same.
   A **Movies** entry, first in the More group, opens every film (film songs only), A to Z or most songs first. A film works like a station. Stations, films, songs and search results all use one two-column list, two columns on every screen width. He rejected tiles and a choice of views, so do not bring them back.
   A search button finds stations, films and songs (by title, film or singer), with loose spelling. A song found this way plays on into its singer's station. Do not remove search.
2. **Station:** its songs, A to Z by default or in songlist order, with play and shuffle. Tapping a song plays from there in the order shown. Geetmala always keeps songlist order. The scrollbar is always visible, can be dragged, and shows the letter (or song number) it has reached.
3. **Now playing:** the cover picture inside the song file, or a plain grey record (he rejected initials and coloured tiles), title, film (tapping it opens that film), singers, seek, previous, next, shuffle, repeat. A mini player sits at the bottom of the other screens. On both, swiping left or right changes the song, and up or down changes the phone's volume.
4. **Settings:** change song folder, and theme (light, dark, system).

Next and previous move within the station. Remember the last station, song and position, and offer to resume on launch without playing by itself.

Playback must continue with the screen off and support lock-screen, notification and headphone controls, audio focus, and pausing when headphones are unplugged. Skip a file that will not open and carry on.

## Look

Follow Carvaan's way of working, station first, but not its artwork: no Saregama or Carvaan names, logos or copied product design. The app's own logo is a white record with a play sign on blue: `lib/ui/logo.dart` and the launcher icon in `res` are the same drawing, so change both together.

Clean Material 3 with Roboto, neutral surfaces and one blue accent. He rejected a retro-radio look, so no dials, textures or gradients. `design/reference.html` shows the approved style, though not the screens to build.

| | Light | Dark |
|---|---|---|
| Background | `#F3F5F9` | `#131314` |
| Surface | `#FFFFFF` | `#1C1D1F` |
| Text | `#1F1F1F` | `#E6E6E6` |
| Secondary text | `#5C6066` | `#A9ADB3` |
| Primary | `#0B57D0` | `#A8C7FA` |

On a tab, show stations beside the songs, with a line between them. On a phone, use separate screens.

## Technical notes

- Suggested packages: `just_audio` with `audio_service`. Check that current versions work together.
- Android restricts file access by path. Prove on a real device that the saved folder still plays after a restart, including from an SD card, before building the rest.
- Never rename, move or delete the user's files. Never commit audio files or signing keys.
- He builds the APK himself. No GitHub Actions. Sign every build with the same key (`android/key.properties`, never committed), or updates will not install over the old version.

## Build order

1. Project, `.gitignore`, signing and the APK build
2. Folder picker, saved permission, and playing one song from it
3. Stations, station screen and playback queue
4. Background playback and controls
5. Settings, resume, tab layout

## Done means

- The folder screen never appears again after setup, including after a phone restart and an app update.
- Every station shows the count in the table above.
- No devotional or Sufi station appears anywhere.
- Playback continues for 30 minutes with the screen off.

Say plainly what was tested on a device and what was only built.
