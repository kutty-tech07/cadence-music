import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/detected_track.dart';
import '../providers/download_provider.dart';
import '../providers/radar_provider.dart';
import '../services/track_radar_service.dart';
import '../utils/formatters.dart';

class TrackSearchSheet extends StatefulWidget {
  const TrackSearchSheet({
    super.key,
    required this.track,
    required this.onUseInDownloads,
    this.scrollController,
  });

  final DetectedTrack track;
  final void Function(String title, String artist, String? url) onUseInDownloads;
  final ScrollController? scrollController;

  static Future<void> show(
    BuildContext context, {
    required DetectedTrack track,
    required void Function(String title, String artist, String? url) onUseInDownloads,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (_, controller) => TrackSearchSheet(
          track: track,
          onUseInDownloads: onUseInDownloads,
          scrollController: controller,
        ),
      ),
    );
  }

  @override
  State<TrackSearchSheet> createState() => _TrackSearchSheetState();
}

class _TrackSearchSheetState extends State<TrackSearchSheet> {
  bool _loading = true;
  String? _error;
  List<OnlineAudioResult> _archiveResults = const [];

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final hits = await TrackRadarService.instance.searchInternetArchive(
        title: widget.track.title,
        artist: widget.track.artist,
      );
      if (!mounted) return;
      setState(() {
        _archiveResults = hits;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Open-audio search unavailable right now.';
        _loading = false;
      });
    }
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $label')),
    );
  }

  void _startDirectDownload(String url, {String? customTitle, String? customArtist}) {
    final dl = context.read<DownloadProvider>();
    final radar = context.read<RadarProvider>();
    dl.enqueueDirectDownload(
      url: url,
      title: customTitle ?? widget.track.title,
      artist: customArtist ?? widget.track.artist,
      album: widget.track.album.isNotEmpty ? widget.track.album : 'Cadence Downloads',
      coverUrl: widget.track.coverUrl,
      storageMode: dl.defaultStorageMode,
    );
    radar.markDownloaded(widget.track.id, 'queued');
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Downloading "${widget.track.title}" → ${dl.defaultStorageMode.label}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final links = TrackRadarService.instance.buildSearchLinks(
      title: widget.track.title,
      artist: widget.track.artist,
    );

    return SafeArea(
      child: Column(
        children: [
          const SizedBox(height: 12),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${widget.track.artist}${widget.track.sourceApp.isNotEmpty ? ' · from ${widget.track.sourceApp}' : ''}',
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
                IconButton(
                  onPressed: () => _copy(widget.track.searchQuery, 'track name'),
                  icon: const Icon(Icons.copy_rounded, size: 19),
                  tooltip: 'Copy track name',
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                // If track came from M3U with a direct audio URL
                if (widget.track.directAudioUrl != null &&
                    widget.track.directAudioUrl!.isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded, color: cs.secondary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Direct Stream / File Link Found',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  widget.track.directAudioUrl!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: cs.onSurface.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () => _startDirectDownload(widget.track.directAudioUrl!),
                            child: const Text('Download'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Quick pre-fill into Downloads tab
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onUseInDownloads(
                        widget.track.title,
                        widget.track.artist,
                        widget.track.directAudioUrl,
                      );
                    },
                    icon: const Icon(Icons.download_for_offline_outlined, size: 18),
                    label: const Text('Paste Custom Direct URL with This Track Info'),
                  ),
                ),

                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Open-Audio Matches (Internet Archive)',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (!_loading)
                      IconButton(
                        onPressed: _search,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        tooltip: 'Search again',
                      ),
                  ],
                ),
                Text(
                  'Public-domain & Creative Commons recordings you can download directly.',
                  style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 10),

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 22),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  Text(_error!, style: TextStyle(fontSize: 12, color: cs.error))
                else if (_archiveResults.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cs.outline),
                    ),
                    child: Text(
                      'No direct open-audio match found on Internet Archive for this exact title. Use the links below to find official sources or DRM-free stores.',
                      style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.7)),
                    ),
                  )
                else
                  ..._archiveResults.map((hit) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hit.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  hit.artist,
                                  if (hit.formatLabel != null) hit.formatLabel!,
                                  if (hit.sizeBytes > 0) Formatters.bytes(hit.sizeBytes),
                                  if (hit.durationMs > 0) Formatters.durationMs(hit.durationMs),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (hit.isDirectDownload && hit.directDownloadUrl != null)
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: () => _startDirectDownload(
                                        hit.directDownloadUrl!,
                                        customTitle: hit.title,
                                        customArtist: hit.artist,
                                      ),
                                      icon: const Icon(Icons.download_rounded, size: 16),
                                      label: const Text('Download'),
                                    ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () => TrackRadarService.instance.openExternalUrl(
                                      hit.pageUrl,
                                    ),
                                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                                    label: const Text('Open Page'),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () => _copy(
                                      hit.directDownloadUrl ?? hit.pageUrl,
                                      'link',
                                    ),
                                    icon: const Icon(Icons.copy_rounded, size: 15),
                                    label: const Text('Copy Link'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 18),
                const Text(
                  'Search & Official Links',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < links.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          dense: true,
                          leading: Icon(
                            links[i].kind == 'open_audio'
                                ? Icons.library_music_outlined
                                : links[i].kind == 'store'
                                    ? Icons.shopping_bag_outlined
                                    : links[i].kind == 'stream'
                                        ? Icons.play_circle_outline_rounded
                                        : Icons.search_rounded,
                            size: 20,
                            color: links[i].kind == 'open_audio' ? cs.secondary : cs.primary,
                          ),
                          title: Text(
                            links[i].label,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            links[i].subtitle,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.copy_rounded, size: 17),
                                tooltip: 'Copy link',
                                onPressed: () => _copy(links[i].url, links[i].label),
                              ),
                              IconButton(
                                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                                tooltip: 'Open in browser',
                                onPressed: () => TrackRadarService.instance.openExternalUrl(
                                  links[i].url,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
