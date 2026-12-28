import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'playlists.dart';
import 'save_audio.dart';
import 'settings.dart';

class Home extends StatelessWidget {
  const Home({super.key, required this.onTab});
  final ValueChanged<int> onTab;

  void _mix(BuildContext context) {
    final songs = library.visible;
    if (songs.isEmpty) return toast(context, 'Add some songs first.');
    player.shuffleAll(songs, from: 'Mix');
  }

  Widget _title(String text, {int? tab}) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 12, 0),
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: style(20, weight: FontWeight.w900)),
          ),
          if (tab != null)
            Press(
              child: TextButton(
                onPressed: () => onTab(tab),
                child: Text(
                  'All ›',
                  style: style(14, color: skin.mute, weight: FontWeight.w500),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour >= 4 && hour < 12
        ? 'Good morning'
        : hour >= 12 && hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final when = greeting == 'Good evening' ? 'tonight' : 'today';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  greeting,
                  style: style(15, color: skin.fade, weight: FontWeight.w500),
                ),
              ),
              Press(
                child: IconButton(
                  tooltip: 'Settings',
                  onPressed: () => push(context, const Settings()),
                  icon: Icon(Icons.settings_rounded, color: skin.onHero),
                ),
              ),
            ],
          ),
          Text(
            'What’s playing\n$when?',
            style: style(34, color: skin.onHero, weight: FontWeight.w900),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: Press(
                    child: GestureDetector(
                      onTap: () => onTab(3),
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(color: skin.glass, borderRadius: BorderRadius.circular(18)),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, color: skin.fade, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                library.visible.isEmpty
                                    ? 'Search your music'
                                    : 'Search ${songCount(library.visible.length)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style(14, color: skin.fade),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Press(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: skin.lime,
                    foregroundColor: onTint,
                    minimumSize: const Size(88, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => _mix(context),
                  icon: const Icon(Icons.shuffle_rounded, size: 22),
                  label: const Text('Mix'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Playlist? p) {
    final count = p == null ? library.liked.length : library.songsOf(p).length;
    return SizedBox(
      width: 134,
      child: PlaylistTile(p, size: 134, count: count, onTap: () => push(context, PlaylistPage(p))),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final recent = recentFirst(library.visible).take(8).toList();
      final lists = <Playlist?>[...library.playlists, if (library.liked.isNotEmpty) null];
      return HeroScaffold(
        header: _header(context),
        body: recent.isEmpty && lists.isEmpty
            ? Empty(
                Icons.library_music_rounded,
                'Your library is empty',
                'Save audio from a link, or bring in the music already on this phone.',
                action: 'Save audio',
                onAction: () => push(context, const SaveAudio()),
              )
            : ListView(
                padding: const EdgeInsets.only(top: 14, bottom: 12),
                children: [
                  if (lists.isNotEmpty) ...[
                    _title('Playlists', tab: 2),
                    const SizedBox(height: 4),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [for (final p in lists) _tile(context, p)],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (recent.isNotEmpty) ...[
                    _title('Just added', tab: 1),
                    for (final (i, song) in recent.indexed)
                      SongRow(
                        song,
                        onTap: () => player.playAll(recent, start: i, from: 'Just added'),
                      ),
                  ],
                ],
              ),
      );
    },
  );
}
