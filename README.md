<p align="center"><img src="docs/icon.png" width="96" alt="Hum icon"></p>

<h1 align="center">Hum</h1>

<p align="center">An open-source music player for Android. Play what is on your phone, or download an audio file from a link.</p>

<p align="center">
  <a href="../../releases/latest"><b>Download the latest APK</b></a> ·
  Android 10 or newer ·
  <a href="LICENSE">MIT</a>
</p>

## Screenshots

| Welcome | Home | Now playing |
|---|---|---|
| <img src="docs/screenshots/welcome.png" width="250" alt="Welcome screen"> | <img src="docs/screenshots/home.png" width="250" alt="Home screen"> | <img src="docs/screenshots/now-playing.png" width="250" alt="Now playing screen"> |

| Queue | Playlists | Search |
|---|---|---|
| <img src="docs/screenshots/queue.png" width="250" alt="Queue screen"> | <img src="docs/screenshots/playlists.png" width="250" alt="Playlists screen"> | <img src="docs/screenshots/search.png" width="250" alt="Search screen"> |

| Settings | Dark theme |
|---|---|
| <img src="docs/screenshots/settings.png" width="250" alt="Settings screen"> | <img src="docs/screenshots/home-dark.png" width="250" alt="Home screen in the dark theme"> |

## Features

- Plays the music already on your phone, with background playback and media controls
- Queue with reorder and swipe to remove, shuffle, repeat, play next
- Playlists, liked songs, search by title or artist
- Stops when swiped away, and reopens with your last song
- Download an audio file from a direct link (MP3, M4A, AAC, FLAC, WAV, OGG, Opus, up to 500 MB) to `Music/Hum`
- Sleep timer (15–60 minutes or end of song), skip silence, equalizer and playback speed from 0.5x to 2x
- Album artwork, folder browsing, recently and most played, and an option to hide short clips
- Select several songs at once, and write edited names into MP3 and M4A files
- Lock screen controls with like and shuffle (Android 13 or newer) and a home screen widget
- Back up playlists and likes to Downloads, and restore them
- Five themes: Pine, Mint, Mono, Sky, Dark
- No account, ads or analytics

## Install

1. Download the `arm64-v8a` APK from the [latest release](../../releases/latest) on your phone. Older 32-bit phones need `armeabi-v7a`.
2. Open it and allow installs from that source when Android asks.
3. Start Hum and tap **Find music on this phone**.

A build signed with a different key, such as one you built yourself, cannot update the released app. You have to uninstall first, which removes your playlists and likes.

## Build from source

```sh
flutter pub get
flutter run
```

See [docs/BUILDING.md](docs/BUILDING.md).

## Downloading from a link

Paste a link that points straight to an audio file. Links to web pages, including YouTube and streaming services, do not work. Download only what you have the right to keep.

## Known limitations

- Android only.
- Downloads have no foreground service. Keep Hum open until a save finishes.
- Android's backup may restore your library on a new phone, but the song links will not match its files. Clear Hum's storage and scan again.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Building and releasing](docs/BUILDING.md)
- [Contributing](CONTRIBUTING.md)
- [Privacy](PRIVACY.md)
- [Security](SECURITY.md)
- [Changelog](CHANGELOG.md)
- [Third-party licenses](THIRD_PARTY_NOTICES.md)

## License

[MIT](LICENSE)
