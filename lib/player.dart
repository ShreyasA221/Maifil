import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'stations.dart';
import 'store.dart';

/// Plays one file at a time. Replaced by a fake in tests.
abstract interface class AudioOutput {
  /// Throws when the file will not open.
  Future<void> load(String uri, Duration at);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);

  /// Turns the phone's own music volume up, or down when negative.
  Future<void> changeVolume(int steps);
  ValueListenable<bool> get playing;
  ValueListenable<Duration> get position;
  ValueListenable<Duration> get length;
  Stream<void> get finished;
}

enum QueueRepeat { off, all, one }

/// Plays through one station, and decides what follows each song.
class Player {
  Player(this.output, this._store, this._uriOf, {Random? random})
    : _random = random ?? Random() {
    output.finished.listen((_) => _finished());
    output.position.addListener(_savePositionSometimes);
    output.playing.addListener(() {
      if (!output.playing.value) savePosition();
    });
  }

  final AudioOutput output;
  final Store _store;

  /// Where a song file is. Asked every time, as the folder can be changed.
  final String Function(String file) _uriOf;
  final Random _random;

  final station = ValueNotifier<Station?>(null);
  final current = ValueNotifier<Song?>(null);
  final shuffle = ValueNotifier(false);
  final repeat = ValueNotifier(QueueRepeat.off);

  /// Whether stations are shown and played A to Z or in songlist order.
  final alphabetical = ValueNotifier(true);

  /// True while a song is being opened.
  final loading = ValueNotifier(false);

  /// Something to tell the user, such as a file that would not open.
  final message = ValueNotifier<String?>(null);

  /// Called when songs stop opening, which usually means the folder is gone.
  VoidCallback? onTrouble;

  List<Song> _queue = const [];
  int _at = 0;
  int _load = 0;
  int _failures = 0;
  bool _opened = false;

  /// Where to start a song that has not opened yet, such as after a restart
  /// without the SD card.
  Duration _startAt = Duration.zero;
  Duration _saved = Duration.zero;

  /// Starts at [first] or, without it, at the top or anywhere when shuffling.
  Future<void> playStation(Station from, {Song? first, bool? shuffled}) async {
    if (shuffled != null) shuffle.value = shuffled;
    station.value = from;
    _failures = 0;
    _arrange(first);
    _saveSettings();
    await _open(play: true);
  }

  void _arrange(Song? first) {
    _queue = List.of(station.value!.inOrder(alphabetical: alphabetical.value));
    if (shuffle.value) {
      _queue.shuffle(_random);
      if (first != null) {
        _queue
          ..remove(first)
          ..insert(0, first);
      }
      _at = 0;
    } else {
      _at = first == null ? 0 : max(0, _queue.indexOf(first));
    }
  }

  Future<void> toggle() async {
    if (output.playing.value) return output.pause();
    if (_opened) return output.play();
    if (_queue.isEmpty) return;
    _failures = 0;
    await _open(play: true, at: _startAt);
  }

  Future<void> next() => _step(1);

  /// Starts the song again when it is more than a few seconds in.
  Future<void> previous() => output.position.value > const Duration(seconds: 4)
      ? output.seek(Duration.zero)
      : _step(-1);

  /// The song before, however far in this one is.
  Future<void> previousSong() => _step(-1);

  Future<void> _step(int by) async {
    if (_queue.isEmpty) return;
    _at = (_at + by) % _queue.length;
    await _open(play: true);
  }

  Future<void> _finished() async {
    if (_queue.isEmpty) return;
    if (repeat.value == QueueRepeat.one) {
      await output.seek(Duration.zero);
      await output.play();
    } else if (_at == _queue.length - 1 && repeat.value == QueueRepeat.off) {
      await output.pause();
      await output.seek(Duration.zero);
    } else {
      await _step(1);
    }
  }

  void toggleShuffle() {
    shuffle.value = !shuffle.value;
    if (station.value != null) _arrange(current.value);
    _saveSettings();
  }

  /// The song that is on keeps playing; what follows it changes.
  void setAlphabetical(bool value) {
    alphabetical.value = value;
    if (station.value != null && !shuffle.value) _arrange(current.value);
    _saveSettings();
  }

  void cycleRepeat() {
    repeat.value = QueueRepeat
        .values[(repeat.value.index + 1) % QueueRepeat.values.length];
    _saveSettings();
  }

  Future<void> _open({required bool play, Duration at = Duration.zero}) async {
    final song = _queue[_at];
    final load = ++_load;
    _opened = false;
    _startAt = at;
    current.value = song;
    loading.value = true;
    for (final file in [song.file, ?song.altFile]) {
      try {
        await output.load(_uriOf(file), at);
        if (load != _load) return; // Another song was chosen meanwhile.
        _failures = 0;
        _opened = true;
        loading.value = false;
        _writePosition(song, at);
        if (play) await output.play();
        return;
      } catch (e) {
        if (load != _load) return;
        debugPrint('Cannot open $file: $e');
      }
    }
    if (!play) {
      loading.value = false;
      return;
    }
    _failures++;
    if (_failures >= 3) {
      loading.value = false;
      message.value = 'Songs are not opening. Check the song folder.';
      onTrouble?.call();
      await output.pause();
      return;
    }
    message.value = 'Could not open "${song.title}". Skipped to the next song.';
    await _step(1);
  }

  void _savePositionSometimes() {
    if ((output.position.value - _saved).abs() > const Duration(seconds: 5)) {
      savePosition();
    }
  }

  void savePosition() {
    final song = current.value;
    // While a song is opening, the position still belongs to the one before.
    if (song != null && _opened) _writePosition(song, output.position.value);
  }

  void _writePosition(Song song, Duration at) {
    _saved = at;
    _store.write('position', {
      'station': station.value!.name,
      'group': station.value!.group,
      'file': song.file,
      'ms': at.inMilliseconds,
    });
  }

  void _saveSettings() => _store.write('player', {
    'shuffle': shuffle.value,
    'repeat': repeat.value.name,
    'alphabetical': alphabetical.value,
  });

  /// Brings back the last station, song and position, paused.
  Future<void> restore(List<Station> stations) async {
    final settings = await _store.read('player');
    final position = await _store.read('position');
    if (current.value != null) return; // He has already started a station.
    if (settings is Map) {
      shuffle.value = settings['shuffle'] == true;
      alphabetical.value = settings['alphabetical'] != false;
      repeat.value =
          QueueRepeat.values.asNameMap()[settings['repeat']] ?? QueueRepeat.off;
    }
    if (position is! Map) return;
    final from = stations
        .where(
          (s) =>
              s.name == position['station'] &&
              (position['group'] ?? s.group) == s.group,
        )
        .firstOrNull;
    final song = from?.songs
        .where((s) => s.file == position['file'])
        .firstOrNull;
    if (from == null || song == null) return;
    station.value = from;
    _arrange(song);
    await _open(
      play: false,
      at: Duration(milliseconds: position['ms'] as int? ?? 0),
    );
  }
}

class JustAudioOutput implements AudioOutput {
  JustAudioOutput() {
    _player.playingStream.listen((v) => playing.value = v);
    _player.positionStream.listen((v) => position.value = v);
    _player.durationStream.listen((v) => length.value = v ?? Duration.zero);
  }

  // Handles audio focus, calls and unplugged headphones by itself.
  final _player = AudioPlayer();

  @override
  final ValueNotifier<bool> playing = ValueNotifier(false);
  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> length = ValueNotifier(Duration.zero);

  @override
  Stream<void> get finished => _player.processingStateStream.where(
    (s) => s == ProcessingState.completed,
  );

  Stream<PlaybackEvent> get events => _player.playbackEventStream;
  ProcessingState get state => _player.processingState;

  @override
  Future<void> load(String uri, Duration at) => _player.setAudioSource(
    AudioSource.uri(Uri.parse(uri)),
    initialPosition: at,
  );

  // just_audio completes this only when playback stops, so it is not awaited.
  @override
  Future<void> play() async => unawaited(_player.play());

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  static const _phone = MethodChannel('maifil/volume');

  @override
  Future<void> changeVolume(int steps) => _phone.invokeMethod('change', steps);
}

/// Connects [Player] to the lock screen, notification and headphone buttons.
class MediaControls extends BaseAudioHandler {
  MediaControls(this._player, this._output) {
    _player.current.addListener(_sendSong);
    _output.length.addListener(_sendSong);
    _output.playing.addListener(_sendState);
    _output.events.listen((_) => _sendState(), onError: (_) {});
  }

  final Player _player;
  final JustAudioOutput _output;

  static Future<void> attach(Player player, JustAudioOutput output) async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    await AudioService.init(
      builder: () => MediaControls(player, output),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.omen.maifil.playback',
        androidNotificationChannelName: 'Playback',
        androidNotificationIcon: 'drawable/ic_stat_music',
        // Lets music resume after a phone call while the app is in the
        // background, which Android 12 and later otherwise forbid.
        androidStopForegroundOnPause: false,
      ),
    );
  }

  void _sendSong() {
    final song = _player.current.value;
    if (song == null) return;
    mediaItem.add(
      MediaItem(
        id: song.file,
        title: song.title,
        artist: song.singers.isEmpty ? null : song.singers.join(', '),
        album: song.film ?? _player.station.value?.name,
        duration: _output.length.value == Duration.zero
            ? null
            : _output.length.value,
      ),
    );
  }

  void _sendState() {
    final playing = _output.playing.value;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {MediaAction.seek},
        playing: playing,
        updatePosition: _output.position.value,
        processingState: switch (_output.state) {
          // Reporting idle would end the background service, which cannot be
          // started again while the screen is off.
          ProcessingState.idle ||
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready ||
          ProcessingState.completed => AudioProcessingState.ready,
        },
      ),
    );
  }

  @override
  Future<void> play() async {
    if (!_output.playing.value) await _player.toggle();
  }

  @override
  Future<void> pause() => _output.pause();
  @override
  Future<void> seek(Duration position) => _output.seek(position);
  @override
  Future<void> skipToNext() => _player.next();
  @override
  Future<void> skipToPrevious() => _player.previous();

  @override
  Future<void> stop() async {
    await _output.pause();
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
    await super.stop();
  }
}
