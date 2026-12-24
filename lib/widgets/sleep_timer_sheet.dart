import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/audio_player_service.dart';
import '../utils/formatters.dart';

class SleepTimerSheet extends StatelessWidget {
  const SleepTimerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => const SleepTimerSheet(),
    );
  }

  static const _presetMinutes = [5, 10, 15, 30, 45, 60];

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;
    final rem = audio.sleepRemaining;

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
                  child: Text(
                    'Sleep Timer',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                if (rem != null || audio.sleepAtEndOfTrack)
                  TextButton(
                    onPressed: () {
                      audio.cancelSleepTimer();
                      Navigator.pop(context);
                    },
                    child: const Text('Turn Off'),
                  ),
              ],
            ),
            if (rem != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bedtime_rounded, color: cs.primary, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Pausing in ${Formatters.duration(rem)} (with gentle fade-out)',
                      style: TextStyle(
                        color: cs.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _presetMinutes.map((mins) {
                return ActionChip(
                  avatar: const Icon(Icons.timer_outlined, size: 16),
                  label: Text('$mins min'),
                  onPressed: () {
                    audio.startSleepTimer(Duration(minutes: mins));
                    Navigator.pop(context);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.music_off_rounded,
                color: audio.sleepAtEndOfTrack ? cs.primary : cs.onSurface.withValues(alpha: 0.7),
              ),
              title: const Text('Stop at end of current song'),
              trailing: Switch(
                value: audio.sleepAtEndOfTrack,
                onChanged: (v) {
                  audio.setSleepAtEndOfTrack(v);
                  if (v) Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
