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
import 'in_app_browser_screen.dart';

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

  Future<void> _submitInput([String? overrideUrl]) async {
    final raw = (overrideUrl ?? _linkCtrl.text).trim();
    if (raw.isEmpty) return;
    FocusScope.of(context).unfocus();
    final radar = context.read<RadarProvider>();
    final res = await radar.fetchLinkOrQuery(raw);
    if (!mounted) return;
    if (res != null) {
      if (overrideUrl == null) _linkCtrl.clear();
      if (res.tracks.length == 1) {
        _openSearchForTrack(res.tracks.first);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Loaded ${res.tracks.length} tracks from ${res.sourceName}',
            ),
          ),
        );
      }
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

  void _openBrowser(String url, {String? title}) {
    InAppBrowserScreen.open(
      context,
      url: url,
      title: title,
      onCaptureLink: (capturedUrl) => _submitInput(capturedUrl),
    );
  }

  void _openSearchForTrack(DetectedTrack track) {
    TrackSearchSheet.show(
      context,
      track: track,
      onUseInDownloads: widget.onUseInDownloads,
      onCaptureFromBrowser: (capturedUrl) => _submitInput(capturedUrl),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radar = context.watch<RadarProvider>();
    final cs = Theme.of(context).colorScheme;

    final list = _playlistOnly
        ? radar.history.where((t) => t.playlistName != null && t.playlistName!.isNotEmpty).toList()
        : radar.history;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Radar & Browser'),
        actions: [
          IconButton(
            onPressed: () => _openBrowser('https://www.google.com', title: 'Browser'),
            icon: const Icon(Icons.public_rounded),
            tooltip: 'Open built-in browser',
          ),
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
          // Song Link / Playlist / Name Fetcher Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Find Song Sites & Download Links',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paste a Spotify, YouTube / YouTube Music, SoundCloud, Deezer, or M3U link — or just type a song name. Cadence fetches details, searches open-audio downloads, and shows site links.',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _linkCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _submitInput(),
                    decoration: InputDecoration(
                      hintText: 'Paste song/playlist link or type "Artist - Song"',
                      prefixIcon: const Icon(Icons.link_rounded),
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
                          onPressed: radar.isFetchingLink ? null : () => _submitInput(),
                          icon: radar.isFetchingLink
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.travel_explore_rounded, size: 18),
                          label: Text(radar.isFetchingLink ? 'Searching...' : 'Fetch Links'),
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

          const SizedBox(height: 14),

          // Built-in Browser Quick Launch Card (Combined Spotify Web + Audio Sites)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.public_rounded, color: cs.secondary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Built-in Browser',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openBrowser('https://www.google.com', title: 'Browser'),
                        child: const Text('Open'),
                      ),
                    ],
                  ),
                  Text(
                    'Browse Spotify Web, music sites, and open-audio archives inside Cadence. Any direct audio link (.mp3/.m4a/.flac/.ogg) you tap gets offered for dual-storage download automatically.',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.library_music_outlined, size: 16),
                        label: const Text('Spotify Web'),
                        onPressed: () => _openBrowser('https://open.spotify.com', title: 'Spotify Web'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.headphones_outlined, size: 16),
                        label: const Text('Internet Archive'),
                        onPressed: () => _openBrowser('https://archive.org/details/audio', title: 'Internet Archive'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.album_outlined, size: 16),
                        label: const Text('Jamendo'),
                        onPressed: () => _openBrowser('https://www.jamendo.com', title: 'Jamendo'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.shopping_bag_outlined, size: 16),
                        label: const Text('Bandcamp'),
                        onPressed: () => _openBrowser('https://bandcamp.com', title: 'Bandcamp'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.play_circle_outline_rounded, size: 16),
                        label: const Text('YouTube Music'),
                        onPressed: () => _openBrowser('https://music.youtube.com', title: 'YouTube Music'),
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
                  'Fetched & Saved Tracks (${list.length})',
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
                'Paste a song or playlist link above, share a link from Spotify, or open the built-in browser to find audio sites.',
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
                            : Icons.travel_explore_rounded,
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
                          icon: const Icon(Icons.open_in_browser_rounded, size: 20),
                          tooltip: 'Show sites & download links',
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
