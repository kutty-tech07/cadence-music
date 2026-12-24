import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/audio_player_service.dart';
import '../utils/formatters.dart';
import 'cover_art.dart';

class QueueSheet extends StatelessWidget {
  const QueueSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (_, controller) => _QueueBody(scrollController: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const _QueueBody();
}

class _QueueBody extends StatelessWidget {
  const _QueueBody({this.scrollController});
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;
    final queue = audio.queue;

    return Column(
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
                      'Playing Queue (${queue.length})',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Drag handle to reorder tracks',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: audio.toggleShuffle,
                icon: Icon(
                  Icons.shuffle_rounded,
                  size: 18,
                  color: audio.shuffleEnabled ? cs.primary : cs.onSurface.withValues(alpha: 0.65),
                ),
                label: Text(
                  'Shuffle',
                  style: TextStyle(
                    color: audio.shuffleEnabled ? cs.primary : cs.onSurface.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: queue.isEmpty
              ? Center(
                  child: Text(
                    'Your queue is empty',
                    style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6)),
                  ),
                )
              : ReorderableListView.builder(
                  scrollController: scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: queue.length,
                  onReorderItem: audio.reorderQueue,
                  itemBuilder: (context, idx) {
                    final song = queue[idx];
                    final isCurrent = idx == audio.currentIndex;
                    return ListTile(
                      key: ValueKey('${song.id}_$idx'),
                      selected: isCurrent,
                      selectedTileColor: cs.primary.withValues(alpha: 0.12),
                      onTap: () => audio.seekToIndex(idx),
                      leading: CoverArt(
                        seed: song.id,
                        coverPath: song.coverPath,
                        size: 44,
                        borderRadius: 9,
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                          color: isCurrent ? cs.primary : cs.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        '${song.artist}${song.durationMs > 0 ? ' · ${Formatters.durationMs(song.durationMs)}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurface.withValues(alpha: 0.62),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => audio.removeFromQueue(idx),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            tooltip: 'Remove from queue',
                          ),
                          ReorderableDragStartListener(
                            index: idx,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.drag_handle_rounded,
                                color: cs.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
