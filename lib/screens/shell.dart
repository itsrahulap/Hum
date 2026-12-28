import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';
import 'playlists.dart';
import 'save_audio.dart';
import 'search.dart';
import 'selection.dart';
import 'songs.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  int _tab = 0;
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);
  late final _entrance = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  @override
  void dispose() {
    _entrance.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _go(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    songsSelection.clear();
    if (tab != _tab && !MediaQuery.disableAnimationsOf(context)) _controller.forward(from: 0);
    setState(() => _tab = tab);
  }

  Widget _item(int tab, IconData icon, String label) {
    final on = tab == _tab;
    final color = on ? (isDark(skin.hero) ? skin.lime : skin.onHero) : skin.fade;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: Press(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _go(tab),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: color),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: style(11, color: color, weight: on ? FontWeight.w700 : FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, songsSelection]),
    builder: (context, _) => PopScope(
      canPop: _tab == 0 && !songsSelection.active,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        songsSelection.active ? songsSelection.clear() : _go(0);
      },
      child: Scaffold(
        backgroundColor: skin.sheet,
        body: TabEntrance(
          animation: _entrance,
          child: IndexedStack(
            index: _tab,
            children: [
              Home(onTab: _go),
              const Songs(),
              const Playlists(),
              const Search(),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MiniPlayer(),
              Container(
                height: 72,
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                decoration: BoxDecoration(color: skin.hero, borderRadius: BorderRadius.circular(30)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _item(0, Icons.grid_view_rounded, 'Home'),
                    _item(1, Icons.music_note_rounded, 'Songs'),
                    Expanded(
                      child: Center(
                        child: Press(
                          child: IconButton(
                            tooltip: 'Save audio',
                            onPressed: () => push(context, const SaveAudio()),
                            style: IconButton.styleFrom(
                              backgroundColor: skin.lime,
                              foregroundColor: onTint,
                              fixedSize: const Size.square(56),
                            ),
                            icon: const Icon(Icons.download_rounded, size: 28),
                          ),
                        ),
                      ),
                    ),
                    _item(2, Icons.queue_music_rounded, 'Playlists'),
                    _item(3, Icons.search_rounded, 'Search'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
