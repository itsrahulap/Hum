import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../player.dart';
import '../theme.dart';
import '../widgets.dart';

const _presets = {
  'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
  'Bass': [6.0, 4.0, 0.0, 0.0, 0.0],
  'Treble': [0.0, 0.0, 0.0, 4.0, 6.0],
  'Vocal': [-2.0, 1.0, 4.0, 3.0, -1.0],
  'Rock': [5.0, 2.0, -1.0, 2.0, 4.0],
};

List<double> _fit(List<double> curve, AndroidEqualizerParameters p) => [
  for (var i = 0; i < p.bands.length; i++)
    curve[p.bands.length < 2 ? 0 : (i * (curve.length - 1) / (p.bands.length - 1)).round()].clamp(
      p.minDecibels,
      p.maxDecibels,
    ),
];

String _hz(double hz) => hz < 1000 ? '${hz.round()} Hz' : '${(hz / 1000).toStringAsFixed(1)} kHz';

class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});
  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  void _turn(bool on) {
    player.equalizer.setEnabled(on);
    library.setEqualizer(on: on);
    setState(() {});
  }

  void _keep(AndroidEqualizerParameters p) => library.setEqualizer(gains: [for (final b in p.bands) b.gain]);

  Future<void> _preset(AndroidEqualizerParameters p, List<double> curve) async {
    final applied = player.setGains(p, _fit(curve, p));
    if (!library.eqOn) _turn(true);
    await applied;
    _keep(p);
    if (mounted) setState(() {});
  }

  int _selected(AndroidEqualizerParameters p) => _presets.values.toList().indexWhere((curve) {
    final gains = _fit(curve, p);
    return [for (var i = 0; i < gains.length; i++) i].every((i) => (p.bands[i].gain - gains[i]).abs() < .1);
  });

  Widget _band(AndroidEqualizerParameters p, AndroidEqualizerBand band) {
    final gain = band.gain.clamp(p.minDecibels, p.maxDecibels);
    final label = '${gain > 0 ? '+' : ''}${gain.toStringAsFixed(1)} dB';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_hz(band.centerFrequency), style: style(14, weight: FontWeight.w700)),
              ),
              Text(label, style: style(13, color: skin.mute)),
            ],
          ),
          Slider(
            padding: const EdgeInsets.symmetric(vertical: 12),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            min: p.minDecibels,
            max: p.maxDecibels,
            value: gain,
            semanticFormatterCallback: (v) => '${_hz(band.centerFrequency)}, ${v.toStringAsFixed(1)} decibels',
            onChanged: library.eqOn
                ? (v) {
                    band.setGain(v);
                    setState(() {});
                  }
                : null,
            onChangeEnd: (_) => _keep(p),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => HeroScaffold(
    header: const Header('Equalizer', leading: Icons.arrow_back_rounded),
    body: SafeArea(
      top: false,
      child: FutureBuilder(
        future: player.equalizer.parameters,
        builder: (context, snap) {
          final p = snap.data;
          if (p == null) {
            return const Empty(Icons.tune_rounded, 'Equalizer not ready', 'Play a song, then adjust the sound here.');
          }
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Equalizer', style: style(17, weight: FontWeight.w900)),
                    ),
                    Press(
                      child: Switch(
                        value: library.eqOn,
                        onChanged: _turn,
                        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Pills(
                _presets.keys.toList(),
                selected: _selected(p),
                onSelected: (i) => _preset(p, _presets.values.elementAt(i)),
              ),
              const SizedBox(height: 16),
              for (final band in p.bands) _band(p, band),
            ],
          );
        },
      ),
    ),
  );
}
