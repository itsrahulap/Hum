import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'selection.dart';
import 'sheets.dart';

enum Smart {
  liked('Liked', Icons.favorite_rounded, 'No liked songs', 'Tap the heart on a song and it lands here.'),
  recent('Recently played', Icons.history_rounded, 'Nothing played yet', 'Songs you listen to show up here.'),
  most('Most played', Icons.trending_up_rounded, 'Nothing played yet', 'Your most heard songs show up here.');

  const Smart(this.title, this.icon, this.emptyTitle, this.emptyMessage);
  final String title, emptyTitle, emptyMessage;
  final IconData icon;

  List<Song> get songs => switch (this) {
    liked => library.liked,
    recent => library.recentlyPlayed,
    most => library.mostPlayed,
  };
}

class PlaylistTile extends StatelessWidget {
  const PlaylistTile(
    this.playlist, {
    super.key,
    this.smart = Smart.liked,
    required this.size,
    required this.count,
    required this.onTap,
  });
  final Playlist? playlist;
  final Smart smart;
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
            playlist == null
                ? _SmartCover(smart.icon, size: size, radius: 26)
                : Cover(playlist!.art, size: size, radius: 26),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    playlist?.name ?? smart.title,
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
    listenable: Listenable.merge([library, library.playCount]),
    builder: (context, _) {
      final lists = <(Playlist?, Smart)>[
        for (final smart in Smart.values) (null, smart),
        for (final p in library.playlists) (p, Smart.liked),
      ];
      return HeroScaffold(
        header: Header('Playlists', subtitle: '${lists.length} playlists'),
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
                final (p, smart) = lists[i - 1];
                return PlaylistTile(
                  p,
                  size: size,
                  smart: smart,
                  count: p == null ? smart.songs.length : library.songsOf(p).length,
                  onTap: () => push(context, PlaylistPage(p, smart: smart)),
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
  const PlaylistPage(this.playlist, {super.key, this.smart = Smart.liked});
  final Playlist? playlist;
  final Smart smart;

  String get _name => playlist?.name ?? smart.title;
  String? get _removeLabel => playlist != null
      ? 'Remove from playlist'
      : smart == Smart.liked
      ? 'Remove from Liked'
      : null;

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

  void _remove(List<Song> gone) {
    final p = playlist;
    if (p == null) {
      library.like(gone);
    } else {
      library.removeFromPlaylist(p, gone);
    }
  }

  void _move(Playlist p, List<Song> songs, int from, int to) =>
      library.movePlaylistSong(p, p.songIds.indexOf(songs[from].id), p.songIds.indexOf(songs[to].id));

  Widget _row(List<Song> songs, int i, Selection selection) {
    final song = songs[i];
    final label = _removeLabel;
    final row = SongRow(
      song,
      selection: selection,
      onTap: () => player.playAll(songs, start: i, from: _name),
      handle: playlist == null ? null : DragHandle(i),
    );
    if (label == null) return KeyedSubtree(key: ValueKey(song.id), child: row);
    return Dismissible(
      key: ValueKey(song.id),
      direction: selection.active ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) => _remove([song]),
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(color: danger, borderRadius: BorderRadius.circular(20)),
        child: Icon(Icons.delete_outline_rounded, color: Colors.white, semanticLabel: label),
      ),
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: label): () => _remove([song]),
        },
        child: row,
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
              p == null ? _SmartCover(smart.icon, size: 132, radius: 30) : Cover(p.art, size: 132, radius: 30),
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
  Widget build(BuildContext context) => Selecting(builder: (context, selection) => _page(selection));

  Widget _page(Selection selection) => ListenableBuilder(
    listenable: Listenable.merge([library, library.playCount]),
    builder: (context, _) {
      final p = playlist;
      final songs = p == null ? smart.songs : library.songsOf(p);
      final art = p?.art ?? 3;
      const padding = EdgeInsets.only(top: 22, bottom: 12);
      return HeroScaffold(
        color: art == 0 ? skin.cream : skin.lav,
        header: _header(context, songs),
        bottom: selection.active
            ? SelectionBar(selection, songs, removeLabel: _removeLabel, onRemove: _removeLabel == null ? null : _remove)
            : MiniPlayer(),
        body: songs.isEmpty
            ? p == null
                  ? Empty(smart.icon, smart.emptyTitle, smart.emptyMessage)
                  : Empty(
                      Icons.queue_music_rounded,
                      'This playlist is empty',
                      'Pick songs from your library to fill it.',
                      action: 'Add songs',
                      onAction: () => push(context, AddSongs(p)),
                    )
            : p == null
            ? ListView.builder(
                padding: padding,
                itemCount: songs.length,
                itemBuilder: (_, i) => _row(songs, i, selection),
              )
            : ReorderableListView.builder(
                padding: padding,
                buildDefaultDragHandles: false,
                proxyDecorator: (child, _, _) =>
                    Material(color: skin.sheet, borderRadius: BorderRadius.circular(20), child: child),
                itemCount: songs.length,
                onReorderItem: (from, to) => _move(p, songs, from, to),
                itemBuilder: (_, i) => _row(songs, i, selection),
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

class _SmartCover extends StatelessWidget {
  const _SmartCover(this.icon, {required this.size, required this.radius});
  final IconData icon;
  final double size, radius;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: skin.lime, borderRadius: BorderRadius.circular(radius)),
    child: Icon(icon, size: size * .48, color: artInk),
  );
}
