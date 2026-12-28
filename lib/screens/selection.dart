import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sheets.dart';

class Selection extends ChangeNotifier {
  final ids = <String>{};
  bool get active => ids.isNotEmpty;

  List<Song> of(List<Song> songs) => songs.where((s) => ids.contains(s.id)).toList();

  void toggle(Song s) {
    if (!ids.remove(s.id)) ids.add(s.id);
    notifyListeners();
  }

  void addAll(Iterable<Song> songs) {
    ids.addAll(songs.map((s) => s.id));
    notifyListeners();
  }

  void clear() {
    if (ids.isEmpty) return;
    ids.clear();
    notifyListeners();
  }
}

final songsSelection = Selection();

class Selecting extends StatefulWidget {
  const Selecting({super.key, required this.builder});
  final Widget Function(BuildContext context, Selection selection) builder;
  @override
  State<Selecting> createState() => _SelectingState();
}

class _SelectingState extends State<Selecting> {
  final _selection = Selection();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _selection,
    builder: (context, _) => PopScope(
      canPop: !_selection.active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _selection.clear();
      },
      child: widget.builder(context, _selection),
    ),
  );
}

class SelectionBar extends StatelessWidget {
  const SelectionBar(this.selection, this.songs, {super.key, this.removeLabel, this.onRemove});
  final Selection selection;
  final List<Song> songs;
  final String? removeLabel;
  final void Function(List<Song> chosen)? onRemove;

  Widget _button(IconData icon, String tooltip, VoidCallback onPressed, {Color? color}) => Press(
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: color ?? skin.ink),
    ),
  );

  Future<void> _queue(BuildContext context, List<Song> chosen) async {
    selection.clear();
    toast(context, 'Added ${songCount(chosen.length)} to queue');
    for (final s in chosen) {
      await player.addToQueue(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chosen = selection.of(songs);
    return Material(
      color: skin.soft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _button(Icons.close_rounded, 'Stop selecting', selection.clear),
                Expanded(
                  child: Text('${chosen.length} selected', style: style(15, weight: FontWeight.w700)),
                ),
                _button(Icons.select_all_rounded, 'Select all', () => selection.addAll(songs)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _button(Icons.playlist_add_rounded, 'Add to playlist', () {
                  selection.clear();
                  showAddToPlaylist(context, chosen);
                }),
                _button(Icons.add_rounded, 'Add to queue', () => _queue(context, chosen)),
                _button(
                  chosen.every((s) => s.liked) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  chosen.every((s) => s.liked) ? 'Unlike' : 'Like',
                  () {
                    selection.clear();
                    library.like(chosen);
                  },
                ),
                if (onRemove != null)
                  _button(Icons.remove_circle_outline_rounded, removeLabel!, () {
                    selection.clear();
                    onRemove!(chosen);
                  }),
                _button(Icons.delete_rounded, 'Delete from phone', () async {
                  if (await deleteSongs(context, chosen)) selection.clear();
                }, color: danger),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
