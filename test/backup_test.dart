import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hum/backup.dart';
import 'package:hum/library.dart';
import 'package:hum/models.dart';

Song _song(String uri, String title, int ms) =>
    Song(uri: uri, title: title, artist: 'B', durationMs: ms, added: DateTime(2026));

void main() {
  test('restore matches songs across phones, merges, and rejects bad files untouched', () async {
    final old = Library();
    final a = _song('content://1', 'A', 60000);
    final gone = _song('content://2', 'Gone', 60000);
    await old.addSongs([a, gone]);
    await old.toggleLike(a);
    await old.played(a);
    await old.addToPlaylist(await old.createPlaylist('Drive'), [a, gone]);
    final backup = makeBackup(old);

    final phone = Library();
    final same = _song('content://9', 'a ', 61000);
    final other = _song('content://8', 'A', 90000);
    await phone.addSongs([same, other]);
    await phone.addToPlaylist(await phone.createPlaylist('Drive'), [other]);

    await expectLater(restoreBackup(phone, '{broken'), throwsFormatException);
    await expectLater(restoreBackup(phone, backup.replaceFirst('"name":"Drive"', '"name":1')), throwsFormatException);
    expect(same.liked, isFalse);

    expect(await restoreBackup(phone, backup), (matched: 1, total: 2));
    expect(same.liked, isTrue);
    expect(other.liked, isFalse);
    expect([same.plays, same.lastPlayed, other.plays], [1, a.lastPlayed, 0]);
    final plain = jsonDecode(backup) as Map<String, dynamic>..remove('plays');
    await restoreBackup(phone, jsonEncode(plain));
    expect(same.plays, 1);
    expect(phone.playlists.single.songIds, [other.id, same.id]);
  });
}
