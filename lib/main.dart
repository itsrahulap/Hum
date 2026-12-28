import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'library.dart';
import 'media_session.dart';
import 'player.dart';
import 'screens/shell.dart';
import 'screens/welcome.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  library = Library(File('${dir.path}/library.json'));
  await library.load();
  await player.init();
  await player.setSkipSilence(library.skipSilence);
  await player.restoreEqualizer();
  await player.audio.setSpeed(library.speed);
  await startMediaSession();
  unawaited(player.restore(File('${dir.path}/resume.json')));
  runApp(const HumApp());
}

class HumApp extends StatelessWidget {
  const HumApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (_, _) => MaterialApp(
      title: 'Hum',
      debugShowCheckedModeBanner: false,
      theme: themeOf(skin),
      home: library.onboarded ? const Shell() : const Welcome(),
    ),
  );
}
