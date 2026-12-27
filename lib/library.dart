import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'models.dart';

class Library extends ChangeNotifier {
  Library([this._file]);

  final File? _file;
  final List<Song> songs = [];
  final List<Playlist> playlists = [];
  String look = 'pine';
  bool skipSilence = false;
  bool onboarded = false;
  Future<void> _writing = Future.value();

  Future<void> load() async {
    final file = _file;
    if (file == null || !await file.exists()) return;
    try {
      final j = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final loadedSongs = [for (final s in j['songs'] as List) Song.fromJson(s as Map<String, dynamic>)];
      final loadedPlaylists = [for (final p in j['playlists'] as List) Playlist.fromJson(p as Map<String, dynamic>)];
      songs.addAll(loadedSongs);
      playlists.addAll(loadedPlaylists);
      look = j['look'] as String;
      skipSilence = j['skipSilence'] as bool;
      onboarded = j['onboarded'] as bool;
    } catch (e) {
      debugPrint('library unreadable: $e');
      await file.copy('${file.path}.broken');
    }
  }

  Future<void> _save() {
    notifyListeners();
    final file = _file;
    if (file == null) return Future.value();
    final data = jsonEncode({
      'songs': songs,
      'playlists': playlists,
      'look': look,
      'skipSilence': skipSilence,
      'onboarded': onboarded,
    });
    final next = _writing.then((_) async {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(data, flush: true);
      await tmp.rename(file.path);
    });
    _writing = next.catchError((Object e) => debugPrint('save failed: $e'));
    return next;
  }

  Song? song(String id) => songs.where((s) => s.id == id).firstOrNull;
  Playlist? playlist(String id) => playlists.where((p) => p.id == id).firstOrNull;
  List<Song> songsOf(Playlist p) => [for (final id in p.songIds) ?song(id)];
  List<Song> get liked => songs.where((s) => s.liked).toList();
  int get savedCount => songs.where((s) => s.saved).length;

  List<Song> search(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty
        ? []
        : songs.where((s) => s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q)).toList();
  }

  Future<int> addSongs(Iterable<Song> found) {
    final known = {for (final s in songs) s.id};
    final fresh = [
      for (final s in found)
        if (known.add(s.id)) s,
    ];
    songs.insertAll(0, fresh);
    return _save().then((_) => fresh.length);
  }

  Future<void> editSong(Song s, {required String title, required String artist}) {
    s.title = title;
    s.artist = artist;
    return _save();
  }

  Future<void> removeSong(Song s) {
    songs.remove(s);
    for (final p in playlists) {
      p.songIds.remove(s.id);
    }
    return _save();
  }

  Future<void> toggleLike(Song s) {
    s.liked = !s.liked;
    return _save();
  }

  Future<Playlist> createPlaylist(String name) async {
    final p = Playlist(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name);
    playlists.add(p);
    await _save();
    return p;
  }

  Future<void> renamePlaylist(Playlist p, String name) {
    p.name = name;
    return _save();
  }

  Future<void> deletePlaylist(Playlist p) {
    playlists.remove(p);
    return _save();
  }

  Future<void> addToPlaylist(Playlist p, Iterable<Song> added) {
    for (final s in added) {
      if (!p.songIds.contains(s.id)) p.songIds.add(s.id);
    }
    return _save();
  }

  Future<void> removeFromPlaylist(Playlist p, Song s) {
    p.songIds.remove(s.id);
    return _save();
  }

  Future<void> movePlaylistSong(Playlist p, int from, int to) {
    p.songIds.insert(to, p.songIds.removeAt(from));
    return _save();
  }

  Future<void> setLook(String value) {
    look = value;
    return _save();
  }

  Future<void> setSkipSilence(bool value) {
    skipSilence = value;
    return _save();
  }

  Future<void> setOnboarded() {
    onboarded = true;
    return _save();
  }
}

late Library library;
