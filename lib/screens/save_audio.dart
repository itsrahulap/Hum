import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../downloads.dart';
import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sheets.dart';

String _megabytes(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

class SaveAudio extends StatefulWidget {
  const SaveAudio({super.key});
  @override
  State<SaveAudio> createState() => _SaveAudioState();
}

class _SaveAudioState extends State<SaveAudio> {
  final _link = TextEditingController();
  HttpClient? _client;
  AudioFile? _file;
  String? _error, _playlistId;
  bool _busy = false;
  late bool _showJobs = downloads.jobs.isNotEmpty;

  @override
  void dispose() {
    _client?.close(force: true);
    _link.dispose();
    super.dispose();
  }

  void _reset() {
    _client?.close(force: true);
    _client = null;
    _file = null;
    _busy = false;
    _error = null;
  }

  Future<void> _lookUp() async {
    final url = audioUrl(_link.text);
    setState(() {
      _reset();
      if (url == null) _error = 'Paste a link to an audio file.';
      _busy = url != null;
    });
    if (url == null) return;
    final client = _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final file = await lookUp(client, url).timeout(const Duration(seconds: 40));
      if (mounted && _client == client) setState(() => _file = file);
    } catch (e) {
      debugPrint('lookup failed: $e');
      if (mounted && _client == client) setState(() => _error = friendlyError(e));
    } finally {
      client.close(force: true);
      if (mounted && _client == client) setState(() => _busy = false);
    }
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) return toast(context, 'Copy a link first.');
    _link.text = text;
    await _lookUp();
  }

  void _save(AudioFile file) {
    FocusScope.of(context).unfocus();
    downloads.start(file, _playlistId);
    setState(() {
      _reset();
      _link.clear();
      _showJobs = true;
    });
  }

  Future<void> _pickPlaylist() async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Press(
              child: ListTile(
                leading: Icon(Icons.add_rounded, color: skin.ink),
                title: Text('New playlist', style: style(15, weight: FontWeight.w700)),
                onTap: () => Navigator.pop(context, 'new'),
              ),
            ),
            Press(
              child: ListTile(
                leading: Icon(Icons.not_interested_rounded, color: skin.mute),
                title: Text('No playlist', style: style(15)),
                onTap: () => Navigator.pop(context, ''),
              ),
            ),
            for (final p in library.playlists)
              Press(
                child: ListTile(
                  leading: Cover(p.art),
                  title: Text(p.name, style: style(15, weight: FontWeight.w700)),
                  subtitle: Text(songCount(library.songsOf(p).length), style: style(13, color: skin.mute)),
                  trailing: p.id == _playlistId
                      ? Icon(Icons.check_circle_rounded, color: skin.ink, semanticLabel: 'Selected')
                      : null,
                  onTap: () => Navigator.pop(context, p.id),
                ),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    var id = picked.isEmpty ? null : picked;
    if (picked == 'new') {
      final name = await askName(context, title: 'New playlist');
      if (name == null) return;
      id = (await library.createPlaylist(name)).id;
    }
    if (mounted) setState(() => _playlistId = id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([downloads, library]),
    builder: (context, _) => _showJobs ? _saving() : _form(),
  );

  Widget _saving() => HeroScaffold(
    header: Header(
      downloads.active > 0
          ? 'Saving'
          : downloads.jobs.isEmpty
          ? 'Saved'
          : 'Not saved',
      subtitle: downloads.active == 0 ? 'Nothing in progress' : '${downloads.active} in progress',
      leading: Icons.arrow_back_rounded,
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 16),
      children: [for (final job in downloads.jobs) _job(job), ..._savedToday()],
    ),
    bottom: Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: PrimaryButton('Save another link', onPressed: () => setState(() => _showJobs = false)),
    ),
  );

  Widget _job(Download job) => Container(
    margin: const EdgeInsets.fromLTRB(24, 0, 24, 12),
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
    decoration: BoxDecoration(color: skin.lav, borderRadius: BorderRadius.circular(24)),
    child: Column(
      children: [
        Row(
          children: [
            Cover(artOf(job.file.url.toString())),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style(15, color: onTint, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    job.file.url.host,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style(13, color: onTint),
                  ),
                ],
              ),
            ),
            if (!job.saving)
              Press(
                child: IconButton(
                  tooltip: job.error == null ? 'Cancel' : 'Dismiss',
                  onPressed: () => downloads.cancel(job),
                  icon: const Icon(Icons.close_rounded, size: 20, color: onTint),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: job.error != null
              ? Row(
                  children: [
                    Expanded(
                      child: Text(job.error!, style: style(12, color: onTint)),
                    ),
                    Press(
                      child: TextButton(
                        onPressed: () => downloads.retry(job),
                        child: Text(
                          'Try again',
                          style: style(13, color: onTint, weight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    LinearProgressIndicator(
                      value: job.saving ? null : job.progress,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                      color: artInk,
                      backgroundColor: Colors.white,
                      semanticsLabel: 'Saving ${job.file.name}',
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          job.saving
                              ? 'Adding to your library'
                              : job.file.size > 0
                              ? '${_megabytes(job.received)} of ${_megabytes(job.file.size)} MB'
                              : '${_megabytes(job.received)} MB',
                          style: style(12, color: onTint),
                        ),
                        Text(
                          job.progress == null ? '' : '${(job.progress! * 100).floor()}%',
                          style: style(12, color: onTint, weight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    ),
  );

  List<Widget> _savedToday() {
    final today = DateUtils.dateOnly(DateTime.now());
    final songs = library.songs.where((s) => s.saved && !s.added.isBefore(today)).toList();
    if (songs.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 10),
        child: Text('Saved today', style: style(18, weight: FontWeight.w900)),
      ),
      for (final (i, song) in songs.indexed)
        SongRow(
          song,
          onTap: () => player.playAll(songs, start: i, from: 'Saved today'),
          trailing: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(Icons.check_rounded, size: 20, color: skin.mute, semanticLabel: 'Saved'),
          ),
        ),
    ];
  }

  Widget _form() {
    final file = _file;
    return HeroScaffold(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Header('Save audio', subtitle: 'Paste a link to an audio file', leading: Icons.close_rounded),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: TextField(
              controller: _link,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              style: style(15),
              onChanged: (_) => setState(_reset),
              onSubmitted: (_) => _lookUp(),
              decoration: InputDecoration(
                hintText: 'https://…/song.mp3',
                hintStyle: style(15, color: skin.mute),
                fillColor: skin.sheet,
                prefixIcon: Icon(Icons.link_rounded, color: skin.mute),
                suffixIcon: file != null
                    ? const Icon(Icons.check_rounded, color: Color(0xFF23804A), semanticLabel: 'Link found')
                    : Press(
                        child: IconButton(
                          tooltip: 'Paste',
                          onPressed: _paste,
                          icon: Icon(Icons.content_paste_rounded, color: skin.mute),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
      body: _error != null
          ? _failed()
          : file != null
          ? _preview(file)
          : ListView(
              padding: const EdgeInsets.fromLTRB(0, 24, 0, 16),
              children: [
                if (_busy)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: CircularProgressIndicator(color: skin.ink, semanticsLabel: 'Looking up the link'),
                    ),
                  )
                else ...[
                  if (downloads.jobs.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                      child: PrimaryButton(
                        'View progress',
                        color: skin.soft,
                        textColor: skin.ink,
                        onPressed: () => setState(() => _showJobs = true),
                      ),
                    ),
                  ..._savedToday(),
                ],
              ],
            ),
      bottom: _error != null
          ? Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrimaryButton('Paste a new link', onPressed: _paste),
                  const SizedBox(height: 12),
                  PrimaryButton('Try again', color: skin.soft, textColor: skin.ink, onPressed: _lookUp),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Save only audio you have the right to keep.',
                    textAlign: TextAlign.center,
                    style: style(12, color: skin.mute),
                  ),
                  if (file != null) ...[
                    const SizedBox(height: 12),
                    PrimaryButton('Save to phone', icon: Icons.save_alt_rounded, onPressed: () => _save(file)),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _failed() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          CircleAvatar(
            radius: 48,
            backgroundColor: skin.cream,
            child: const Icon(Icons.warning_rounded, size: 44, color: Color(0xFFA86412)),
          ),
          const SizedBox(height: 28),
          Text(
            'Couldn’t open this link',
            textAlign: TextAlign.center,
            style: style(20, weight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: style(14, color: skin.mute),
          ),
        ],
      ),
    ),
  );

  Widget _preview(AudioFile file) {
    final playlist = _playlistId == null ? null : library.playlist(_playlistId!);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      children: [
        Container(
          height: 172,
          decoration: BoxDecoration(color: skin.lav, borderRadius: BorderRadius.circular(26)),
          child: const Icon(Icons.music_note_rounded, size: 64, color: artInk),
        ),
        const SizedBox(height: 14),
        Text(
          file.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style(18, weight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          [file.extension.toUpperCase(), if (file.size > 0) '${_megabytes(file.size)} MB', file.url.host].join(', '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style(14, color: skin.mute),
        ),
        const SizedBox(height: 12),
        Material(
          color: skin.soft,
          borderRadius: BorderRadius.circular(20),
          child: Press(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _pickPlaylist,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
                child: Row(
                  children: [
                    Cover(playlist?.art ?? 0),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Add to playlist', style: style(12, color: skin.mute)),
                          const SizedBox(height: 4),
                          Text(
                            playlist?.name ?? 'None',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style(15, weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: skin.mute),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
