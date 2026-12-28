import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../media.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';

Future<void> _sheet(BuildContext context, Widget child) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: skin.sheet,
  barrierColor: onTint.withValues(alpha: .55),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(34))),
  builder: (_) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 20),
            child: Center(child: Grabber()),
          ),
          child,
        ],
      ),
    ),
  ),
);

Widget _row({
  required Widget leading,
  required String title,
  String? subtitle,
  Widget? trailing,
  required VoidCallback onTap,
  Color? color,
  bool? selected,
}) => Semantics(
  button: true,
  selected: selected,
  child: Press(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style(15, color: color, weight: subtitle == null ? FontWeight.w500 : FontWeight.w700),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(subtitle, style: style(13, color: skin.mute)),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  ),
);

void showSongOptions(BuildContext context, Song song) {
  final host = Navigator.of(context, rootNavigator: true).context;
  Widget item(BuildContext sheet, IconData icon, String label, VoidCallback action, {Color? color}) => _row(
    leading: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Icon(icon, color: color ?? skin.ink),
    ),
    title: label,
    color: color,
    onTap: () {
      Navigator.pop(sheet);
      action();
    },
  );
  _sheet(
    host,
    ListenableBuilder(
      listenable: library,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 0, 18, 12),
            child: Row(
              children: [
                Cover(song.art, uri: song.uri),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(15, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(13, color: skin.mute),
                      ),
                    ],
                  ),
                ),
                Press(
                  child: IconButton(
                    tooltip: song.liked ? 'Unlike' : 'Like',
                    onPressed: () => library.toggleLike(song),
                    icon: Icon(song.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: skin.ink),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, indent: 24, endIndent: 24, color: skin.line),
          const SizedBox(height: 8),
          item(context, Icons.skip_next_rounded, 'Play next', () {
            player.playNext(song);
            toast(host, 'Playing next');
          }),
          item(context, Icons.playlist_add_rounded, 'Add to playlist', () => showAddToPlaylist(host, [song])),
          item(context, Icons.add_rounded, 'Add to queue', () {
            player.addToQueue(song);
            toast(host, 'Added to queue');
          }),
          item(context, Icons.edit_rounded, 'Edit name and artist', () => _edit(host, song)),
          item(context, Icons.nightlight_round, 'Sleep timer', () => showSleepTimer(host)),
          item(context, Icons.delete_rounded, 'Delete from phone', () => deleteSongs(host, [song]), color: danger),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Future<void> _edit(BuildContext context, Song song) async {
  final values = await _askFields(context, 'Edit song', [('Name', song.title), ('Artist', song.artist)]);
  if (values == null) return;
  await library.editSong(song, title: values[0], artist: values[1]);
  final current = player.current?.id == song.id;
  final wasPlaying = current && player.playing;
  var at = Duration.zero;
  if (current) {
    if (wasPlaying) await player.toggle();
    at = player.audio.position;
  }
  var outcome = 'failed';
  try {
    outcome = await writeTags(song.uri, title: values[0], artist: values[1] == 'Unknown artist' ? null : values[1]);
  } catch (e) {
    debugPrint('tags not written: $e');
  }
  if (current && player.current?.id == song.id) {
    await player.playAll(List.of(player.queue), start: player.index, at: at, from: player.from, play: wasPlaying);
  }
  if (!context.mounted) return;
  toast(context, switch (outcome) {
    'ok' => 'Saved in the song file too.',
    'unsupported' => 'Only Hum’s name changed. Files can be updated for MP3 and M4A only.',
    _ => 'Couldn’t change the file. Only Hum’s name changed.',
  });
}

Future<bool> deleteSongs(BuildContext context, List<Song> chosen) async {
  final one = chosen.length == 1;
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Delete from phone?'),
      content: Text('${one ? '“${chosen.single.title}”' : songCount(chosen.length)} will be permanently deleted.'),
      actions: [
        Press(
          child: TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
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
  if (yes != true) return false;
  var deleted = <String>[];
  try {
    deleted = await deleteFromPhone([for (final s in chosen) s.uri]);
  } catch (e) {
    debugPrint('delete failed: $e');
  }
  final gone = chosen.where((s) => deleted.contains(s.uri)).toList();
  for (final s in gone) {
    await player.forget(s);
  }
  if (gone.isNotEmpty) await library.removeSongs(gone);
  if (gone.length < chosen.length && context.mounted) {
    toast(context, one ? 'Couldn’t delete this song.' : 'Deleted ${gone.length} of ${songCount(chosen.length)}.');
  }
  return gone.isNotEmpty;
}

Future<List<String>?> _askFields(BuildContext context, String title, List<(String, String)> fields) =>
    showDialog<List<String>>(context: context, builder: (_) => _FieldsDialog(title, fields));

Future<String?> askName(BuildContext context, {required String title, String initial = ''}) async =>
    (await _askFields(context, title, [('Name', initial)]))?.first;

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog(this.title, this.fields);
  final String title;
  final List<(String, String)> fields;
  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final controllers = [for (final (_, initial) in widget.fields) TextEditingController(text: initial)];

  void _done() {
    final values = [for (final c in controllers) c.text.trim()];
    if (values.every((v) => v.isNotEmpty)) Navigator.pop(context, values);
  }

  @override
  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (label, _)) in widget.fields.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              controller: controllers[i],
              autofocus: i == 0,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: i == controllers.length - 1 ? TextInputAction.done : TextInputAction.next,
              onSubmitted: i == controllers.length - 1 ? (_) => _done() : null,
              decoration: InputDecoration(labelText: label),
            ),
          ),
      ],
    ),
    actions: [
      Press(
        child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      ),
      Press(
        child: TextButton(onPressed: _done, child: const Text('Save')),
      ),
    ],
  );
}

void showAddToPlaylist(BuildContext context, List<Song> songs) {
  bool has(Playlist p) => songs.every((s) => p.songIds.contains(s.id));
  _sheet(
    context,
    ListenableBuilder(
      listenable: library,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
            child: Text('Add to playlist', style: style(20, weight: FontWeight.w900)),
          ),
          _row(
            leading: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: skin.lime, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.add_rounded, color: onTint, size: 26),
            ),
            title: 'New playlist',
            onTap: () async {
              final name = await askName(context, title: 'New playlist');
              if (name == null) return;
              await library.addToPlaylist(await library.createPlaylist(name), songs);
            },
          ),
          for (final p in library.playlists)
            _row(
              leading: Cover(p.art),
              title: p.name,
              subtitle: songCount(library.songsOf(p).length),
              selected: has(p),
              trailing: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: has(p) ? skin.btn : null,
                  border: has(p) ? null : Border.all(color: skin.mute, width: 2),
                ),
                child: has(p) ? Icon(Icons.check_rounded, size: 18, color: skin.onBtn) : null,
              ),
              onTap: () => has(p) ? library.removeFromPlaylist(p, songs) : library.addToPlaylist(p, songs),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: PrimaryButton('Done', onPressed: () => Navigator.pop(context)),
          ),
        ],
      ),
    ),
  );
}

const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

String speedLabel(double speed) => '${speed == speed.roundToDouble() ? speed.round() : speed}x';

void showSpeed(BuildContext context) {
  _sheet(
    context,
    Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('Playback speed', style: style(20, weight: FontWeight.w900)),
          ),
          const SizedBox(height: 16),
          Pills(
            [for (final s in speeds) speedLabel(s)],
            selected: speeds.indexOf(library.speed),
            onSelected: (i) {
              player.setSpeed(speeds[i]);
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}

void showSleepTimer(BuildContext context) {
  _sheet(context, const _SleepTimer());
}

class _SleepTimer extends StatefulWidget {
  const _SleepTimer();
  @override
  State<_SleepTimer> createState() => _SleepTimerState();
}

class _SleepTimerState extends State<_SleepTimer> {
  static const end = -1, off = 0;
  int choice = player.sleepAtEnd ? end : player.sleepFor?.inMinutes ?? off;

  Widget _option(String label, int value) => Expanded(
    child: Semantics(
      button: true,
      selected: choice == value,
      child: Press(
        child: GestureDetector(
          onTap: () => setState(() => choice = value),
          child: Container(
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: choice == value ? skin.lime : skin.soft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              style: style(15, color: choice == value ? onTint : skin.ink, weight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sleep timer', style: style(20, weight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text('Music fades out, then pauses.', style: style(14, color: skin.mute)),
        const SizedBox(height: 12),
        for (final pair in const [
          [('15 min', 15), ('30 min', 30)],
          [('45 min', 45), ('60 min', 60)],
          [('End of song', end), ('Off', off)],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [_option(pair[0].$1, pair[0].$2), const SizedBox(width: 8), _option(pair[1].$1, pair[1].$2)],
            ),
          ),
        const SizedBox(height: 6),
        PrimaryButton(
          choice == off ? 'Turn off timer' : 'Start timer',
          onPressed: () {
            player.setSleep(choice > 0 ? Duration(minutes: choice) : null, endOfSong: choice == end);
            Navigator.pop(context);
          },
        ),
      ],
    ),
  );
}
