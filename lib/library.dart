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
  bool eqOn = false;
  List<double> eqGains = [];
  bool hideShort = true;
  double speed = 1;
  final Set<String> hiddenFolders = {};
  Future<void> _writing = Future.value();
  final ValueNotifier<int> playCount = ValueNotifier(0);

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
      eqOn = j['eqOn'] as bool? ?? false;
      eqGains = [for (final g in j['eqGains'] as List? ?? []) (g as num).toDouble()];
      hideShort = j['hideShort'] as bool? ?? false;
      speed = (j['speed'] as num? ?? 1).toDouble().clamp(0.5, 2);
      hiddenFolders.addAll((j['hiddenFolders'] as List? ?? []).cast<String>());
    } catch (e) {
      debugPrint('library unreadable: $e');
      await file.copy('${file.path}.broken');
    }
  }

  Future<void> _save() {
    notifyListeners();
    return _persist();
  }

  Future<void> _persist() {
    final file = _file;
    if (file == null) return Future.value();
    final data = jsonEncode({
      'songs': songs,
      'playlists': playlists,
      'look': look,
      'skipSilence': skipSilence,
      'onboarded': onboarded,
      'eqOn': eqOn,
      'eqGains': eqGains,
      'hideShort': hideShort,
      'speed': speed,
      'hiddenFolders': hiddenFolders.toList(),
    });
    final next = _writing.then((_) async {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(data, flush: true);
      await tmp.rename(file.path);
    });
    _writing = next.catchError((Object e) => debugPrint('save failed: $e'));
    return next;
  }

  List<Song> get visible => songs
      .where((s) => !(hideShort && s.durationMs > 0 && s.durationMs < 30000) && !hiddenFolders.contains(s.folder))
      .toList();

  Future<void> save() => _save();

  Future<void> setHideShort(bool value) {
    hideShort = value;
    return _save();
  }

  Future<void> setFolderHidden(String folder, bool hidden) {
    hidden ? hiddenFolders.add(folder) : hiddenFolders.remove(folder);
    return _save();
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
        : visible.where((s) => s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q)).toList();
  }

  Future<int> addSongs(Iterable<Song> found) {
    final known = {for (final s in songs) s.id: s};
    final fresh = <Song>[];
    for (final s in found) {
      final old = known[s.id];
      if (old == null) {
        fresh.add(known[s.id] = s);
      } else if (s.folder.isNotEmpty) {
        old.folder = s.folder;
      }
    }
    songs.insertAll(0, fresh);
    return _save().then((_) => fresh.length);
  }

  Future<void> editSong(Song s, {required String title, required String artist}) {
    s.title = title;
    s.artist = artist;
    return _save();
  }

  Future<void> removeSongs(Iterable<Song> gone) {
    final ids = {for (final s in gone) s.id};
    songs.removeWhere((s) => ids.contains(s.id));
    for (final p in playlists) {
      p.songIds.removeWhere(ids.contains);
    }
    return _save();
  }

  Future<void> like(List<Song> chosen) {
    final on = !chosen.every((s) => s.liked);
    for (final s in chosen) {
      s.liked = on;
    }
    return _save();
  }

  Future<void> played(Song s) {
    s.plays++;
    s.lastPlayed = DateTime.now();
    playCount.value++;
    return _persist();
  }

  List<Song> get recentlyPlayed =>
      (visible.where((s) => s.lastPlayed != null).toList()..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!)))
          .take(50)
          .toList();

  List<Song> get mostPlayed {
    final found = visible.where((s) => s.plays > 0).toList()
      ..sort((a, b) => b.plays != a.plays ? b.plays - a.plays : a.title.compareTo(b.title));
    return found.take(50).toList();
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

  Future<void> removeFromPlaylist(Playlist p, Iterable<Song> gone) {
    final ids = {for (final s in gone) s.id};
    p.songIds.removeWhere(ids.contains);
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

  Future<void> setSpeed(double value) {
    speed = value;
    return _save();
  }

  Future<void> setSkipSilence(bool value) {
    skipSilence = value;
    return _save();
  }

  Future<void> setEqualizer({bool? on, List<double>? gains}) {
    eqOn = on ?? eqOn;
    eqGains = gains ?? eqGains;
    return _save();
  }

  Future<void> setOnboarded() {
    onboarded = true;
    return _save();
  }
}

late Library library;
