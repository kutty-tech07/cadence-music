import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/audio_player_service.dart';

class EqualizerSheet extends StatefulWidget {
  const EqualizerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const EqualizerSheet(),
    );
  }

  @override
  State<EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<EqualizerSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AudioPlayerService>().ensureEqLoaded();
    });
  }

  String _formatHz(double hz) {
    if (hz >= 1000) {
      final k = hz / 1000;
      return '${k.toStringAsFixed(k % 1 == 0 ? 0 : 1)}k';
    }
    return hz.round().toString();
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;
    final bands = audio.eqBands;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Equalizer & Bass Boost',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Hardware Android audio pipeline',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: audio.eqEnabled,
                  onChanged: audio.setEqEnabled,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Preset chips
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: AudioPlayerService.presets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final preset = AudioPlayerService.presets[idx];
                  final selected = audio.activePreset == preset.name;
                  return ChoiceChip(
                    label: Text(preset.name),
                    selected: selected,
                    onSelected: (_) => audio.applyPreset(preset),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Vertical band sliders
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.outline),
              ),
              child: bands.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
                      child: Column(
                        children: [
                          Icon(Icons.graphic_eq_rounded, color: cs.primary, size: 32),
                          const SizedBox(height: 10),
                          Text(
                            'Play a song to initialize your device’s equalizer bands.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onSurface.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(bands.length, (i) {
                        final band = bands[i];
                        final gain = band.gain;
                        return Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${gain > 0 ? '+' : ''}${gain.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(
                                height: 150,
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: Slider(
                                    value: gain.clamp(-15.0, 15.0),
                                    min: -10.0,
                                    max: 10.0,
                                    onChanged: audio.eqEnabled
                                        ? (v) => audio.setBandGain(i, v)
                                        : null,
                                  ),
                                ),
                              ),
                              Text(
                                _formatHz(band.centerFrequency),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
            ),
            const SizedBox(height: 18),

            // Loudness / Bass boost control
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outline),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.speaker_rounded, size: 19),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Loudness / Bass Boost',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '+${audio.loudnessGainDb.toStringAsFixed(1)} dB',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.primary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: audio.loudnessEnabled,
                        onChanged: audio.setLoudnessEnabled,
                      ),
                    ],
                  ),
                  Slider(
                    value: audio.loudnessGainDb,
                    min: 0,
                    max: 10,
                    onChanged: audio.setLoudnessGainDb,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
