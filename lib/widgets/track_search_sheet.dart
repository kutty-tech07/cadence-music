import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/detected_track.dart';
import '../providers/download_provider.dart';
import '../providers/radar_provider.dart';
import '../screens/in_app_browser_screen.dart';
import '../services/track_radar_service.dart';
import '../utils/formatters.dart';
import 'add_custom_source_dialog.dart';

class TrackSearchSheet extends StatefulWidget {
  const TrackSearchSheet({
    super.key,
    required this.track,
    required this.onUseInDownloads,
    this.onCaptureFromBrowser,
    this.scrollController,
  });

  final DetectedTrack track;
  final void Function(String title, String artist, String? url) onUseInDownloads;
  final void Function(String url)? onCaptureFromBrowser;
  final ScrollController? scrollController;

  static Future<void> show(
    BuildContext context, {
    required DetectedTrack track,
    required void Function(String title, String artist, String? url) onUseInDownloads,
    void Function(String url)? onCaptureFromBrowser,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.80,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (_, controller) => TrackSearchSheet(
          track: track,
          onUseInDownloads: onUseInDownloads,
          onCaptureFromBrowser: onCaptureFromBrowser,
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
    } catch (_) {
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

  void _openInAppBrowser(String url, String title) {
    Navigator.pop(context);
    InAppBrowserScreen.open(
      context,
      url: url,
      title: title,
      onCaptureLink: widget.onCaptureFromBrowser,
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
                        '${widget.track.artist}${widget.track.sourceApp.isNotEmpty ? ' · ${widget.track.sourceApp}' : ''}',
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
                                  'Direct Audio Link Ready',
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
                  const SizedBox(height: 12),
                ],

                // Quick actions: Original source link + Downloads pre-fill
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (widget.track.sourceUrl != null && widget.track.sourceUrl!.startsWith('http'))
                      FilledButton.tonalIcon(
                        onPressed: () => _openInAppBrowser(widget.track.sourceUrl!, widget.track.title),
                        icon: const Icon(Icons.public_rounded, size: 17),
                        label: const Text('Open Original Link'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onUseInDownloads(
                          widget.track.title,
                          widget.track.artist,
                          widget.track.directAudioUrl,
                        );
                      },
                      icon: const Icon(Icons.download_for_offline_outlined, size: 17),
                      label: const Text('Use in Downloads'),
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Direct Open-Audio Downloads (Internet Archive)',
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
                  'Public-domain & Creative Commons audio files saved to both App + Device storage.',
                  style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 10),

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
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
                      'No direct open-audio file matched on Internet Archive. Tap any site below to open it right inside Cadence’s built-in browser.',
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
                                    onPressed: () => _openInAppBrowser(hit.pageUrl, hit.title),
                                    icon: const Icon(Icons.public_rounded, size: 15),
                                    label: const Text('Open in App'),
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
                                    label: const Text('Copy'),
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
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Choose a Site (Built-in Browser)',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => AddCustomSourceDialog.show(context),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Site'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (context) {
                    final sources = context.watch<RadarProvider>().enabledSources;
                    final q = widget.track.searchQuery;
                    return Card(
                      child: Column(
                        children: [
                          for (var i = 0; i < sources.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            ListTile(
                              dense: true,
                              onTap: () => _openInAppBrowser(
                                sources[i].resolveUrl(q),
                                sources[i].name,
                              ),
                              leading: Icon(
                                sources[i].isBuiltIn
                                    ? Icons.public_rounded
                                    : Icons.bookmark_outline_rounded,
                                size: 20,
                                color: sources[i].isBuiltIn ? cs.secondary : cs.primary,
                              ),
                              title: Text(
                                sources[i].name,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                sources[i].subtitle,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.copy_rounded, size: 17),
                                    tooltip: 'Copy link',
                                    onPressed: () => _copy(
                                      sources[i].resolveUrl(q),
                                      sources[i].name,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                                    tooltip: 'Open externally',
                                    onPressed: () => TrackRadarService.instance.openExternalUrl(
                                      sources[i].resolveUrl(q),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
