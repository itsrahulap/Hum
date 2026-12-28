import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'library.dart';
import 'models.dart';

const _channel = MethodChannel('hum/media');

Future<bool> allowAudio() async => await _channel.invokeMethod<bool>('permission') ?? false;

Future<List<Song>> scanPhone() async {
  final found = await _channel.invokeListMethod<Map<Object?, Object?>>('scan') ?? [];
  return [
    for (final m in found)
      Song(
        uri: m['uri']! as String,
        title: m['title']! as String,
        artist: m['artist']! as String,
        durationMs: m['durationMs']! as int,
        added: DateTime.fromMillisecondsSinceEpoch(m['addedMs']! as int),
        folder: m['folder'] as String? ?? '',
      ),
  ];
}

Future<Song> saveToMusic(String path, String fileName, {required String title, required String mimeType}) async {
  final saved = (await _channel.invokeMapMethod<String, Object?>('save', {
    'path': path,
    'fileName': fileName,
    'title': title,
    'mimeType': mimeType,
  }))!;
  return Song(
    uri: saved['uri']! as String,
    title: saved['title']! as String,
    artist: saved['artist']! as String,
    durationMs: saved['durationMs']! as int,
    added: DateTime.now(),
    saved: true,
    folder: 'Music/Hum/',
  );
}

Future<void> updateWidget(String title, String artist, bool playing) async {
  try {
    await _channel.invokeMethod<void>('widget', {'title': title, 'artist': artist, 'playing': playing});
  } on MissingPluginException catch (e) {
    debugPrint('widget not updated: $e');
  }
}

Future<void> exportBackup(String fileName, String json) =>
    _channel.invokeMethod<void>('exportBackup', {'fileName': fileName, 'json': json});

Future<String?> pickBackup() => _channel.invokeMethod<String>('pickBackup');

Future<List<String>> deleteFromPhone(List<String> uris) async =>
    await _channel.invokeListMethod<String>('delete', {'uris': uris}) ?? [];

Future<String> writeTags(String uri, {required String title, String? artist}) async =>
    await _channel.invokeMethod<String>('writeTags', {'uri': uri, 'title': title, 'artist': artist}) ?? 'failed';

Future<int?> scanIntoLibrary() async {
  if (!await allowAudio()) return null;
  return library.addSongs(await scanPhone());
}

class SongArt extends ImageProvider<SongArt> {
  const SongArt(this.uri, this.size);
  final String uri;
  final int size;
  static final missing = <String>{};

  @override
  Future<SongArt> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(SongArt key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      final bytes = (await _channel.invokeMethod<Uint8List>('art', {'uri': uri, 'size': size}))!;
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } catch (_) {
      missing.add(uri);
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is SongArt && other.uri == uri && other.size == size;

  @override
  int get hashCode => Object.hash(uri, size);
}
