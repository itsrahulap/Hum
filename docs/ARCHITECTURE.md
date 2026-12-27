# Architecture

Hum is a Flutter app with a small Kotlin layer for Android's media store. State lives in `ChangeNotifier` objects that screens listen to with `ListenableBuilder`.

| Path | What it does |
|---|---|
| `lib/main.dart` | Startup: loads the library, sets up background audio, runs the app |
| `lib/library.dart` | Songs, playlists and settings, saved as `library.json` |
| `lib/models.dart` | `Song` and `Playlist` |
| `lib/player.dart` | Queue, shuffle order, repeat, sleep timer, playback errors (`just_audio`) |
| `lib/downloads.dart` | Link checks and downloads |
| `lib/media.dart` | Dart side of the `hum/media` platform channel |
| `lib/theme.dart` | The five themes |
| `lib/widgets.dart`, `lib/screens/` | Shared widgets and screens |
| `android/.../MainActivity.kt` | Permission, scan, save and delete through `MediaStore` |
| `design/` | Design mockups and icon drafts; not part of the build |

## Data

- `library.json` is in the app's documents directory. It is written to a temporary file and renamed, so an interrupted write keeps the old copy. A file that cannot be read is copied to `library.json.broken`.
- A song is identified by its `content://` media store URI, which is only valid on the phone that created it.

## Downloading

1. `audioUrl` finds an `http` or `https` link in the pasted text.
2. `lookUp` reads the response headers and rejects web pages, non-audio types and files over 500 MB.
3. `Downloads` streams the file into the cache and checks its size.
4. `MainActivity` checks it has audio, reads its tags and copies it into `Music/Hum`, and the song is added to the library.

Download jobs are kept in memory only.
