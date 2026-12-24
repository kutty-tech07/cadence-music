import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/detected_track.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../services/audio_player_service.dart';
import '../widgets/track_search_sheet.dart';

class ListeningHistoryScreen extends StatelessWidget {
  const ListeningHistoryScreen({super.key, this.onJumpToDownloads});
  final VoidCallback? onJumpToDownloads;

  void _copyHistoryCsv(BuildContext context, LibraryProvider lib) {
    final buf = StringBuffer('Title,Artist,Album,Played At\n');
    for (final e in lib.playHistory) {
      String esc(String s) => '"${s.replaceAll('"', '""')}"';
      buf.writeln('${esc(e.title)},${esc(e.artist)},${esc(e.album)},${e.playedAt.toIso8601String()}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied listening history as CSV')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final audio = context.read<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;
    final history = lib.playHistory;
    final topArtists = lib.topArtists;
    final dateFmt = DateFormat('MMM d, h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Listening History'),
        actions: [
          if (history.isNotEmpty) ...[
            IconButton(
              onPressed: () => _copyHistoryCsv(context, lib),
              icon: const Icon(Icons.copy_all_rounded),
              tooltip: 'Copy history CSV',
            ),
            IconButton(
              onPressed: () async {
                await lib.clearPlayHistory();
              },
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear history',
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // Summary Stats Row
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Plays', style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.65))),
                        const SizedBox(height: 4),
                        Text(
                          '${lib.totalPlays}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Songs Tracked', style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.65))),
                        const SizedBox(height: 4),
                        Text(
                          '${lib.allSongs.length}',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: cs.secondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (topArtists.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Top Artists Played in Cadence',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: topArtists.take(8).map((item) {
                return Chip(
                  avatar: CircleAvatar(
                    backgroundColor: cs.primary.withValues(alpha: 0.2),
                    child: Text(
                      '${item.plays}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cs.primary),
                    ),
                  ),
                  label: Text(item.artist),
                );
              }).toList(),
            ),
          ],

          const SizedBox(height: 18),
          Text(
            'Recently Played (${history.length})',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),

          if (history.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outline),
              ),
              child: Text(
                'Songs played inside Cadence Music will appear here automatically with timestamps and quick site lookup.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: cs.onSurface.withValues(alpha: 0.65)),
              ),
            )
          else
            ...history.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    onTap: () {
                      final song = lib.allSongs.where((s) => s.id == entry.songId).firstOrNull;
                      if (song != null) {
                        audio.playSong(song);
                      }
                    },
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.history_rounded, color: cs.primary, size: 20),
                    ),
                    title: Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${entry.artist} · ${dateFmt.format(entry.playedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.65)),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.travel_explore_rounded, size: 20),
                      tooltip: 'Choose site for this song',
                      onPressed: () {
                        final track = DetectedTrack(
                          id: 'hist_${entry.songId}_${entry.playedAt.millisecondsSinceEpoch}',
                          title: entry.title,
                          artist: entry.artist,
                          album: entry.album,
                          sourceApp: 'Cadence Player',
                          detectedAt: entry.playedAt,
                        );
                        TrackSearchSheet.show(
                          context,
                          track: track,
                          onUseInDownloads: (t, a, u) {
                            context.read<DownloadProvider>().setPrefill(title: t, artist: a, url: u);
                            Navigator.pop(context);
                            onJumpToDownloads?.call();
                          },
                        );
                      },
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
