import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'library.dart';
import 'media.dart';

const audioTypes = {
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'flac': 'audio/flac',
  'wav': 'audio/x-wav',
  'ogg': 'audio/ogg',
  'opus': 'audio/ogg',
};

const _aliases = {'audio/mp3': 'mp3', 'audio/x-m4a': 'm4a', 'audio/wav': 'wav', 'audio/x-flac': 'flac'};

const maxBytes = 500 * 1024 * 1024;

class LinkError implements Exception {
  LinkError(this.message);

  final String message;
}

class AudioFile {
  AudioFile(this.url, this.name, this.extension, this.size);

  final Uri url;
  final String name, extension;
  final int size;
}

Uri? audioUrl(String input) {
  for (final word in input.trim().split(RegExp(r'\s+'))) {
    final url = Uri.tryParse(word.contains('://') ? word : 'https://$word');
    if (url != null && const ['http', 'https'].contains(url.scheme) && url.host.contains('.')) return url;
  }
  return null;
}

String safeFileName(String title, String extension) {
  final clean = title
      .replaceAll(RegExp(r'[\x00-\x1f\x7f/\\:*?"<>|]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[ .]+'), '');
  final short = String.fromCharCodes(clean.runes.take(60)).replaceAll(RegExp(r'[ .]+$'), '');
  return '${short.isEmpty ? 'audio' : short}.$extension';
}

Future<HttpClientResponse> _open(HttpClient client, Uri url) async {
  final request = await client.getUrl(url);
  request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
  final response = await request.close();
  if (response.statusCode != HttpStatus.ok) {
    throw LinkError('The server refused the link (error ${response.statusCode}).');
  }
  return response;
}

String? _attachmentName(HttpHeaders headers) {
  try {
    final value = headers.value('content-disposition');
    return value == null ? null : HeaderValue.parse(value).parameters['filename'];
  } on Exception {
    return null;
  }
}

Future<AudioFile> lookUp(HttpClient client, Uri url) async {
  final response = await _open(client, url);
  final type = response.headers.contentType?.mimeType;
  if (type == 'text/html') throw LinkError('That link opens a web page, not an audio file.');
  final last = response.redirects.isEmpty ? url : url.resolveUri(response.redirects.last.location);
  var name = _attachmentName(response.headers) ?? (last.pathSegments.isEmpty ? '' : last.pathSegments.last);
  final dot = name.lastIndexOf('.');
  var extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  if (audioTypes.containsKey(extension)) {
    name = name.substring(0, dot);
  } else {
    final match = _aliases[type] ?? audioTypes.entries.where((e) => e.value == type).firstOrNull?.key;
    if (match == null) throw LinkError('That link isn’t an audio file.');
    extension = match;
  }
  if (response.contentLength > maxBytes) throw LinkError('That file is larger than 500 MB.');
  return AudioFile(url, name.trim().isEmpty ? url.host : name.trim(), extension, response.contentLength);
}

String friendlyError(Object e) {
  if (e is LinkError) return e.message;
  if (e is PlatformException && e.code == 'not-audio') return 'That file has no audio this phone can play.';
  if (e is FileSystemException) return 'Check that your phone has free space, then try again.';
  return 'Check your internet connection and the link, then try again.';
}

class Download {
  Download(this.file, this.playlistId);

  final AudioFile file;
  final String? playlistId;
  int received = 0;
  bool saving = false;
  bool cancelled = false;
  String? error;
  VoidCallback? _abort;

  double? get progress => file.size <= 0 ? null : (received / file.size).clamp(0.0, 1.0);
}

class Downloads extends ChangeNotifier {
  final List<Download> jobs = [];

  int get active => jobs.where((j) => j.error == null).length;

  void start(AudioFile file, String? playlistId) {
    if (jobs.any((j) => j.file.url == file.url && j.error == null)) return;
    jobs.removeWhere((j) => j.file.url == file.url);
    final job = Download(file, playlistId);
    jobs.add(job);
    notifyListeners();
    unawaited(_run(job));
  }

  void retry(Download job) {
    jobs.remove(job);
    start(job.file, job.playlistId);
  }

  void cancel(Download job) {
    if (job.saving) return;
    job.cancelled = true;
    job._abort?.call();
    jobs.remove(job);
    notifyListeners();
  }

  Future<void> _run(Download job) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    job._abort = () => client.close(force: true);
    File? temp;
    IOSink? sink;
    try {
      final dir = await getTemporaryDirectory();
      if (job.cancelled) return;
      temp = File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.part');
      final response = await _open(client, job.file.url).timeout(const Duration(seconds: 45));
      final out = sink = temp.openWrite();
      var shown = 0;
      await out.addStream(
        response.timeout(const Duration(seconds: 45)).map((chunk) {
          job.received += chunk.length;
          if (job.received > maxBytes) throw LinkError('That file is larger than 500 MB.');
          if (job.received - shown > 64 * 1024) {
            shown = job.received;
            notifyListeners();
          }
          return chunk;
        }),
      );
      await out.close();
      sink = null;
      final written = await temp.length();
      if (written == 0 || (job.file.size > 0 && written != job.file.size)) {
        throw const HttpException('incomplete download');
      }
      if (job.cancelled) return;
      job.saving = true;
      notifyListeners();
      final song = await saveToMusic(
        temp.path,
        safeFileName(job.file.name, job.file.extension),
        title: job.file.name,
        mimeType: audioTypes[job.file.extension]!,
      );
      await library.addSongs([song]);
      final playlist = job.playlistId == null ? null : library.playlist(job.playlistId!);
      if (playlist != null) await library.addToPlaylist(playlist, [song]);
      jobs.remove(job);
    } catch (e) {
      debugPrint('download failed: $e');
      job.saving = false;
      job.error = friendlyError(e);
    } finally {
      client.close(force: true);
      try {
        await sink?.close();
        if (temp != null && await temp.exists()) await temp.delete();
      } catch (e) {
        debugPrint('temp cleanup failed: $e');
      }
      notifyListeners();
    }
  }
}

final downloads = Downloads();
