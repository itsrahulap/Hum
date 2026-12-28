import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'library.dart';
import 'models.dart';
import 'plays.dart';

const _playError = 'Could not play this song.';

class _QueueOrder extends DefaultShuffleOrder {
  int? after;

  @override
  void insert(int index, int count) {
    super.insert(index, count);
    final added = List.generate(count, (i) => index + i);
    indices.removeWhere(added.contains);
    final current = after;
    indices.insertAll(current == null ? indices.length : indices.indexOf(current) + 1, added);
  }
}

class Player extends ChangeNotifier {
  final equalizer = AndroidEqualizer();
  late final audio = AudioPlayer(audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]));
  final List<Song> queue = [];
  String from = '';
  Duration? sleepFor;
  bool sleepAtEnd = false;
  String? error;
  Timer? _sleep;
  _QueueOrder _shuffleOrder = _QueueOrder();
  int _fade = 0;
  File? _resume;
  String _saved = '';
  Future<void> _saving = Future.value();

  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    audio.currentIndexStream.listen((_) => notifyListeners());
    audio.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.ready) error = null;
      if (s.processingState == ProcessingState.completed) sleepAtEnd = false;
      notifyListeners();
    });
    audio.shuffleModeEnabledStream.listen((_) => notifyListeners());
    audio.loopModeStream.listen((_) => notifyListeners());
    audio.speedStream.listen((_) => notifyListeners());
    audio.positionDiscontinuityStream.listen((d) {
      if (sleepAtEnd && d.reason == PositionDiscontinuityReason.autoAdvance) {
        sleepAtEnd = false;
        audio.pause();
        notifyListeners();
      }
    });
    audio.errorStream.listen((_) {
      error = _playError;
      notifyListeners();
    });
    audio.positionStream.map((p) => p.inSeconds ~/ 5).distinct().listen((_) => _remember());
    final counter = PlayCounter();
    audio.positionStream.listen((at) {
      final song = current;
      if (song != null && playing && counter.tick(song.id, at, duration)) unawaited(library.played(song));
    });
  }

  Future<void> restore(File file) async {
    try {
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final ids = (j['ids'] as List).cast<String>();
        final songs = [for (final id in ids) ?library.song(id)];
        final last = songs.indexWhere((s) => s.id == j['id']);
        if (queue.isEmpty && songs.isNotEmpty) {
          await playAll(
            songs,
            start: last < 0 ? 0 : last,
            at: Duration(seconds: last < 0 ? 0 : j['seconds'] as int),
            from: j['from'] as String,
            play: false,
          );
        }
      }
    } catch (e) {
      debugPrint('resume unreadable: $e');
    }
    _resume = file;
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    _remember();
  }

  void _remember() {
    final file = _resume;
    final song = current;
    if (file == null || song == null) return;
    final data = jsonEncode({
      'ids': [for (final s in queue) s.id],
      'id': song.id,
      'seconds': audio.position.inSeconds,
      'from': from,
    });
    if (data == _saved) return;
    _saved = data;
    _saving = _saving
        .then((_) async {
          final tmp = File('${file.path}.tmp');
          await tmp.writeAsString(data, flush: true);
          await tmp.rename(file.path);
        })
        .catchError((Object e) => debugPrint('resume not saved: $e'));
  }

  Song? get current {
    final i = audio.currentIndex;
    return i == null || i >= queue.length ? null : queue[i];
  }

  int get index => audio.currentIndex ?? 0;
  bool get playing => audio.playing && audio.processingState != ProcessingState.completed;
  bool get shuffle => audio.shuffleModeEnabled;
  LoopMode get repeat => audio.loopMode;
  Stream<Duration> get position => audio.positionStream;
  Duration get duration => audio.duration ?? current?.duration ?? Duration.zero;

  List<int> get order => shuffle && audio.effectiveIndices.length == queue.length
      ? audio.effectiveIndices
      : List.generate(queue.length, (i) => i);
  List<int> get upcoming {
    final all = order;
    return all.sublist(all.indexOf(index) + 1);
  }

  AudioSource _source(Song s) => AudioSource.uri(
    Uri.parse(s.uri),
    tag: MediaItem(
      id: s.id,
      title: s.title,
      artist: s.artist,
      duration: s.duration,
      artUri: s.uri.startsWith('content:') ? Uri.parse(s.uri) : null,
      extras: const {'loadThumbnailUri': 'yes'},
    ),
  );

  Future<void> playAll(
    List<Song> songs, {
    int start = 0,
    bool? shuffled,
    String from = 'Songs',
    Duration at = Duration.zero,
    bool play = true,
  }) async {
    if (songs.isEmpty) return;
    error = null;
    this.from = from;
    queue
      ..clear()
      ..addAll(songs);
    try {
      if (shuffled != null) await audio.setShuffleModeEnabled(shuffled);
      await audio.setAudioSources(
        [for (final s in queue) _source(s)],
        initialIndex: start,
        initialPosition: at,
        shuffleOrder: _shuffleOrder = _QueueOrder(),
      );
      if (shuffled == true) await audio.shuffle();
      if (play) unawaited(audio.play());
    } catch (e) {
      if (e is! PlayerInterruptedException) error = _playError;
    }
    notifyListeners();
  }

  Future<void> shuffleAll(List<Song> songs, {required String from}) =>
      playAll(songs, start: Random().nextInt(songs.length), shuffled: true, from: from);

  Future<void> toggle() => playing ? audio.pause() : play();

  Future<void> play() async {
    if (audio.processingState == ProcessingState.completed) {
      await audio.seek(Duration.zero, index: order.firstOrNull ?? 0);
    }
    unawaited(audio.play());
  }

  Future<void> next() => audio.seekToNext();
  Future<void> previous() => audio.position > const Duration(seconds: 3) || !audio.hasPrevious
      ? audio.seek(Duration.zero)
      : audio.seekToPrevious();
  Future<void> seek(Duration to) => audio.seek(to);
  Future<void> jumpTo(int i) async {
    await audio.seek(Duration.zero, index: i);
    unawaited(audio.play());
  }

  Future<void> setShuffle(bool on) async {
    if (on) await audio.shuffle();
    await audio.setShuffleModeEnabled(on);
  }

  Future<void> setSpeed(double speed) async {
    await library.setSpeed(speed);
    await audio.setSpeed(speed);
  }

  Future<void> cycleRepeat() => audio.setLoopMode(switch (repeat) {
    LoopMode.off => LoopMode.all,
    LoopMode.all => LoopMode.one,
    LoopMode.one => LoopMode.off,
  });

  Future<void> cycleMode() async {
    if (shuffle) {
      await audio.setShuffleModeEnabled(false);
      return audio.setLoopMode(LoopMode.off);
    }
    if (repeat == LoopMode.off) return audio.setLoopMode(LoopMode.all);
    if (repeat == LoopMode.all) return audio.setLoopMode(LoopMode.one);
    await audio.setLoopMode(LoopMode.all);
    await audio.shuffle();
    await audio.setShuffleModeEnabled(true);
  }

  Future<void> playNext(Song s) async {
    if (queue.isEmpty) return playAll([s]);
    final at = index + 1;
    queue.insert(at, s);
    _shuffleOrder.after = index;
    await audio.insertAudioSource(at, _source(s));
    notifyListeners();
  }

  Future<void> addToQueue(Song s) async {
    if (queue.isEmpty) return playAll([s]);
    queue.add(s);
    _shuffleOrder.after = null;
    await audio.addAudioSource(_source(s));
    notifyListeners();
  }

  Future<void> move(int from, int to) async {
    queue.insert(to, queue.removeAt(from));
    await audio.moveAudioSource(from, to);
    notifyListeners();
  }

  Future<void> removeAt(int i) async {
    queue.removeAt(i);
    await audio.removeAudioSourceAt(i);
    notifyListeners();
  }

  Future<void> clearUpcoming() async {
    for (final i in [...upcoming]..sort((a, b) => b - a)) {
      await removeAt(i);
    }
  }

  Future<void> forget(Song s) async {
    for (var i = queue.length - 1; i >= 0; i--) {
      if (queue[i].id == s.id) await removeAt(i);
    }
  }

  Future<void> setSkipSilence(bool value) => audio.setSkipSilenceEnabled(value);

  Future<void> restoreEqualizer() async {
    await equalizer.setEnabled(library.eqOn);
    unawaited(
      equalizer.parameters
          .then((p) => setGains(p, library.eqGains))
          .catchError((Object e) => debugPrint('equalizer not restored: $e')),
    );
  }

  Future<void> setGains(AndroidEqualizerParameters p, List<double> gains) async {
    for (var i = 0; i < min(p.bands.length, gains.length); i++) {
      await p.bands[i].setGain(gains[i].clamp(p.minDecibels, p.maxDecibels));
    }
  }

  void setSleep(Duration? after, {bool endOfSong = false}) {
    _sleep?.cancel();
    _fade++;
    audio.setVolume(1);
    sleepFor = after;
    sleepAtEnd = endOfSong;
    if (after != null) _sleep = Timer(after, _fadeOut);
    notifyListeners();
  }

  Future<void> _fadeOut() async {
    final mine = ++_fade;
    for (var v = 9; v >= 0 && mine == _fade; v--) {
      await audio.setVolume(v / 10);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (mine != _fade) return;
    await audio.pause();
    await audio.setVolume(1);
    sleepFor = null;
    notifyListeners();
  }
}

final player = Player();
