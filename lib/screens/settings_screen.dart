import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../utils/formatters.dart';
import '../widgets/equalizer_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final dl = context.watch<DownloadProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        children: [
          // Dual Storage Breakdown Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.storage_rounded, color: cs.primary, size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'Dual Storage Usage',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _StorageRow(
                    label: 'App Internal Storage',
                    sublabel: 'Private offline cache inside Cadence',
                    value: Formatters.bytes(lib.totalAppStorageBytes),
                  ),
                  const Divider(height: 18),
                  _StorageRow(
                    label: 'Device Music Folder',
                    sublabel: 'Public Music/Cadence (visible to other apps)',
                    value: Formatters.bytes(lib.totalDeviceStorageBytes),
                  ),
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${lib.dualStoredCount} of ${lib.allSongs.length} songs stored in both',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final repaired = await lib.verifyStorageLinks();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  repaired == 0
                                      ? 'All storage links verified OK'
                                      : 'Updated $repaired broken storage link${repaired > 1 ? 's' : ''}',
                                ),
                              ),
                            );
                          }
                        },
                        child: const Text('Verify Links'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Default Download Mode Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Default Download Destination',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<StorageMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: StorageMode.both, label: Text('Both')),
                        ButtonSegment(value: StorageMode.appOnly, label: Text('App Only')),
                        ButtonSegment(value: StorageMode.deviceOnly, label: Text('Device')),
                      ],
                      selected: {dl.defaultStorageMode},
                      onSelectionChanged: (set) => dl.setDefaultStorageMode(set.first),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Audio & Appearance
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.graphic_eq_rounded),
                  title: const Text('Equalizer & Bass Boost'),
                  subtitle: const Text('5-band hardware EQ presets & loudness enhancer'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => EqualizerSheet.show(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance'),
                  subtitle: Text(
                    lib.themeModeIndex == 0
                        ? 'System default'
                        : (lib.themeModeIndex == 1 ? 'Dark studio' : 'Light'),
                  ),
                  trailing: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Auto', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: 1, label: Text('Dark', style: TextStyle(fontSize: 11))),
                      ButtonSegment(value: 2, label: Text('Light', style: TextStyle(fontSize: 11))),
                    ],
                    selected: {lib.themeModeIndex},
                    onSelectionChanged: (set) => lib.setThemeModeIndex(set.first),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Cadence Music'),
              subtitle: const Text('v1.1.0 · Dual-storage Android audio player, downloader & Track Radar'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageRow extends StatelessWidget {
  const _StorageRow({
    required this.label,
    required this.sublabel,
    required this.value,
  });

  final String label;
  final String sublabel;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Text(
                sublabel,
                style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.62)),
              ),
            ],
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: cs.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
