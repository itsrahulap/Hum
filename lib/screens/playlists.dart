import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sheets.dart';

class PlaylistTile extends StatelessWidget {
  const PlaylistTile(this.playlist, {super.key, required this.size, required this.count, required this.onTap});
  final Playlist? playlist;
  final double size;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Press(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            playlist == null ? _LikedCover(size: size, radius: 26) : Cover(playlist!.art, size: size, radius: 26),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    playlist?.name ?? 'Liked',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style(15, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(songCount(count), maxLines: 1, style: style(13, color: skin.mute)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class Playlists extends StatelessWidget {
  const Playlists({super.key});

  Future<void> _create(BuildContext context) async {
    final name = await askName(context, title: 'New playlist');
    if (name == null) return;
    final p = await library.createPlaylist(name);
    if (context.mounted) await push(context, PlaylistPage(p));
  }

  Widget _newTile(BuildContext context, double size) => Semantics(
    button: true,
    child: Press(
      child: GestureDetector(
        onTap: () => _create(context),
        child: Align(
          alignment: Alignment.topLeft,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: skin.soft, borderRadius: BorderRadius.circular(26)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: skin.lime,
                  child: const Icon(Icons.add_rounded, color: onTint, size: 30),
                ),
                const SizedBox(height: 14),
                Text('New playlist', style: style(14, weight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final lists = <Playlist?>[null, ...library.playlists];
      return HeroScaffold(
        header: Header('Playlists', subtitle: lists.length == 1 ? '1 playlist' : '${lists.length} playlists'),
        body: LayoutBuilder(
          builder: (context, box) {
            final size = (box.maxWidth - 64) / 2;
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                mainAxisExtent: size + 10 + MediaQuery.textScalerOf(context).scale(40),
              ),
              itemCount: lists.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) return _newTile(context, size);
                final p = lists[i - 1];
                return PlaylistTile(
                  p,
                  size: size,
                  count: p == null ? library.liked.length : library.songsOf(p).length,
                  onTap: () => push(context, PlaylistPage(p)),
                );
              },
            );
          },
        ),
      );
    },
  );
}

class PlaylistPage extends StatelessWidget {
  const PlaylistPage(this.playlist, {super.key});
  final Playlist? playlist;

  String get _name => playlist?.name ?? 'Liked';

  Future<void> _rename(BuildContext context, Playlist p) async {
    final name = await askName(context, title: 'Rename playlist', initial: p.name);
    if (name != null) await library.renamePlaylist(p, name);
  }

  Future<void> _delete(BuildContext context, Playlist p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text('The songs stay on your phone.'),
        actions: [
          Press(
            child: TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          ),
          Press(
            child: TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Delete', style: TextStyle(color: danger)),
            ),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    Navigator.pop(context);
    await library.deletePlaylist(p);
  }

  void _remove(Song song) {
    final p = playlist;
    if (p == null) {
      library.toggleLike(song);
    } else {
      library.removeFromPlaylist(p, song);
    }
  }

  void _move(Playlist p, List<Song> songs, int from, int to) =>
      library.movePlaylistSong(p, p.songIds.indexOf(songs[from].id), p.songIds.indexOf(songs[to].id));

  Widget _row(List<Song> songs, int i) {
    final song = songs[i];
    final label = playlist == null ? 'Remove from Liked' : 'Remove from playlist';
    return Dismissible(
      key: ValueKey(song.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _remove(song),
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(color: danger, borderRadius: BorderRadius.circular(20)),
        child: Icon(Icons.delete_outline_rounded, color: Colors.white, semanticLabel: label),
      ),
      child: Semantics(
        customSemanticsActions: {CustomSemanticsAction(label: label): () => _remove(song)},
        child: SongRow(
          song,
          onTap: () => player.playAll(songs, start: i, from: _name),
          trailing: playlist == null ? null : DragHandle(i),
        ),
      ),
    );
  }

  Widget _repeat() => ListenableBuilder(
    listenable: player,
    builder: (_, _) {
      final mode = player.repeat;
      final on = mode != LoopMode.off;
      return Press(
        child: IconButton(
          tooltip: switch (mode) {
            LoopMode.off => 'Repeat off',
            LoopMode.all => 'Repeat all',
            LoopMode.one => 'Repeat one',
          },
          onPressed: player.cycleRepeat,
          style: IconButton.styleFrom(
            backgroundColor: on ? skin.btn : Colors.white,
            foregroundColor: on ? skin.onBtn : onTint,
            fixedSize: const Size.square(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          icon: Icon(mode == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
        ),
      );
    },
  );

  Widget _header(BuildContext context, List<Song> songs) {
    final p = playlist;
    Widget button(String label, IconData icon, Color fill, Color ink, VoidCallback? onPressed) => Expanded(
      child: Press(
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: fill,
            foregroundColor: ink,
            disabledBackgroundColor: fill.withValues(alpha: .5),
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        children: [
          Row(
            children: [
              Press(
                child: IconButton(
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                  tooltip: 'Back',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded, color: onTint),
                ),
              ),
              const Spacer(),
              if (p != null)
                Press(
                  child: PopupMenuButton<void Function()>(
                    tooltip: 'Playlist options',
                    icon: const Icon(Icons.more_vert_rounded, color: onTint),
                    onSelected: (run) => run(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: () => push(context, AddSongs(p)), child: const Text('Add songs')),
                      PopupMenuItem(value: () => _rename(context, p), child: const Text('Rename')),
                      PopupMenuItem(
                        value: () => _delete(context, p),
                        child: const Text('Delete playlist', style: TextStyle(color: danger)),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(height: 48),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              p == null ? const _LikedCover(size: 132, radius: 30) : Cover(p.art, size: 132, radius: 30),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: style(34, color: onTint, weight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      songs.isEmpty ? songCount(0) : '${songCount(songs.length)}, ${totalTime(songs)}',
                      style: style(13, color: onTint),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              button(
                'Play',
                Icons.play_arrow_rounded,
                skin.btn,
                skin.onBtn,
                songs.isEmpty ? null : () => player.playAll(songs, shuffled: false, from: _name),
              ),
              const SizedBox(width: 10),
              button(
                'Shuffle',
                Icons.shuffle_rounded,
                Colors.white,
                onTint,
                songs.isEmpty ? null : () => player.shuffleAll(songs, from: _name),
              ),
              const SizedBox(width: 10),
              _repeat(),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final p = playlist;
      final songs = p == null ? library.liked : library.songsOf(p);
      final art = p?.art ?? 3;
      const padding = EdgeInsets.only(top: 22, bottom: 12);
      return HeroScaffold(
        color: art == 0 ? skin.cream : skin.lav,
        header: _header(context, songs),
        bottom: MiniPlayer(),
        body: songs.isEmpty
            ? p == null
                  ? const Empty(Icons.favorite_rounded, 'No liked songs', 'Tap the heart on a song and it lands here.')
                  : Empty(
                      Icons.queue_music_rounded,
                      'This playlist is empty',
                      'Pick songs from your library to fill it.',
                      action: 'Add songs',
                      onAction: () => push(context, AddSongs(p)),
                    )
            : p == null
            ? ListView.builder(padding: padding, itemCount: songs.length, itemBuilder: (_, i) => _row(songs, i))
            : ReorderableListView.builder(
                padding: padding,
                buildDefaultDragHandles: false,
                proxyDecorator: (child, _, _) =>
                    Material(color: skin.sheet, borderRadius: BorderRadius.circular(20), child: child),
                itemCount: songs.length,
                onReorderItem: (from, to) => _move(p, songs, from, to),
                itemBuilder: (_, i) => _row(songs, i),
              ),
      );
    },
  );
}

class AddSongs extends StatefulWidget {
  const AddSongs(this.playlist, {super.key});
  final Playlist playlist;
  @override
  State<AddSongs> createState() => _AddSongsState();
}

class _AddSongsState extends State<AddSongs> {
  final _picked = <Song>{};

  Future<void> _add() async {
    final adding = library.addToPlaylist(widget.playlist, _picked);
    Navigator.pop(context);
    await adding;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final songs = recentFirst(library.visible.where((s) => !widget.playlist.songIds.contains(s.id)));
      return HeroScaffold(
        header: Header('Add songs', subtitle: widget.playlist.name, leading: Icons.arrow_back_rounded),
        bottom: songs.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                child: PrimaryButton(
                  _picked.isEmpty ? 'Choose songs' : 'Add ${songCount(_picked.length)}',
                  onPressed: _picked.isEmpty ? null : _add,
                ),
              ),
        body: songs.isEmpty
            ? Empty(
                Icons.music_note_rounded,
                'Nothing to add',
                library.visible.isEmpty
                    ? 'Your library has no songs to add.'
                    : 'Every song is already in this playlist.',
              )
            : ListView.builder(
                padding: const EdgeInsets.only(top: 22, bottom: 12),
                itemCount: songs.length,
                itemBuilder: (_, i) {
                  final song = songs[i];
                  final on = _picked.contains(song);
                  void flip() => setState(() => on ? _picked.remove(song) : _picked.add(song));
                  return SongRow(
                    song,
                    onTap: flip,
                    trailing: Press(
                      child: IconButton(
                        tooltip: on ? 'Deselect' : 'Select',
                        isSelected: on,
                        onPressed: flip,
                        icon: Icon(
                          on ? Icons.check_circle_rounded : Icons.circle_outlined,
                          size: 28,
                          color: on ? Theme.of(context).colorScheme.primary : skin.mute,
                        ),
                      ),
                    ),
                  );
                },
              ),
      );
    },
  );
}

class _LikedCover extends StatelessWidget {
  const _LikedCover({required this.size, required this.radius});
  final double size, radius;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: skin.lime, borderRadius: BorderRadius.circular(radius)),
    child: Icon(Icons.favorite_rounded, size: size * .48, color: artInk),
  );
}
