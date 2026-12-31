# Maifil

Maifil (मैफिल) is a private, offline Android music player for one person's own MP3 collection, mostly Hindi and Marathi. It is written in Flutter and installed directly from an APK, not the Play Store.

The owner is a senior developer with an existing Flutter/Android app. Most music players feel cluttered and hard to navigate to him, and he does not want to maintain playlists. **The point of this app is that songs are already sorted by film, singer and music director, and new songs sort themselves.**

## What is in the repo now

| Path | What it is |
|---|---|
| `assets/catalogue.json` | Details for 8,318 tracks. Generated outside this repo; treat it as input data |
| `design/reference.html` | A working browser player that he has seen and that uses the intended look. Open it to see layout and behaviour; its audio will not play here |

`lib/core` is plain Dart (matching, queries), `lib/ui` the screens, and `MainActivity.kt` the folder access. **Never commit audio files.** Add `*.mp3`, `*.m4a`, `*.flac`, keystores and `key.properties` to `.gitignore` first.

## Decided

- **Each folder he picks is its own library** (for now Carvaan and My songs), chosen on the home page. Lists, search and shuffle stay inside one library.
- No delete or remove option for now.
- Long lists always show a scrollbar that can be dragged to any point.
- Works fully offline. No accounts, ads, analytics or online lookups.
- Sort by **film, singer and music director**, separately for Hindi and Marathi.
- **No moods.** No romantic, sad or happy categories.
- Folders other than Hindi and Marathi stay as plain categories (English, Geet Ramayan, Stotra, Kathakathan, Prabhakar Jog). A new top-level folder becomes a new category without code changes.
- Instrumentals, stories, stotras and Geetmala never mix into the main song lists or their shuffle. They have caused trouble before because many instrumentals share a title with the sung version.
- Clean, professional Material look (see Design).
- His song files are never renamed, moved, retagged or deleted by the app.

## Not known yet: ask him

- Android version of the phone or tab, and which of them comes first
- Internal storage or SD card (build a folder picker so that either works)

## Collections on the device

The user picks one or more root folders.

```
Carvaan root/   ARTIST/     4,381 files, named like 40000031Chupchup Khade Ho.mp3
                GEETMALA/     644 files, old radio episodes with commentary
Personal root/  Hindi/  Marathi/  English/  Geet Ramayan/
                Stotra/  Kathakathan/  Prabhakar Jog/      1,073 files, some in subfolders
```

Carvaan names start with an 8-digit hexadecimal code. The **second-last digit** is the type: `7` is a film instrumental, `9` is Hindustani classical, anything else is a sung track. Strip the code before showing a title.

## Catalogue format

`{"version": 1, "songs": [...]}`. Empty fields are left out.

| Field | Meaning |
|---|---|
| `title`, `film`, `music` | Strings. `music` is the music director |
| `singers` | List of names |
| `lang` | `hi` or `mr`. Missing for English and Stotra |
| `kind` | `song`, `instrumental`, `classical`, `geetmala` or `other` |
| `set` | `carvaan`, `personal` or `wanted` (a Marathi song he does not have yet) |
| `files` | Paths relative to the collection root. A second path is a duplicate copy or an older name |
| `folder`, `order`, `author` | Category; story order for Geet Ramayan (1 to 56); author for Kathakathan |
| `year` | Film year, only on some Hindi songs |
| `top300` | In Carvaan's Marathi Top 300. Only on `wanted` songs |
| `unverified` | Details partly from an AI's general knowledge. Show them, but make them easy to correct |

`wanted` entries exist so that a song sorts itself when he adds it later. Never show them as songs he owns.

Five personal files are not listed: three that look damaged (two Game of Thrones themes and a 320 kbps "Nahin Saamne Tu") and two extra copies of "Hi Vaat Door Jaate". Skip files that will not open instead of failing the scan.

**Known gaps:** about 1,900 sung Carvaan tracks have no `music`, as do most `wanted` songs. Some non-film songs have an album name in `film`. Do not invent values to fill gaps; leave them blank.

## Sorting a file

Run these in order for each file and stop at the first that works:

1. **Saved correction** made by the user.
2. **Exact path** match against `files`, compared by the end of the path and ignoring case.
3. **Title match** against the catalogue, using the normaliser below. Limit it by language folder. Never match a `song` to an `instrumental`. If several entries match, use the singer or film from the tags to decide; if that does not settle it, send the file to To sort.
4. **ID3 tags**, after cleaning.
5. **Folder name** gives the language or category.

Anything in Hindi or Marathi that ends up without film, singer and music director goes to **To sort**, with the best guess filled in. One confirmation is remembered.

### Title normaliser

Hindi and Marathi titles are spelled many ways in English letters. Lowercase the title, change `ham` at the start of a word to `hum`, and split on anything that is not a letter or digit. Then, for each word, in this order:

1. `aa→a`, `ee→i`, `oo→u`, `ei→e`, `ey→e`, `ai→e`, `ay→e`, `y→i`
2. Remove every `h` except a first letter
3. `w→v`, `z→j`, `f→p`
4. Collapse repeated letters

These must be equal after normalising: Zindagi/Jindagi, Pyaar Hua Iqrar/Pyar Hua Iqraar, Ham Bane Tum Bane/Hum Bane Tum Bane, Phoolon/Foolon, Chaand/Chand, Vaat/Waat. Meherbaan/Meharbaan are **not** equal, so allow a small edit distance as a second try on titles of 8 or more letters. Use the same normaliser for search.

### Dirty tags

- Download sites fill tags with their own names (`DownloadMing`, `PagalWorld`, `www...`, `.com`). Discard those values and strip them from titles.
- Every Geet Ramayan file has genre `Blues` and the title repeated as the artist. Ignore genre everywhere.
- Some artist tags hold the uploader's channel name.
- Two files with the same name can be different recordings, and copies of one recording can have different names. Treat files as duplicates only when the normalised title matches **and** the length is within 1 second. Male and female versions can also have equal lengths, so compare the full title, including words in brackets. Show one, and keep the other as a fallback.

## Screens

1. **Home:** the libraries, and a button to add a folder. A library opens All songs, Favourites, To sort, then Hindi, Marathi and Other folders. Hindi and Marathi each open Songs, Singers, Music directors, Films, Instrumentals.
2. **Lists of names:** most songs first, or A to Z.
3. **Song list:** play, shuffle, sort by song, film, singer or music director. Tapping a name on a song opens that person or film.
4. **Now playing:** seek, shuffle, repeat, favourite, sleep timer. A mini player stays at the bottom everywhere else.
5. **Search:** one box over title, film, singer and music director. Sung songs come before everything else.
6. **Edit details:** long-press a song. Also allow one change for a whole film, such as setting its music director.

Playback must continue with the screen off and support lock-screen, notification and headphone controls, audio focus and unplugging headphones. Resume the last song and position on launch.

## Architecture

- Lists are **queries over song records**, not stored playlists, so a new song appears everywhere it belongs.
- Keep three things separate: the bundled catalogue (read-only), the scanned file index (can be rebuilt), and user data (corrections, favourites, resume position). Catalogue or app updates must never overwrite user data. Provide export and import of user data as one JSON file.
- Put scanning and matching in plain Dart with no Flutter imports, so they can be unit tested without a device.
- Scan off the UI thread. Rescans must be incremental, using path, size and modified time. Expect about 6,000 files now and 10,000 later.
- Suggested packages: `just_audio` with `audio_service`, and SQLite. Check that current versions are maintained and work together before choosing.
- Android 11 and later restrict file access by path. Decide between MediaStore with `READ_MEDIA_AUDIO` and a folder grant (SAF), and prove on a real device that it plays from an SD card before building on it.

## Design

Material 3 with Roboto. Neutral surfaces, one blue accent, light and dark themes. No textures, gradients or decorative themes: he rejected an earlier retro-radio look.

| | Light | Dark |
|---|---|---|
| Background | `#F3F5F9` | `#131314` |
| Surface | `#FFFFFF` | `#1C1D1F` |
| Text | `#1F1F1F` | `#E6E6E6` |
| Secondary text | `#5C6066` | `#A9ADB3` |
| Primary | `#0B57D0` | `#A8C7FA` |
| Selected | `#D3E3FD` | `#24426E` |

Use a normal seek bar. Text must work for Devanagari too, as some file names use it. On a tab, show the categories beside the song list; on a phone, use separate screens.

## Build order

1. Flutter project, `.gitignore`, and a GitHub Actions workflow that runs `flutter analyze`, `flutter test` and builds a release APK as a downloadable artifact on every push
2. Normaliser and matcher in plain Dart, with tests from the examples above and real catalogue entries
3. Folder access and scan, proven on his device
4. Playback with background controls
5. Home, lists, song list, search
6. Corrections, To sort, favourites, export and import
7. Tab layout and sleep timer

Give him an installable APK after step 4, then after each step. Sign every build with the same key, kept in GitHub Secrets; otherwise Android will refuse to install updates over the old version, and uninstalling loses his data.

## Checks before calling something done

- Every path in `files` for `carvaan` and `personal` resolves to its own entry.
- "Airanichya Deva.mp3" placed in `Marathi/` sorts under Lata Mangeshkar without help.
- The instrumental "Pyaar Hua Iqrar Hua" never appears in Hindi songs, and the sung one does.
- An edit survives a rescan, an app update and an export followed by an import.
- Playback continues for 30 minutes with the screen off.

Tell him plainly what was tested on a device and what was only built.
