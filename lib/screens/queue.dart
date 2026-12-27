import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sheets.dart';

class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key});
  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  int _swipes = 0;

  Future<void> _saveAsPlaylist() async {
    final songs = [for (final i in player.order) player.queue[i]];
    final name = await askName(context, title: 'Save queue as playlist');
    if (name == null) return;
    final playlist = await library.createPlaylist(name);
    await library.addToPlaylist(playlist, songs);
    if (mounted) toast(context, 'Saved as $name');
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
    child: Text(
      text,
      style: style(14, color: skin.mute, weight: FontWeight.w500),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([player, library]),
    builder: (context, _) {
      final song = player.current;
      final upcoming = song == null ? <int>[] : player.upcoming;
      final seen = <String, int>{};
      final keys = [
        for (final i in upcoming)
          ValueKey((player.queue[i].id, seen.update(player.queue[i].id, (n) => n + 1, ifAbsent: () => 0), _swipes)),
      ];
      return Scaffold(
        backgroundColor: skin.sheet,
        appBar: AppBar(
          backgroundColor: skin.sheet,
          foregroundColor: skin.ink,
          scrolledUnderElevation: 0,
          titleSpacing: 0,
          leading: Press(
            child: IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            ),
          ),
          title: Text('Queue', style: style(22, weight: FontWeight.w900)),
          actions: [
            if (upcoming.isNotEmpty)
              Press(
                child: TextButton(
                  onPressed: player.clearUpcoming,
                  child: Text('Clear', style: style(14, weight: FontWeight.w700)),
                ),
              ),
            const SizedBox(width: 12),
          ],
        ),
        body: song == null
            ? Center(
                child: Text('Nothing playing', style: style(16, color: skin.mute)),
              )
            : SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('Playing now'),
                    SongRow(song, fill: skin.lav, onTap: player.toggle),
                    _label(upcoming.isEmpty ? 'Nothing else queued' : 'Next from ${player.from}'),
                    Expanded(
                      child: ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        itemCount: upcoming.length,
                        onReorderItem: (a, b) {
                          player.move(upcoming[a], upcoming[b]);
                          setState(() {});
                        },
                        itemBuilder: (context, n) {
                          final i = upcoming[n];
                          return Dismissible(
                            key: keys[n],
                            background: const ColoredBox(
                              color: danger,
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 28),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Icon(Icons.delete_rounded, color: Colors.white),
                                    Icon(Icons.delete_rounded, color: Colors.white),
                                  ],
                                ),
                              ),
                            ),
                            onDismissed: (_) {
                              player.removeAt(i);
                              setState(() => _swipes++);
                            },
                            child: ColoredBox(
                              color: skin.sheet,
                              child: SongRow(
                                player.queue[i],
                                onTap: () => player.jumpTo(i),
                                trailing: player.shuffle ? null : DragHandle(n),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (upcoming.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        child: Text(
                          player.shuffle
                              ? 'Swipe to remove. Turn shuffle off to reorder.'
                              : 'Drag to reorder. Swipe to remove.',
                          textAlign: TextAlign.center,
                          style: style(12, color: skin.mute),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                      child: PrimaryButton('Save queue as playlist', onPressed: _saveAsPlaylist),
                    ),
                  ],
                ),
              ),
      );
    },
  );
}
