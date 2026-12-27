import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sheets.dart';

class Settings extends StatelessWidget {
  const Settings({super.key});

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(text, style: style(17, weight: FontWeight.w900)),
  );

  Widget _item(String label, String value, [VoidCallback? onTap]) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: Press(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(color: skin.soft, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label, style: style(14, weight: FontWeight.w500)),
                  ),
                  Text(value, style: style(14, color: skin.mute)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _swatch(String key, Skin s) => Semantics(
    button: true,
    selected: library.look == key,
    child: Press(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          library.setLook(key);
          _rebuildAll(WidgetsBinding.instance.rootElement!);
        },
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: library.look == key ? skin.ink : Colors.transparent, width: 2),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: s.hero,
                  border: Border.all(color: skin.line),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(s.label, style: style(12, weight: FontWeight.w500)),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([library, player]),
    builder: (context, _) => HeroScaffold(
      header: const Header('Settings', leading: Icons.arrow_back_rounded),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            _heading('Theme'),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [for (final e in skins.entries) _swatch(e.key, e.value)],
            ),
            _heading('Playback'),
            _item(
              'Sleep timer',
              player.sleepAtEnd
                  ? 'End of song'
                  : player.sleepFor == null
                  ? 'Off'
                  : '${player.sleepFor!.inMinutes} min',
              () => showSleepTimer(context),
            ),
            _item('Skip silence', library.skipSilence ? 'On' : 'Off', () {
              final value = !library.skipSilence;
              library.setSkipSilence(value);
              player.setSkipSilence(value);
            }),
            _heading('Saving'),
            _item('Folder', 'Music/Hum'),
            _heading('Storage'),
            _item('Saved audio', songCount(library.savedCount)),
          ],
        ),
      ),
    ),
  );
}

void _rebuildAll(Element element) {
  element.markNeedsBuild();
  element.visitChildren(_rebuildAll);
}
