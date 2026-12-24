import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../providers/download_provider.dart';
import '../utils/formatters.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final _urlCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _artistCtrl = TextEditingController();
  StorageMode? _selectedMode;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() => _urlCtrl.text = data.text!.trim());
    }
  }

  Future<void> _submit() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) return;

    FocusScope.of(context).unfocus();
    final dl = context.read<DownloadProvider>();
    final mode = _selectedMode ?? dl.defaultStorageMode;
    final foundFeed = await dl.submitUrl(
      rawUrl: url,
      customTitle: _titleCtrl.text,
      customArtist: _artistCtrl.text,
      storageMode: mode,
    );

    if (!mounted) return;
    if (dl.probeError == null) {
      if (!foundFeed) {
        _urlCtrl.clear();
        _titleCtrl.clear();
        _artistCtrl.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download started → ${mode.label}')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Loaded ${dl.feedEpisodes.length} episodes from feed')),
        );
      }
    }
  }

  String _statusText(DownloadTask task) {
    switch (task.status) {
      case DownloadStatus.queued:
        return 'Queued...';
      case DownloadStatus.downloading:
        if (task.totalBytes > 0) {
          return '${Formatters.bytes(task.receivedBytes)} / ${Formatters.bytes(task.totalBytes)}';
        }
        return 'Downloading ${Formatters.bytes(task.receivedBytes)}';
      case DownloadStatus.savingDevice:
        return 'Saving copy to Music/Cadence...';
      case DownloadStatus.completed:
        return 'Saved (${task.storageMode.label})';
      case DownloadStatus.failed:
        return task.errorMessage ?? 'Failed';
      case DownloadStatus.canceled:
        return 'Canceled';
    }
  }

  @override
  Widget build(BuildContext context) {
    final dl = context.watch<DownloadProvider>();
    final prefill = dl.consumePrefill();
    if (prefill != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          if (prefill.title.isNotEmpty) _titleCtrl.text = prefill.title;
          if (prefill.artist.isNotEmpty && prefill.artist != 'Unknown Artist') {
            _artistCtrl.text = prefill.artist;
          }
          if (prefill.url != null && prefill.url!.isNotEmpty) {
            _urlCtrl.text = prefill.url!;
          }
        });
      });
    }
    final cs = Theme.of(context).colorScheme;
    final activeMode = _selectedMode ?? dl.defaultStorageMode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          if (dl.tasks.any((t) =>
              t.status == DownloadStatus.completed ||
              t.status == DownloadStatus.canceled))
            TextButton(
              onPressed: dl.clearCompleted,
              child: const Text('Clear Done'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        children: [
          // URL Input Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Download from Link',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paste a direct audio URL (.mp3, .m4a, .wav, .ogg, .flac) or a podcast RSS/Atom feed link.',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: 'https://example.com/song.mp3 or feed.xml',
                      prefixIcon: const Icon(Icons.link_rounded),
                      suffixIcon: IconButton(
                        onPressed: _pasteClipboard,
                        tooltip: 'Paste from clipboard',
                        icon: const Icon(Icons.content_paste_rounded, size: 19),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _titleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Title (optional)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _artistCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Artist (optional)',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Save Location',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<StorageMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: StorageMode.both,
                          label: Text('Both', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.sync_rounded, size: 16),
                        ),
                        ButtonSegment(
                          value: StorageMode.appOnly,
                          label: Text('App', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.lock_outline_rounded, size: 16),
                        ),
                        ButtonSegment(
                          value: StorageMode.deviceOnly,
                          label: Text('Device', style: TextStyle(fontSize: 12)),
                          icon: Icon(Icons.folder_outlined, size: 16),
                        ),
                      ],
                      selected: {activeMode},
                      onSelectionChanged: (set) {
                        setState(() => _selectedMode = set.first);
                      },
                    ),
                  ),
                  if (dl.probeError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded, color: cs.error, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              dl.probeError!,
                              style: TextStyle(fontSize: 12, color: cs.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: dl.isProbing ? null : _submit,
                      icon: dl.isProbing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_rounded),
                      label: Text(
                        dl.isProbing ? 'Checking Link...' : 'Fetch & Download',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // RSS Feed Episodes Picker
          if (dl.feedEpisodes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.rss_feed_rounded, color: cs.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            dl.feedTitle ?? 'RSS Feed Episodes',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          onPressed: dl.clearFeed,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          tooltip: 'Close feed',
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    ...dl.feedEpisodes.take(25).map((ep) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          ep.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${ep.artist}${ep.durationMs > 0 ? ' · ${Formatters.durationMs(ep.durationMs)}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                        trailing: IconButton.filledTonal(
                          onPressed: () {
                            dl.enqueueEpisode(ep, storageMode: activeMode);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Downloading "${ep.title}"')),
                            );
                          },
                          icon: const Icon(Icons.download_rounded, size: 18),
                          tooltip: 'Download episode',
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],

          // Active & Recent Tasks
          const SizedBox(height: 20),
          Text(
            'Queue & History (${dl.tasks.length})',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (dl.tasks.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outline),
              ),
              child: Text(
                'No downloads yet. Tracks saved with "Both" are stored privately in Cadence and also copied to Music/Cadence on your device.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: cs.onSurface.withValues(alpha: 0.65),
                ),
              ),
            )
          else
            ...dl.tasks.map((task) {
              final inProgress = task.status == DownloadStatus.queued ||
                  task.status == DownloadStatus.downloading ||
                  task.status == DownloadStatus.savingDevice;
              final failed = task.status == DownloadStatus.failed;
              final done = task.status == DownloadStatus.completed;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              done
                                  ? Icons.check_circle_rounded
                                  : failed
                                      ? Icons.error_rounded
                                      : Icons.downloading_rounded,
                              color: done
                                  ? cs.secondary
                                  : failed
                                      ? cs.error
                                      : cs.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _statusText(task),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: failed
                                          ? cs.error
                                          : cs.onSurface.withValues(alpha: 0.65),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (inProgress)
                              IconButton(
                                onPressed: () => dl.cancelTask(task.id),
                                icon: const Icon(Icons.close_rounded, size: 19),
                                tooltip: 'Cancel',
                              )
                            else if (failed || task.status == DownloadStatus.canceled)
                              IconButton(
                                onPressed: () => dl.retryTask(task.id),
                                icon: const Icon(Icons.refresh_rounded, size: 20),
                                tooltip: 'Retry',
                              ),
                          ],
                        ),
                        if (inProgress) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: task.status == DownloadStatus.savingDevice
                                  ? null
                                  : task.progress,
                              minHeight: 4,
                            ),
                          ),
                        ],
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
