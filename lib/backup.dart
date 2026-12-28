import 'dart:convert';
import 'dart:math';

import 'library.dart';
import 'models.dart';

typedef _Ref = ({String title, String artist, int durationMs});

Map<String, Object> _write(Song s) => {'title': s.title, 'artist': s.artist, 'durationMs': s.durationMs};

_Ref _read(Object? value) {
  if (value case {'title': String title, 'artist': String artist, 'durationMs': int durationMs}) {
    return (title: title, artist: artist, durationMs: durationMs);
  }
  throw const FormatException('bad song');
}

String makeBackup(Library library) => jsonEncode({
  'hum': 1,
  'liked': [for (final s in library.liked) _write(s)],
  'playlists': [
    for (final p in library.playlists) {'name': p.name, 'songs': library.songsOf(p).map(_write).toList()},
  ],
  'plays': [
    for (final s in library.songs)
      if (s.plays > 0) {..._write(s), 'plays': s.plays, 'lastPlayed': ?s.lastPlayed?.toIso8601String()},
  ],
  'settings': {
    'look': library.look,
    'skipSilence': library.skipSilence,
    'hideShort': library.hideShort,
    'hiddenFolders': library.hiddenFolders.toList(),
    'eqOn': library.eqOn,
    'eqGains': library.eqGains,
  },
});

Future<({int matched, int total})> restoreBackup(Library library, String text) async {
  final data = jsonDecode(text);
  if (data case {
    'hum': 1,
    'liked': List liked,
    'playlists': List playlists,
    'settings': {
      'look': String look,
      'skipSilence': bool skipSilence,
      'hideShort': bool hideShort,
      'hiddenFolders': List folders,
      'eqOn': bool eqOn,
      'eqGains': List gains,
    },
  }) {
    final likes = liked.map(_read).toList();
    final lists = [
      for (final p in playlists)
        if (p case {'name': String name, 'songs': List songs})
          (name: name, songs: songs.map(_read).toList())
        else
          throw const FormatException('bad playlist'),
    ];
    final history = data['plays'] ?? const [];
    if (history is! List) throw const FormatException('bad play history');
    final plays = [
      for (final p in history)
        if (p case {'plays': int count, 'lastPlayed': String at})
          (ref: _read(p), count: count, at: DateTime.parse(at))
        else
          throw const FormatException('bad play history'),
    ];
    if (folders.any((f) => f is! String)) throw const FormatException('bad folder');
    if (gains.any((g) => g is! num)) throw const FormatException('bad equalizer');

    String key(String title, String artist) => '${title.trim().toLowerCase()}\n${artist.trim().toLowerCase()}';
    final byName = <String, List<Song>>{};
    for (final s in library.songs) {
      byName.putIfAbsent(key(s.title, s.artist), () => []).add(s);
    }
    final found = <_Ref, Song?>{};
    Song? match(_Ref ref) => found.putIfAbsent(ref, () {
      int gap(Song s) => (s.durationMs - ref.durationMs).abs();
      final close = [...?byName[key(ref.title, ref.artist)]?.where((s) => gap(s) <= 2000)]
        ..sort((a, b) => gap(a) - gap(b));
      return close.firstOrNull;
    });

    for (final ref in likes) {
      match(ref)?.liked = true;
    }
    for (final entry in plays) {
      final song = match(entry.ref);
      if (song == null) continue;
      song.plays = max(song.plays, entry.count);
      if (song.lastPlayed?.isBefore(entry.at) ?? true) song.lastPlayed = entry.at;
    }
    final now = DateTime.now().microsecondsSinceEpoch;
    for (final (i, list) in lists.indexed) {
      var target = library.playlists.where((p) => p.name == list.name).firstOrNull;
      if (target == null) library.playlists.add(target = Playlist(id: '$now$i', name: list.name));
      for (final ref in list.songs) {
        final song = match(ref);
        if (song != null && !target.songIds.contains(song.id)) target.songIds.add(song.id);
      }
    }
    library
      ..look = look
      ..skipSilence = skipSilence
      ..hideShort = hideShort
      ..eqOn = eqOn
      ..eqGains = [for (final g in gains) (g as num).toDouble()]
      ..hiddenFolders.addAll(folders.cast<String>());
    await library.save();
    return (matched: found.values.nonNulls.length, total: found.length);
  }
  throw const FormatException('not a Hum backup');
}
