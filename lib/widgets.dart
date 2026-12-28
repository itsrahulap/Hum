import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'media.dart';
import 'models.dart';
import 'player.dart';
import 'screens/now_playing.dart';
import 'screens/selection.dart';
import 'screens/sheets.dart';
import 'theme.dart';

Future<void> push(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

void toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

TextStyle style(double size, {Color? color, FontWeight weight = FontWeight.w400}) =>
    TextStyle(fontSize: size, color: color ?? skin.ink, fontWeight: weight, height: 1.2);

class Cover extends StatelessWidget {
  const Cover(this.kind, {super.key, this.uri, this.size = 46, this.radius = 14});
  final int kind;
  final String? uri;
  final double size, radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Art(
      uri,
      size: size,
      fallback: CustomPaint(size: Size.square(size), painter: _CoverPainter(kind % 4, skin.tints)),
    ),
  );
}

class Art extends StatelessWidget {
  const Art(this.uri, {super.key, required this.size, required this.fallback});
  final String? uri;
  final double size;
  final Widget fallback;
  @override
  Widget build(BuildContext context) {
    final from = uri;
    if (from == null || !from.startsWith('content:') || SongArt.missing.contains(from)) return fallback;
    return Image(
      image: SongArt(from, size > 64 ? 512 : 192),
      width: size,
      height: size,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      frameBuilder: (_, child, frame, _) => frame == null ? fallback : child,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.kind, this.tints);
  final int kind;
  final List<Color> tints;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    canvas.drawRect(Offset.zero & size, Paint()..color = tints[kind]);
    final fill = Paint()..color = artInk;
    switch (kind) {
      case 0:
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = side * .07
          ..color = artInk;
        for (final k in [.3, .55, .8]) {
          canvas.drawCircle(Offset(side, side), side * k, ring);
        }
      case 1:
        for (final (i, v) in const [.35, .7, .5, .85].indexed) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(side * (.18 + .18 * i), side * (1 - v), side * .1, side * v),
              Radius.circular(side * .05),
            ),
            fill,
          );
        }
      case 2:
        canvas.drawCircle(Offset(side / 2, side), side * .5, fill);
        canvas.drawCircle(Offset(side / 2, side), side * .2, Paint()..color = tints[1]);
      default:
        canvas.drawCircle(Offset(side * .38, side * .45), side * .26, fill);
        canvas.drawCircle(Offset(side * .65, side * .62), side * .26, Paint()..color = tints[0].withValues(alpha: .9));
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.kind != kind || old.tints != tints;
}

class _Grooves extends CustomPainter {
  _Grooves(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color.withValues(alpha: .14);
    for (final r in [46.0, 72.0, 98.0, 124.0]) {
      canvas.drawCircle(Offset(size.width - 28, 20), r, ring);
    }
  }

  @override
  bool shouldRepaint(_Grooves old) => old.color != color;
}

class TabEntrance extends InheritedWidget {
  const TabEntrance({super.key, required this.animation, required super.child});
  final Animation<double> animation;
  @override
  bool updateShouldNotify(TabEntrance old) => old.animation != animation;
}

class _Entering extends StatelessWidget {
  const _Entering(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final animation = context.dependOnInheritedWidgetOfExactType<TabEntrance>()?.animation ?? kAlwaysCompleteAnimation;
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, child) => Transform.translate(offset: Offset(0, 24 * (1 - animation.value)), child: child),
        child: child,
      ),
    );
  }
}

class HeroScaffold extends StatelessWidget {
  const HeroScaffold({super.key, required this.header, required this.body, this.bottom, this.color});
  final Widget header, body;
  final Widget? bottom;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final back = color ?? skin.hero;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayOn(back),
      child: Scaffold(
        backgroundColor: back,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRect(
              child: CustomPaint(
                painter: color == null ? _Grooves(skin.onHero) : null,
                child: SafeArea(bottom: false, child: header),
              ),
            ),
            Expanded(
              child: Material(
                color: skin.sheet,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
                clipBehavior: Clip.antiAlias,
                child: _Entering(MediaQuery.removePadding(context: context, removeTop: true, child: body)),
              ),
            ),
            if (bottom != null)
              ColoredBox(
                color: skin.sheet,
                child: SafeArea(top: false, child: bottom!),
              ),
          ],
        ),
      ),
    );
  }
}

class Header extends StatelessWidget {
  const Header(this.title, {super.key, this.subtitle, this.leading, this.action});
  final String title;
  final String? subtitle;
  final IconData? leading;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 12, 16, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (leading != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Press(
              child: IconButton(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                tooltip: 'Back',
                onPressed: () => Navigator.pop(context),
                icon: Icon(leading, color: skin.onHero),
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: style(32, color: skin.onHero, weight: FontWeight.w900),
              ),
            ),
            ?action,
          ],
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(subtitle!, style: style(15, color: skin.fade)),
          ),
      ],
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, required this.onPressed, this.icon, this.color, this.textColor});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color, textColor;
  @override
  Widget build(BuildContext context) => Press(
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color ?? skin.btn,
        foregroundColor: textColor ?? skin.onBtn,
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(21)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Padding(padding: const EdgeInsets.only(right: 10), child: Icon(icon)),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}

class Pills extends StatelessWidget {
  const Pills(this.labels, {super.key, required this.selected, required this.onSelected});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Row(
      children: [
        for (final (i, label) in labels.indexed)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: i == selected,
              child: Press(
                child: GestureDetector(
                  onTap: () => onSelected(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: i == selected ? skin.btn : skin.soft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      label,
                      style: style(13, color: i == selected ? skin.onBtn : skin.ink, weight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class Grabber extends StatelessWidget {
  const Grabber({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 4,
    decoration: BoxDecoration(color: skin.line, borderRadius: BorderRadius.circular(2)),
  );
}

class DragHandle extends StatelessWidget {
  const DragHandle(this.index, {super.key});
  final int index;
  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
    index: index,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Icon(Icons.drag_handle_rounded, color: skin.mute, semanticLabel: 'Drag to reorder'),
    ),
  );
}

class SongRow extends StatelessWidget {
  const SongRow(this.song, {super.key, required this.onTap, this.trailing, this.fill, this.selection, this.handle});
  final Song song;
  final VoidCallback onTap;
  final Widget? trailing;
  final Color? fill;
  final Selection? selection;
  final Widget? handle;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final now = player.current?.id == song.id;
      final ink = fill == null ? skin.ink : onTint;
      final selecting = selection?.active ?? false;
      final picked = selection?.ids.contains(song.id) ?? false;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Material(
          color: fill ?? (now || picked ? skin.soft : Colors.transparent),
          borderRadius: BorderRadius.circular(20),
          child: Press(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: selecting ? () => selection!.toggle(song) : onTap,
              onLongPress: () => selection == null ? showSongOptions(context, song) : selection!.toggle(song),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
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
                            style: style(15, color: ink, weight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style(13, color: fill == null ? skin.mute : onTint),
                          ),
                        ],
                      ),
                    ),
                    if (now)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.equalizer_rounded, color: ink, semanticLabel: 'Now playing'),
                      ),
                    if (selecting)
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(
                          picked ? Icons.check_circle_rounded : Icons.circle_outlined,
                          size: 28,
                          color: picked ? Theme.of(context).colorScheme.primary : skin.mute,
                          semanticLabel: picked ? 'Selected' : 'Not selected',
                        ),
                      )
                    else ...[
                      trailing ??
                          Press(
                            child: IconButton(
                              tooltip: 'Song options',
                              icon: Icon(Icons.more_vert_rounded, color: fill == null ? skin.mute : onTint, size: 20),
                              onPressed: () => showSongOptions(context, song),
                            ),
                          ),
                      ?handle,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final song = player.current;
      if (song == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
        child: Material(
          color: skin.lav,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: Press(
            child: InkWell(
              onTap: () => push(context, const NowPlaying()),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 4, 6),
                    child: Row(
                      children: [
                        Cover(song.art, uri: song.uri, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style(14, color: onTint, weight: FontWeight.w700),
                              ),
                              Text(
                                player.error ?? song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: style(12, color: onTint),
                              ),
                            ],
                          ),
                        ),
                        Press(
                          child: IconButton(
                            tooltip: player.playing ? 'Pause' : 'Play',
                            onPressed: player.toggle,
                            icon: Icon(
                              player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: onTint,
                              size: 30,
                            ),
                          ),
                        ),
                        Press(
                          child: IconButton(
                            tooltip: 'Next',
                            onPressed: player.next,
                            icon: const Icon(Icons.skip_next_rounded, color: onTint, size: 30),
                          ),
                        ),
                      ],
                    ),
                  ),
                  StreamBuilder<Duration>(
                    stream: player.position,
                    builder: (_, snap) {
                      final total = player.duration.inMilliseconds;
                      return LinearProgressIndicator(
                        minHeight: 3,
                        value: total == 0 ? 0 : ((snap.data?.inMilliseconds ?? 0) / total).clamp(0.0, 1.0),
                        color: artInk,
                        backgroundColor: artInk.withValues(alpha: .18),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, this.message, {super.key, this.action, this.onAction});
  final IconData icon;
  final String title, message;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 48,
            backgroundColor: skin.cream,
            child: Icon(icon, size: 40, color: artInk),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: style(20, weight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: style(14, color: skin.mute),
          ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: PrimaryButton(action!, onPressed: onAction),
            ),
        ],
      ),
    ),
  );
}

class Press extends StatefulWidget {
  const Press({super.key, required this.child});
  final Widget child;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  Offset? _down;

  void _set(Offset? down) {
    if (mounted && down != _down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) => _set(e.position),
    onPointerMove: (e) {
      if (_down != null && (e.position - _down!).distance > kTouchSlop) _set(null);
    },
    onPointerUp: (_) {
      if (_down != null) HapticFeedback.lightImpact();
      _set(null);
    },
    onPointerCancel: (_) => _set(null),
    child: AnimatedScale(
      scale: _down == null ? 1 : .94,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}
