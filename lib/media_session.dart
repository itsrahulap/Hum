import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import 'library.dart';
import 'media.dart';
import 'player.dart';

Future<void> startMediaSession() => AudioService.init(
  builder: HumHandler.new,
  config: const AudioServiceConfig(
    androidNotificationChannelId: 'com.rahul.hum.playback',
    androidNotificationChannelName: 'Playback',
    androidNotificationOngoing: true,
    androidNotificationIcon: 'drawable/ic_stat_hum',
    artDownscaleWidth: 512,
    artDownscaleHeight: 512,
  ),
);

class HumHandler extends BaseAudioHandler with SeekHandler {
  HumHandler() {
    player.addListener(_publish);
    library.addListener(_publish);
    player.audio.playbackEventStream.listen((_) => _publish(), onError: (Object _, StackTrace _) {});
    player.audio.durationStream.listen((_) => _publish());
    player.audio.sequenceStream.listen((s) => queue.add([for (final source in s) source.tag as MediaItem]));
    _publish();
  }

  String _shown = '';

  void _publish() {
    final audio = player.audio;
    final tag = audio.sequenceState.currentSource?.tag as MediaItem?;
    final song = tag == null ? null : library.song(tag.id);
    final playing = player.playing;
    if (tag != null && song != null) {
      final item = tag.copyWith(title: song.title, artist: song.artist, duration: audio.duration ?? song.duration);
      final old = mediaItem.value;
      if (old?.id != item.id ||
          old?.title != item.title ||
          old?.artist != item.artist ||
          old?.duration != item.duration) {
        mediaItem.add(item);
      }
      final shown = '${song.title}\n${song.artist}\n$playing';
      if (shown != _shown) {
        _shown = shown;
        unawaited(updateWidget(song.title, song.artist, playing));
      }
    }
    final liked = song?.liked ?? false;
    final shuffle = player.shuffle;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.custom(
            androidIcon: liked ? 'drawable/ic_liked' : 'drawable/ic_like',
            label: liked ? 'Unlike' : 'Like',
            name: 'like',
          ),
          MediaControl.custom(
            androidIcon: shuffle ? 'drawable/ic_shuffle_on' : 'drawable/ic_shuffle',
            label: shuffle ? 'Shuffle off' : 'Shuffle on',
            name: 'shuffle',
          ),
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
        processingState: player.error != null
            ? AudioProcessingState.error
            : switch (audio.processingState) {
                ProcessingState.idle => AudioProcessingState.idle,
                ProcessingState.loading => AudioProcessingState.loading,
                ProcessingState.buffering => AudioProcessingState.buffering,
                ProcessingState.ready => AudioProcessingState.ready,
                ProcessingState.completed => AudioProcessingState.completed,
              },
        playing: playing,
        updatePosition: audio.position,
        bufferedPosition: audio.bufferedPosition,
        speed: audio.speed,
        queueIndex: audio.currentIndex,
        repeatMode: switch (player.repeat) {
          LoopMode.off => AudioServiceRepeatMode.none,
          LoopMode.one => AudioServiceRepeatMode.one,
          LoopMode.all => AudioServiceRepeatMode.all,
        },
        shuffleMode: shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
      ),
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.audio.pause();

  @override
  Future<void> stop() => player.audio.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() => player.next();

  @override
  Future<void> skipToPrevious() => player.previous();

  @override
  Future<void> skipToQueueItem(int index) => player.jumpTo(index);

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) => player.audio.setLoopMode(switch (repeatMode) {
    AudioServiceRepeatMode.none => LoopMode.off,
    AudioServiceRepeatMode.one => LoopMode.one,
    AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => LoopMode.all,
  });

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) =>
      player.setShuffle(shuffleMode != AudioServiceShuffleMode.none);

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
    if (name == 'shuffle') return player.setShuffle(!player.shuffle);
    final song = player.current;
    if (name == 'like' && song != null) await library.toggleLike(song);
  }
}
