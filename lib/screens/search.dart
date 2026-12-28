import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'playlists.dart';

class Search extends StatefulWidget {
  const Search({super.key});
  @override
  State<Search> createState() => _SearchState();
}

class _SearchState extends State<Search> {
  final _query = TextEditingController();
  int _kind = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
    child: Text(text, style: style(17, weight: FontWeight.w900)),
  );

  Widget _entry(Widget leading, String title, int count, VoidCallback onTap) => Press(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: leading,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style(15, weight: FontWeight.w700),
      ),
      subtitle: Text(songCount(count), style: style(13, color: skin.mute)),
      onTap: onTap,
    ),
  );

  void _showArtist(String artist) {
    FocusManager.instance.primaryFocus?.unfocus();
    _query.text = artist;
    setState(() => _kind = 1);
  }

  List<Widget> _results() {
    final q = _query.text.trim().toLowerCase();
    final songs = library.search(q);
    final artists = <String, int>{};
    for (final s in library.visible) {
      if (s.artist.toLowerCase().contains(q)) artists[s.artist] = (artists[s.artist] ?? 0) + 1;
    }
    final lists = library.playlists.where((p) => p.name.toLowerCase().contains(q)).toList();
    return [
      if ((_kind == 0 || _kind == 2) && artists.isNotEmpty) ...[
        _title('Artists'),
        for (final MapEntry(:key, :value) in artists.entries)
          _entry(
            CircleAvatar(
              radius: 28,
              backgroundColor: skin.lav,
              child: Text(
                key.characters.firstOrNull?.toUpperCase() ?? '?',
                style: style(22, color: artInk, weight: FontWeight.w900),
              ),
            ),
            key,
            value,
            () => _showArtist(key),
          ),
      ],
      if ((_kind == 0 || _kind == 1) && songs.isNotEmpty) ...[
        _title('Songs'),
        for (final (i, Song song) in songs.indexed)
          SongRow(
            song,
            onTap: () => player.playAll(songs, start: i, from: 'Search'),
          ),
      ],
      if ((_kind == 0 || _kind == 3) && lists.isNotEmpty) ...[
        _title('Playlists'),
        for (final p in lists)
          _entry(
            Cover(p.art, size: 56, radius: 16),
            p.name,
            library.songsOf(p).length,
            () => push(context, PlaylistPage(p)),
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, _query]),
    builder: (context, _) {
      final typed = _query.text.trim().isNotEmpty;
      final results = typed ? _results() : <Widget>[];
      final border = OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none);
      return HeroScaffold(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 22),
          child: TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            cursorColor: skin.onHero,
            style: style(16, color: skin.onHero, weight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'Songs, artists, playlists',
              hintStyle: style(16, color: skin.fade),
              fillColor: skin.glass,
              border: border,
              enabledBorder: border,
              focusedBorder: border,
              prefixIcon: Icon(Icons.search_rounded, color: skin.fade),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : Press(
                      child: IconButton(
                        tooltip: 'Clear search',
                        onPressed: _query.clear,
                        icon: Icon(Icons.close_rounded, color: skin.fade),
                      ),
                    ),
            ),
          ),
        ),
        body: Column(
          children: [
            const SizedBox(height: 22),
            Align(
              alignment: Alignment.centerLeft,
              child: Pills(
                const ['All', 'Songs', 'Artists', 'Playlists'],
                selected: _kind,
                onSelected: (i) => setState(() => _kind = i),
              ),
            ),
            Expanded(
              child: !typed
                  ? const Empty(Icons.search_rounded, 'Search your music', 'Find a song, an artist or a playlist.')
                  : results.isEmpty
                  ? Empty(Icons.search_off_rounded, 'No matches', 'Nothing found for “${_query.text.trim()}”.')
                  : ListView(padding: const EdgeInsets.only(bottom: 12), children: results),
            ),
          ],
        ),
      );
    },
  );
}
