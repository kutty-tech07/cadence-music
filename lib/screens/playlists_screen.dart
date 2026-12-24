import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../providers/library_provider.dart';
import '../services/audio_player_service.dart';
import '../utils/formatters.dart';
import '../widgets/cover_art.dart';
import 'listening_history_screen.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  void _showCreateDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final lib = context.read<LibraryProvider>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Playlist'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Playlist name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await lib.createPlaylist(nameCtrl.text, description: descCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _openSmartPlaylist(BuildContext context, String title, List<Song> songs) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PlaylistDetailPage(title: title, smartSongs: songs),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final cs = Theme.of(context).colorScheme;
    final favs = lib.favoriteSongs;
    final mostPlayed = lib.mostPlayedSongs;
    final recent = lib.allSongs.take(25).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Playlists'),
        actions: [
          IconButton(
            onPressed: () => _showCreateDialog(context),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Create playlist',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
        children: [
          // Smart Playlists Grid
          Row(
            children: [
              Expanded(
                child: _SmartCard(
                  icon: Icons.favorite_rounded,
                  title: 'Favorites',
                  count: favs.length,
                  tint: cs.error,
                  onTap: () => _openSmartPlaylist(context, 'Favorites', favs),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SmartCard(
                  icon: Icons.local_fire_department_rounded,
                  title: 'Most Played',
                  count: mostPlayed.length,
                  tint: cs.primary,
                  onTap: () => _openSmartPlaylist(context, 'Most Played', mostPlayed),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SmartCard(
            icon: Icons.schedule_rounded,
            title: 'Recently Added',
            count: recent.length,
            tint: cs.secondary,
            onTap: () => _openSmartPlaylist(context, 'Recently Added', recent),
          ),
          const SizedBox(height: 10),
          _SmartCard(
            icon: Icons.history_rounded,
            title: 'Listening History',
            count: lib.playHistory.length,
            tint: cs.primary,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ListeningHistoryScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Your Playlists',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showCreateDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (lib.playlists.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outline),
              ),
              child: Text(
                'Create custom playlists and reorder songs anytime.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurface.withValues(alpha: 0.65)),
              ),
            )
          else
            ...lib.playlists.map((pl) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _PlaylistDetailPage(
                            title: pl.name,
                            playlistId: pl.id,
                          ),
                        ),
                      );
                    },
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.queue_music_rounded, color: cs.primary),
                    ),
                    title: Text(
                      pl.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${pl.songIds.length} song${pl.songIds.length == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'delete') {
                          await lib.deletePlaylist(pl.id);
                        } else if (action == 'rename') {
                          _showRenameDialog(context, pl);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Rename')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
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

  void _showRenameDialog(BuildContext context, Playlist pl) {
    final ctrl = TextEditingController(text: pl.name);
    final lib = context.read<LibraryProvider>();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Playlist'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              await lib.renamePlaylist(pl, ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _SmartCard extends StatelessWidget {
  const _SmartCard({
    required this.icon,
    required this.title,
    required this.count,
    required this.tint,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int count;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: tint, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$count song${count == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistDetailPage extends StatelessWidget {
  const _PlaylistDetailPage({
    required this.title,
    this.playlistId,
    this.smartSongs,
  });

  final String title;
  final String? playlistId;
  final List<Song>? smartSongs;

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final audio = context.watch<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;

    Playlist? pl;
    List<Song> songs;
    if (playlistId != null) {
      pl = lib.playlists.where((p) => p.id == playlistId).firstOrNull;
      songs = pl != null ? lib.songsForPlaylist(pl) : const [];
    } else {
      songs = smartSongs ?? const [];
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(pl?.name ?? title),
        actions: [
          if (songs.isNotEmpty)
            IconButton(
              onPressed: () => audio.playQueue(songs, initialIndex: 0),
              icon: const Icon(Icons.play_arrow_rounded),
              tooltip: 'Play all',
            ),
        ],
      ),
      body: songs.isEmpty
          ? Center(
              child: Text(
                'No songs in this playlist yet.',
                style: TextStyle(color: cs.onSurface.withValues(alpha: 0.62)),
              ),
            )
          : pl != null
              ? ReorderableListView.builder(
                  itemCount: songs.length,
                  onReorderItem: (oldIdx, newIdx) => lib.reorderPlaylist(pl!.id, oldIdx, newIdx),
                  itemBuilder: (context, idx) {
                    final song = songs[idx];
                    return ListTile(
                      key: ValueKey('${pl!.id}_${song.id}'),
                      onTap: () => audio.playQueue(songs, initialIndex: idx),
                      leading: CoverArt(seed: song.id, coverPath: song.coverPath, size: 46),
                      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        '${song.artist}${song.durationMs > 0 ? ' · ${Formatters.durationMs(song.durationMs)}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => lib.removeSongFromPlaylist(pl!.id, song.id),
                            icon: const Icon(Icons.remove_circle_outline_rounded, size: 19),
                            tooltip: 'Remove',
                          ),
                          ReorderableDragStartListener(
                            index: idx,
                            child: const Icon(Icons.drag_handle_rounded),
                          ),
                        ],
                      ),
                    );
                  },
                )
              : ListView.builder(
                  itemCount: songs.length,
                  itemBuilder: (context, idx) {
                    final song = songs[idx];
                    return ListTile(
                      onTap: () => audio.playQueue(songs, initialIndex: idx),
                      leading: CoverArt(seed: song.id, coverPath: song.coverPath, size: 46),
                      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        '${song.artist}${song.durationMs > 0 ? ' · ${Formatters.durationMs(song.durationMs)}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
    );
  }
}
