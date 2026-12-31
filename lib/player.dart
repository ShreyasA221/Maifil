import 'dart:async';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'core/library.dart';
import 'store.dart';

/// Plays one file at a time. Replaced by a fake in tests.
abstract interface class AudioOutput {
  /// Throws when the file will not open.
  Future<void> load(String uri, Duration at);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  ValueListenable<bool> get playing;
  ValueListenable<Duration> get position;
  ValueListenable<Duration> get length;
  Stream<void> get finished;
}

enum QueueRepeat { off, all, one }

/// The queue, and what happens at the end of each song.
class Player {
  Player(this.output, this._store, {Random? random})
    : _random = random ?? Random() {
    output.finished.listen((_) => _finished());
    output.position.addListener(_savePositionSometimes);
    output.playing.addListener(() {
      if (!output.playing.value) savePosition();
    });
  }

  final AudioOutput output;
  final Store _store;
  final Random _random;

  final current = ValueNotifier<Song?>(null);
  final shuffle = ValueNotifier(false);
  final repeat = ValueNotifier(QueueRepeat.off);

  /// Something to tell the user, such as a file that would not open.
  final message = ValueNotifier<String?>(null);

  List<Song> _list = const [];
  List<Song> _queue = const [];
  int _at = 0;
  int _load = 0;
  int _failures = 0;
  bool _opened = false;
  Duration _saved = Duration.zero;

  /// Plays [list], starting at [first] or, when shuffling, anywhere.
  Future<void> playList(List<Song> list, {Song? first, bool? shuffled}) async {
    if (list.isEmpty) return;
    if (shuffled != null) shuffle.value = shuffled;
    _list = List.of(list);
    _failures = 0;
    _arrange(first);
    _saveQueue();
    await _open(play: true);
  }

  void _arrange(Song? first) {
    _queue = List.of(_list);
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
    await _open(play: true);
  }

  Future<void> next() => _step(1);

  /// Starts the song again when it is more than a few seconds in.
  Future<void> previous() => output.position.value > const Duration(seconds: 4)
      ? output.seek(Duration.zero)
      : _step(-1);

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
    if (_list.isNotEmpty) _arrange(current.value);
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
    current.value = song;
    for (final uri in [song.uri, ?song.spareUri]) {
      try {
        await output.load(uri, at);
        if (load != _load) return; // Another song was chosen meanwhile.
        _failures = 0;
        _opened = true;
        _writePosition(song, at);
        if (play) await output.play();
        return;
      } catch (e) {
        if (load != _load) return;
        debugPrint('Cannot open ${song.path}: $e');
      }
    }
    if (!play) return;
    _failures++;
    if (_failures >= 3 || _queue.length == 1) {
      message.value = _failures >= 3
          ? 'Songs are not opening. Check that the folder is still there.'
          : 'Could not open "${song.details.title}".';
      await output.pause();
      return;
    }
    message.value =
        'Could not open "${song.details.title}". Skipped to the next song.';
    await _step(1);
  }

  /// Shows edited details without interrupting the music.
  void refresh(Song Function(Song) latest) {
    _list = [for (final s in _list) latest(s)];
    _queue = [for (final s in _queue) latest(s)];
    if (current.value case final song?) current.value = latest(song);
  }

  void _savePositionSometimes() {
    if ((output.position.value - _saved).abs() > const Duration(seconds: 5)) {
      savePosition();
    }
  }

  void savePosition() {
    final song = current.value;
    if (song == null) return;
    // While a song is opening, the position still belongs to the one before.
    if (_opened) _writePosition(song, output.position.value);
  }

  void _writePosition(Song song, Duration at) {
    _saved = at;
    _store.write('position', {'key': song.key, 'ms': at.inMilliseconds});
  }

  void _saveQueue() {
    _saveSettings();
    _store.write('queue', [for (final s in _list) s.key]);
  }

  void _saveSettings() => _store.write('player', {
    'shuffle': shuffle.value,
    'repeat': repeat.value.name,
  });

  /// Brings back the last song and position, paused.
  Future<void> restore(Iterable<Song> songs) async {
    final settings = await _store.read('player');
    final position = await _store.read('position');
    final queue = await _store.read('queue');
    if (current.value != null) return; // He has already started a song.
    if (settings is Map) {
      shuffle.value = settings['shuffle'] == true;
      repeat.value =
          QueueRepeat.values.asNameMap()[settings['repeat']] ?? QueueRepeat.off;
    }
    if (position is! Map) return;
    final byKey = {for (final s in songs) s.key: s};
    final song = byKey[position['key']];
    if (song == null) return;
    _list = [for (final key in queue as List? ?? const []) ?byKey[key]];
    if (!_list.contains(song)) _list = [song];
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
    final d = song.details;
    mediaItem.add(
      MediaItem(
        id: song.key,
        title: d.title,
        artist: d.singers.isEmpty ? null : d.singers.join(', '),
        album: d.film ?? d.folder,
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
