import 'dart:io';

import 'package:hum/library.dart';
import 'package:hum/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('library survives a reload and keeps a copy of an unreadable file', () async {
    final dir = await Directory.systemTemp.createTemp();
    final file = File('${dir.path}/library.json');
    final library = Library(file);
    final song = Song(uri: 'content://a', title: 'A', artist: 'B', durationMs: 1000, added: DateTime(2026));
    expect(await library.addSongs([song, song]), 1);
    final playlist = await library.createPlaylist('Drive');
    await library.addToPlaylist(playlist, [song]);

    final reloaded = Library(file);
    await reloaded.load();
    expect(reloaded.songsOf(reloaded.playlists.single).single.title, 'A');
    await reloaded.removeSongs([reloaded.songs.single]);
    expect(reloaded.playlists.single.songIds, isEmpty);

    final kept = Song(uri: 'content://k', title: 'K', artist: 'B', durationMs: 60000, added: DateTime(2026));
    await reloaded.addSongs([kept]);
    await reloaded.played(kept);
    final again = Library(file);
    await again.load();
    expect([again.songs.single.plays, again.mostPlayed.length, again.recentlyPlayed.length], [1, 1, 1]);

    await file.writeAsString('{broken');
    await Library(file).load();
    expect(await File('${file.path}.broken').readAsString(), '{broken');
    await dir.delete(recursive: true);
  });
}
