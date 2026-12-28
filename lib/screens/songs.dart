import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../media.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'folders.dart';
import 'selection.dart';

class Songs extends StatefulWidget {
  const Songs({super.key});
  @override
  State<Songs> createState() => _SongsState();
}

class _SongsState extends State<Songs> {
  int _sort = 0;
  bool _scanning = false;

  int _compareText(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

  List<Song> _sorted(List<Song> all) => switch (_sort) {
    1 => all.toList()..sort((a, b) => _compareText(a.title, b.title)),
    2 =>
      all.toList()..sort((a, b) {
        final artist = _compareText(a.artist, b.artist);
        return artist != 0 ? artist : _compareText(a.title, b.title);
      }),
    3 => recentFirst(all.where((s) => s.saved)),
    _ => recentFirst(all),
  };

  Future<void> _scan() async {
    setState(() => _scanning = true);
    String message;
    try {
      final added = await scanIntoLibrary();
      message = added == null
          ? 'Allow music access to find songs on this phone.'
          : added == 0
          ? 'No new songs found.'
          : 'Added ${songCount(added)}.';
    } catch (e) {
      debugPrint('scan failed: $e');
      message = 'Could not scan this phone. Try again.';
    }
    if (!mounted) return;
    toast(context, message);
    setState(() => _scanning = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, songsSelection]),
    builder: (context, _) {
      final all = library.visible;
      final songs = _sorted(all);
      return HeroScaffold(
        header: Header(
          'Songs',
          subtitle: all.isEmpty ? songCount(0) : '${songCount(all.length)}, ${totalTime(all)}',
          action: Press(
            child: IconButton(
              tooltip: 'Scan phone for music',
              onPressed: _scanning ? null : _scan,
              icon: _scanning
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: skin.onHero),
                    )
                  : Icon(Icons.refresh_rounded, color: skin.onHero),
            ),
          ),
        ),
        body: library.songs.isEmpty
            ? Empty(
                Icons.music_note_rounded,
                'No songs yet',
                'Find the music already on this phone, or save new audio with the button below.',
                action: 'Scan this phone',
                onAction: _scanning ? null : _scan,
              )
            : Column(
                children: [
                  const SizedBox(height: 22),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Pills(
                      const ['Recent', 'A to Z', 'Artist', 'Saved', 'Folders'],
                      selected: _sort,
                      onSelected: (i) {
                        songsSelection.clear();
                        setState(() => _sort = i);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: all.isEmpty
                        ? const Empty(
                            Icons.visibility_off_rounded,
                            'Everything is hidden',
                            'Change what is hidden in Settings.',
                          )
                        : songs.isEmpty
                        ? const Empty(
                            Icons.download_rounded,
                            'Nothing saved yet',
                            'Audio you save from a link shows up here.',
                          )
                        : _sort == 4
                        ? FolderList(songs)
                        : ListView.builder(
                            key: ValueKey(_sort),
                            padding: const EdgeInsets.only(bottom: 12),
                            itemCount: songs.length,
                            itemBuilder: (_, i) => SongRow(
                              songs[i],
                              selection: songsSelection,
                              onTap: () => player.playAll(songs, start: i, from: 'Songs'),
                            ),
                          ),
                  ),
                  if (songsSelection.active) SelectionBar(songsSelection, songs),
                ],
              ),
      );
    },
  );
}
