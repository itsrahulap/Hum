import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../library.dart';
import '../media.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  bool _busy = false;

  Future<void> _find() async {
    setState(() => _busy = true);
    String? problem;
    try {
      final added = await scanIntoLibrary();
      if (added == null) {
        problem = 'Music access was not allowed. Try again, or start with an empty library.';
      } else {
        if (mounted) toast(context, added == 0 ? 'No music found on this phone yet.' : 'Found ${songCount(added)}.');
        await library.setOnboarded();
      }
    } catch (e) {
      debugPrint('scan failed: $e');
      problem = 'Could not scan this phone. Try again, or start with an empty library.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) toast(context, problem);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: overlayOn(skin.hero),
    child: Scaffold(
      backgroundColor: skin.hero,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CustomPaint(
                          size: Size.square((box.maxHeight * .42).clamp(180.0, 340.0)),
                          painter: _Disc(skin.onHero, skin.lime, skin.hero),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your songs,\non your phone.',
                                style: style(40, color: skin.onHero, weight: FontWeight.w900),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Play what you have, or save new audio from a link. Works offline.',
                                style: style(15, color: skin.fade),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        PrimaryButton(
                          _busy ? 'Looking for music…' : 'Find music on this phone',
                          color: skin.lime,
                          textColor: onTint,
                          onPressed: _busy ? () {} : _find,
                        ),
                        const SizedBox(height: 8),
                        Press(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: skin.onHero,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _busy ? null : library.setOnboarded,
                            child: Text(
                              'Start with an empty library',
                              style: style(14, color: skin.onHero, weight: FontWeight.w500),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Disc extends CustomPainter {
  _Disc(this.ring, this.label, this.hole);
  final Color ring, label, hole;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.width / 340;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = ring.withValues(alpha: .14);
    for (final r in const [130.0, 165.0, 200.0]) {
      canvas.drawCircle(center, r * unit, line);
    }
    for (final (r, color) in [(104.0, onTint), (44.0, label), (8.0, hole)]) {
      canvas.drawCircle(center, r * unit, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Disc old) => old.ring != ring || old.label != label || old.hole != hole;
}
