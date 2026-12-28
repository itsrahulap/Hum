import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../library.dart';
import '../models.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';
import 'queue.dart';
import 'sheets.dart';

class NowPlaying extends StatelessWidget {
  const NowPlaying({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([player, library]),
    builder: (context, _) {
      final song = player.current;
      final light = isDark(skin.hero);
      final accent = light ? skin.lime : skin.btn;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayOn(skin.hero),
        child: Scaffold(
          backgroundColor: skin.hero,
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: SizedBox(
                  height: math.max(box.maxHeight, 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _topBar(context, song),
                      if (song == null)
                        Expanded(
                          child: Center(
                            child: Text(
                              'Nothing playing',
                              style: style(18, color: skin.onHero, weight: FontWeight.w700),
                            ),
                          ),
                        )
                      else ...[
                        Expanded(child: _Dial(accent: accent)),
                        _title(context, song),
                        _controls(song, accent, light ? onTint : skin.onBtn),
                        _upNext(context),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _topBar(BuildContext context, Song? song) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: Row(
      children: [
        Press(
          child: IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.keyboard_arrow_down_rounded, color: skin.onHero, size: 30),
          ),
        ),
        Expanded(
          child: Text(
            song == null ? '' : player.from,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style(15, color: skin.onHero, weight: FontWeight.w700),
          ),
        ),
        if (song == null)
          const SizedBox(width: 48)
        else
          Press(
            child: IconButton(
              tooltip: 'Song options',
              onPressed: () => showSongOptions(context, song),
              icon: Icon(Icons.more_vert_rounded, color: skin.onHero),
            ),
          ),
      ],
    ),
  );

  Widget _title(BuildContext context, Song song) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 16, 24, 0),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style(28, color: skin.onHero, weight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                player.error ?? song.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style(16, color: skin.fade),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Press(
          child: IconButton(
            tooltip: 'Playback speed',
            onPressed: () => showSpeed(context),
            icon: Text(
              speedLabel(player.audio.speed),
              style: style(15, color: skin.onHero, weight: FontWeight.w900),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _mode(Color accent) {
    final (icon, label) = player.shuffle
        ? (Icons.shuffle_rounded, 'Shuffle')
        : switch (player.repeat) {
            LoopMode.off => (Icons.repeat_rounded, 'Repeat off'),
            LoopMode.all => (Icons.repeat_rounded, 'Repeat all'),
            LoopMode.one => (Icons.repeat_one_rounded, 'Repeat one'),
          };
    return Press(
      child: IconButton(
        tooltip: label,
        onPressed: player.cycleMode,
        icon: Icon(icon, color: player.shuffle || player.repeat != LoopMode.off ? accent : skin.fade, size: 28),
      ),
    );
  }

  Widget _controls(Song song, Color accent, Color onAccent) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _mode(accent),
        Press(
          child: IconButton(
            tooltip: 'Previous',
            onPressed: player.previous,
            icon: Icon(Icons.skip_previous_rounded, color: skin.onHero, size: 40),
          ),
        ),
        Press(
          child: IconButton(
            tooltip: player.playing ? 'Pause' : 'Play',
            style: IconButton.styleFrom(backgroundColor: accent, fixedSize: const Size.square(80)),
            onPressed: player.toggle,
            icon: Icon(player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: onAccent, size: 42),
          ),
        ),
        Press(
          child: IconButton(
            tooltip: 'Next',
            onPressed: player.next,
            icon: Icon(Icons.skip_next_rounded, color: skin.onHero, size: 40),
          ),
        ),
        Press(
          child: IconButton(
            tooltip: song.liked ? 'Unlike' : 'Like',
            onPressed: () => library.toggleLike(song),
            icon: Icon(song.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: accent, size: 28),
          ),
        ),
      ],
    ),
  );

  Widget _upNext(BuildContext context) {
    final upcoming = player.upcoming;
    final next = upcoming.isEmpty ? null : player.queue[upcoming.first];
    void open() => push(context, const QueueScreen());
    return Semantics(
      button: true,
      label: 'Open queue',
      child: Press(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < 0) open();
          },
          child: Container(
            decoration: BoxDecoration(
              color: skin.sheet,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Grabber()),
                    const SizedBox(height: 14),
                    Text('Up next', style: style(17, weight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                      decoration: BoxDecoration(color: skin.soft, borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        children: [
                          if (next != null) ...[Cover(next.art, uri: next.uri), const SizedBox(width: 14)],
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 46),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    next?.title ?? 'Nothing else queued',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: style(15, weight: FontWeight.w700),
                                  ),
                                  if (next != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        next.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: style(13, color: skin.mute),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Icon(Icons.queue_music_rounded, color: skin.mute),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _start = math.pi * .75;
const _sweep = math.pi * 1.5;

class _Dial extends StatefulWidget {
  const _Dial({required this.accent});
  final Color accent;
  @override
  State<_Dial> createState() => _DialState();
}

class _DialState extends State<_Dial> {
  final position = player.position;
  double? drag;

  double _fractionAt(Offset point, double side) {
    final d = point - Offset(side / 2, side / 2);
    final turn = (math.atan2(d.dy, d.dx) - _start) % (math.pi * 2);
    if (turn <= _sweep) return turn / _sweep;
    return turn > _sweep + (math.pi * 2 - _sweep) / 2 ? 0 : 1;
  }

  void _seek(double fraction) => player.seek(player.duration * fraction.clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.max(0.0, math.min(box.maxWidth - 24, box.maxHeight));
      final radius = side / 2 - 10;
      return Center(
        child: SizedBox.square(
          dimension: side,
          child: StreamBuilder<Duration>(
            stream: position,
            initialData: player.audio.position,
            builder: (context, snap) {
              final total = player.duration;
              final now = snap.data ?? Duration.zero;
              final value =
                  drag ??
                  (total.inMilliseconds == 0 ? 0.0 : (now.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0));
              final shown = drag == null ? (now > total ? total : now) : total * drag!;
              Duration step(int seconds) {
                final to = shown + Duration(seconds: seconds);
                return to < Duration.zero ? Duration.zero : (to > total ? total : to);
              }

              final timeColor = drag == null ? skin.fade : skin.onHero;
              Widget time(Duration d, double dx) => Positioned(
                left: side / 2 + dx * radius * .7 - 40,
                top: side / 2 + radius * .707 + 16,
                width: 80,
                child: ExcludeSemantics(
                  child: Text(
                    clock(d),
                    textAlign: TextAlign.center,
                    style: style(13, color: timeColor, weight: FontWeight.w500),
                  ),
                ),
              );
              return Semantics(
                slider: true,
                label: 'Seek',
                value: '${clock(shown)} of ${clock(total)}',
                increasedValue: clock(step(10)),
                decreasedValue: clock(step(-10)),
                onIncrease: () => player.seek(step(10)),
                onDecrease: () => player.seek(step(-10)),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onPanDown: (d) {
                    final distance = (d.localPosition - Offset(side / 2, side / 2)).distance;
                    if (distance > radius * .8 && distance < radius + 32) {
                      setState(() => drag = _fractionAt(d.localPosition, side));
                    }
                  },
                  onPanUpdate: (d) {
                    final old = drag;
                    if (old == null) return;
                    final to = _fractionAt(d.localPosition, side);
                    setState(() => drag = (to - old).abs() > .5 ? old.roundToDouble() : to);
                  },
                  onPanEnd: (_) {
                    if (drag != null) _seek(drag!);
                    setState(() => drag = null);
                  },
                  onPanCancel: () => setState(() => drag = null),
                  child: Stack(
                    children: [
                      Positioned.fill(child: CustomPaint(painter: _ArcPainter(value, widget.accent, skin.glass))),
                      Center(
                        child: _Record(size: radius * 1.707, spinning: player.playing, uri: player.current?.uri),
                      ),
                      time(shown, -1),
                      time(total, 1),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.value, this.accent, this.track);
  final double value;
  final Color accent, track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 10;
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, line..color = track);
    canvas.drawArc(rect, _start, _sweep * value, false, line..color = accent);
    final angle = _start + _sweep * value;
    canvas.drawCircle(center + Offset(math.cos(angle), math.sin(angle)) * radius, 10, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.value != value || old.accent != accent || old.track != track;
}

class _Record extends StatefulWidget {
  const _Record({required this.size, required this.spinning, this.uri});
  final String? uri;
  final double size;
  final bool spinning;
  @override
  State<_Record> createState() => _RecordState();
}

class _RecordState extends State<_Record> with SingleTickerProviderStateMixin {
  late final turns = AnimationController(vsync: this, duration: const Duration(seconds: 8));

  void _sync() {
    if (!widget.spinning || MediaQuery.disableAnimationsOf(context)) {
      turns.stop();
    } else if (!turns.isAnimating) {
      turns.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Record old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: turns,
    child: RepaintBoundary(
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size.square(math.max(0, widget.size)), painter: _RecordPainter(skin.lav)),
          ClipOval(
            child: Art(widget.uri, size: math.max(0, widget.size) * 116 / 280, fallback: const SizedBox.shrink()),
          ),
          Container(
            width: math.max(0, widget.size) * 12 / 280,
            height: math.max(0, widget.size) * 12 / 280,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: artInk),
          ),
        ],
      ),
    ),
  );
}

class _RecordPainter extends CustomPainter {
  _RecordPainter(this.label);
  final Color label;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.width / 280;
    Paint fill(Color c) => Paint()..color = c;
    Paint ring(Color c, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * unit
      ..color = c;
    canvas.drawCircle(center, 140 * unit, fill(onTint));
    for (var r = 68; r < 136; r += 9) {
      canvas.drawCircle(center, r * unit, ring(Colors.white.withValues(alpha: .1), 1));
    }
    final shine = ring(Colors.white.withValues(alpha: .14), 26)..strokeCap = StrokeCap.round;
    for (final a in [-math.pi * .3, math.pi * .7]) {
      canvas.drawArc(Rect.fromCircle(center: center, radius: 99 * unit), a, .35, false, shine);
    }
    canvas.drawCircle(center, 58 * unit, fill(label));
    canvas.drawCircle(center, 40 * unit, ring(artInk, 6));
    canvas.drawCircle(center, 22 * unit, ring(artInk, 6));
    canvas.drawCircle(center, 6 * unit, fill(artInk));
    canvas.drawCircle(center + Offset(0, -49 * unit), 4 * unit, fill(artInk));
  }

  @override
  bool shouldRepaint(_RecordPainter old) => old.label != label;
}
