import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'selection.dart';

const _unsorted = 'Not sorted yet';

String _title(String folder) => folder.isEmpty ? _unsorted : folderName(folder);

class FolderList extends StatelessWidget {
  const FolderList(this.songs, {super.key});
  final List<Song> songs;

  @override
  Widget build(BuildContext context) {
    final folders = <String, int>{};
    for (final s in songs) {
      folders[s.folder] = (folders[s.folder] ?? 0) + 1;
    }
    final keys = folders.keys.toList()..sort((a, b) => _title(a).toLowerCase().compareTo(_title(b).toLowerCase()));
    return ListView(
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        for (final folder in keys)
          Press(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(Icons.folder_rounded, color: skin.ink, size: 32),
              title: Text(
                _title(folder),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style(15, weight: FontWeight.w700),
              ),
              subtitle: Text(
                folder.isEmpty ? '${songCount(folders[folder]!)}, tap refresh to sort' : songCount(folders[folder]!),
                style: style(13, color: skin.mute),
              ),
              onTap: () => push(context, FolderPage(folder)),
            ),
          ),
      ],
    );
  }
}

class FolderPage extends StatelessWidget {
  const FolderPage(this.folder, {super.key});
  final String folder;

  @override
  Widget build(BuildContext context) => Selecting(builder: (context, selection) => _page(selection));

  Widget _page(Selection selection) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final songs = recentFirst(library.visible.where((s) => s.folder == folder));
      final name = _title(folder);
      return HeroScaffold(
        header: Header(
          name,
          subtitle: folder.isEmpty ? songCount(songs.length) : '${songCount(songs.length)} in $folder',
          leading: Icons.arrow_back_rounded,
          action: folder.isEmpty
              ? null
              : Press(
                  child: IconButton(
                    tooltip: 'Hide folder',
                    onPressed: () {
                      toast(context, 'Folder hidden. Unhide it in Settings.');
                      Navigator.pop(context);
                      library.setFolderHidden(folder, true);
                    },
                    icon: Icon(Icons.visibility_off_rounded, color: skin.onHero),
                  ),
                ),
        ),
        bottom: selection.active ? SelectionBar(selection, songs) : MiniPlayer(),
        body: ListView(
          padding: const EdgeInsets.only(top: 22, bottom: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      'Play',
                      icon: Icons.play_arrow_rounded,
                      onPressed: songs.isEmpty ? null : () => player.playAll(songs, shuffled: false, from: name),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      'Shuffle',
                      icon: Icons.shuffle_rounded,
                      color: skin.lime,
                      textColor: onTint,
                      onPressed: songs.isEmpty ? null : () => player.shuffleAll(songs, from: name),
                    ),
                  ),
                ],
              ),
            ),
            for (final (i, song) in songs.indexed)
              SongRow(
                song,
                selection: selection,
                onTap: () => player.playAll(songs, start: i, from: name),
              ),
          ],
        ),
      );
    },
  );
}
