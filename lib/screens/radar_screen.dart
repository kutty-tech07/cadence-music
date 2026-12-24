import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/detected_track.dart';
import '../providers/radar_provider.dart';
import '../services/track_radar_service.dart';
import '../utils/formatters.dart';
import '../widgets/track_search_sheet.dart';

class RadarScreen extends StatefulWidget {
  const RadarScreen({
    super.key,
    required this.onUseInDownloads,
  });

  final void Function(String title, String artist, String? url) onUseInDownloads;

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen> {
  final _linkCtrl = TextEditingController();
  bool _playlistOnly = false;

  @override
  void dispose() {
    _linkCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteLink() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() => _linkCtrl.text = data.text!.trim());
    }
  }

  Future<void> _fetchLink() async {
    final raw = _linkCtrl.text.trim();
    if (raw.isEmpty) return;
    FocusScope.of(context).unfocus();
    final radar = context.read<RadarProvider>();
    final res = await radar.fetchLink(raw);
    if (!mounted) return;
    if (res != null) {
      _linkCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Loaded ${res.tracks.length} item${res.tracks.length == 1 ? '' : 's'} from ${res.sourceName}',
          ),
        ),
      );
    }
  }

  Future<void> _importPlaylistFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt', 'm3u', 'm3u8'],
    );
    if (files.isEmpty || !mounted) return;
    final file = files.first;
    final path = file.path;
    if (path == null) return;

    try {
      final content = await File(path).readAsString();
      final name = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      final tracks = TrackRadarService.instance.parseCsvOrTextPlaylist(
        content,
        playlistName: name,
      );
      if (tracks.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No tracks found in that file.')),
          );
        }
        return;
      }
      if (!mounted) return;
      await context.read<RadarProvider>().addTracks(tracks);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported ${tracks.length} tracks from "$name"')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not read file: $e')),
        );
      }
    }
  }

  void _openSearchForTrack(DetectedTrack track) {
    TrackSearchSheet.show(
      context,
      track: track,
      onUseInDownloads: widget.onUseInDownloads,
    );
  }

  @override
  Widget build(BuildContext context) {
    final radar = context.watch<RadarProvider>();
    final cs = Theme.of(context).colorScheme;
    final live = radar.liveTrack;

    final list = _playlistOnly
        ? radar.history.where((t) => t.playlistName != null && t.playlistName!.isNotEmpty).toList()
        : radar.history;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Radar'),
        actions: [
          IconButton(
            onPressed: _importPlaylistFile,
            icon: const Icon(Icons.upload_file_rounded),
            tooltip: 'Import CSV / TXT / M3U playlist',
          ),
          if (radar.history.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'clear') radar.clearHistory();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'clear', child: Text('Clear history')),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        children: [
          // Live Now-Playing Detector Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        radar.listenerEnabled
                            ? Icons.radar_rounded
                            : Icons.notifications_off_outlined,
                        color: radar.listenerEnabled ? cs.secondary : cs.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          radar.listenerEnabled
                              ? 'Now-Playing Detector Active'
                              : 'Enable Now-Playing Detector',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (radar.listenerEnabled)
                        Switch(
                          value: radar.autoCapture,
                          onChanged: radar.setAutoCapture,
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (!radar.listenerEnabled) ...[
                    Text(
                      'Grant Notification Access so Cadence can detect the song title, artist, and album playing in Spotify, YouTube Music, Apple Music, JioSaavn, VLC, and more. Everything stays on your device.',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => TrackRadarService.instance.openListenerSettings(),
                      icon: const Icon(Icons.settings_outlined, size: 18),
                      label: const Text('Enable Notification Access'),
                    ),
                  ] else if (live != null) ...[
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outline),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: cs.secondary.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              live.isPlaying ? Icons.graphic_eq_rounded : Icons.pause_rounded,
                              color: cs.secondary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  live.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${live.artist} · ${live.sourceApp}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurface.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: () async {
                              final saved = await radar.saveCurrentLiveTrack();
                              if (!mounted) return;
                              _openSearchForTrack(saved);
                            },
                            child: const Text('Find'),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Auto-save is ${radar.autoCapture ? 'on' : 'off'}. Play a song in Spotify or any player to capture it here.',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: radar.refreshPermissionAndTrack,
                          icon: const Icon(Icons.refresh_rounded, size: 19),
                          tooltip: 'Check now playing',
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Fetch Playlist / Track Link Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Fetch Track or Playlist Link',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paste a Deezer playlist/album/track link, Spotify link, or M3U/M3U8 playlist URL — or import a CSV/TXT tracklist.',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _linkCtrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: 'https://open.spotify.com/... or deezer.com/playlist/...',
                      prefixIcon: const Icon(Icons.playlist_add_check_rounded),
                      suffixIcon: IconButton(
                        onPressed: _pasteLink,
                        icon: const Icon(Icons.content_paste_rounded, size: 19),
                        tooltip: 'Paste',
                      ),
                    ),
                  ),
                  if (radar.linkError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      radar.linkError!,
                      style: TextStyle(fontSize: 12, color: cs.error),
                    ),
                  ],
                  if (radar.lastPlaylist?.note != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        radar.lastPlaylist!.note!,
                        style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.85)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: radar.isFetchingLink ? null : _fetchLink,
                          icon: radar.isFetchingLink
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.travel_explore_rounded, size: 18),
                          label: Text(radar.isFetchingLink ? 'Fetching...' : 'Fetch Details'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _importPlaylistFile,
                        icon: const Icon(Icons.file_open_outlined, size: 18),
                        label: const Text('CSV/M3U'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // History Header
          Row(
            children: [
              Expanded(
                child: Text(
                  'Detected & Imported (${list.length})',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              FilterChip(
                label: const Text('Playlists'),
                selected: _playlistOnly,
                onSelected: (v) => setState(() => _playlistOnly = v),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (list.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outline),
              ),
              child: Text(
                'No tracks captured yet. Play a song in another app, share a link to Cadence, or import a playlist above.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: cs.onSurface.withValues(alpha: 0.65)),
              ),
            )
          else
            ...list.map((track) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    onTap: () => _openSearchForTrack(track),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: (track.isDownloaded ? cs.secondary : cs.primary)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        track.isDownloaded
                            ? Icons.check_circle_outline_rounded
                            : Icons.search_rounded,
                        color: track.isDownloaded ? cs.secondary : cs.primary,
                      ),
                    ),
                    title: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [
                        track.artist,
                        track.playlistName != null ? 'Playlist: ${track.playlistName}' : track.sourceApp,
                        if (track.durationMs > 0) Formatters.durationMs(track.durationMs),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => _openSearchForTrack(track),
                          icon: const Icon(Icons.travel_explore_rounded, size: 20),
                          tooltip: 'Search links & downloads',
                        ),
                        IconButton(
                          onPressed: () => radar.deleteTrack(track.id),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          tooltip: 'Remove',
                        ),
                      ],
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
