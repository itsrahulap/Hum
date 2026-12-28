class Song {
  Song({
    required this.uri,
    required this.title,
    required this.artist,
    required this.durationMs,
    required this.added,
    this.saved = false,
    this.liked = false,
    this.folder = '',
    this.plays = 0,
    this.lastPlayed,
  });

  factory Song.fromJson(Map<String, dynamic> json) => Song(
    uri: json['uri'] as String,
    title: json['title'] as String,
    artist: json['artist'] as String,
    durationMs: json['durationMs'] as int,
    added: DateTime.parse(json['added'] as String),
    saved: json['saved'] as bool,
    liked: json['liked'] as bool,
    folder: json['folder'] as String? ?? '',
    plays: json['plays'] as int? ?? 0,
    lastPlayed: DateTime.tryParse(json['lastPlayed'] as String? ?? ''),
  );

  final String uri;
  String title;
  String artist;
  final int durationMs;
  final DateTime added;
  final bool saved;
  bool liked;
  String folder;
  int plays;
  DateTime? lastPlayed;

  String get id => uri;
  int get art => artOf(uri);
  Duration get duration => Duration(milliseconds: durationMs);

  Map<String, dynamic> toJson() => {
    'uri': uri,
    'title': title,
    'artist': artist,
    'durationMs': durationMs,
    'added': added.toIso8601String(),
    'saved': saved,
    'liked': liked,
    'folder': folder,
    'plays': plays,
    'lastPlayed': ?lastPlayed?.toIso8601String(),
  };
}

class Playlist {
  Playlist({required this.id, required this.name, List<String>? songIds}) : songIds = songIds ?? [];

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
    id: json['id'] as String,
    name: json['name'] as String,
    songIds: (json['songIds'] as List).cast<String>(),
  );

  final String id;
  String name;
  final List<String> songIds;

  int get art => artOf(id);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'songIds': songIds};
}

String clock(Duration d) {
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:$s' : '${d.inMinutes}:$s';
}

String folderName(String folder) => folder.split('/').where((part) => part.isNotEmpty).lastOrNull ?? 'Phone storage';

String songCount(int n) => n == 1 ? '1 song' : '$n songs';

String totalTime(Iterable<Song> songs) {
  final d = songs.fold(Duration.zero, (a, s) => a + s.duration);
  return d.inHours > 0 ? '${d.inHours} hr ${d.inMinutes % 60} min' : '${d.inMinutes} min';
}

int artOf(String id) => id.codeUnits.fold(0, (a, b) => a + b) % 4;

List<Song> recentFirst(Iterable<Song> songs) => songs.toList()..sort((a, b) => b.added.compareTo(a.added));
