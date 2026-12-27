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
  );
}

Future<bool> deleteFromPhone(String uri) async => await _channel.invokeMethod<bool>('delete', {'uri': uri}) ?? false;

Future<int?> scanIntoLibrary() async {
  if (!await allowAudio()) return null;
  return library.addSongs(await scanPhone());
}
