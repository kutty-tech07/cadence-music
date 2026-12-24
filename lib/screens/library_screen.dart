import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../services/audio_player_service.dart';
import '../services/download_service.dart';
import '../utils/formatters.dart';
import '../widgets/cover_art.dart';
import '../widgets/song_editor_sheet.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.onOpenDownloads});
  final VoidCallback? onOpenDownloads;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _searchCtrl = TextEditingController();
  bool _importing = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _importLocalAudio() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isEmpty || !mounted) return;

    setState(() => _importing = true);
    final dl = context.read<DownloadProvider>();
    final lib = context.read<LibraryProvider>();
    var imported = 0;

    try {
      for (final file in files) {
        final path = file.path;
        if (path == null) continue;
        final song = await DownloadService.instance.importLocalFile(
          sourcePath: path,
          originalName: file.name,
          storageMode: dl.defaultStorageMode,
        );
        await lib.addSong(song);
        imported++;
      }
      if (mounted && imported > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported $imported track${imported > 1 ? 's' : ''} (${dl.defaultStorageMode.label})',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _showSongOptions(BuildContext context, Song song) {
    final lib = context.read<LibraryProvider>();
    final audio = context.read<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: CoverArt(seed: song.id, coverPath: song.coverPath, size: 46),
              title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${song.artist} · ${song.storageBadge}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.playlist_play_rounded),
              title: const Text('Play Next'),
              onTap: () {
                Navigator.pop(ctx);
                audio.playNext(song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: const Text('Add to Queue'),
              onTap: () {
                Navigator.pop(ctx);
                audio.addToQueue(song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded),
              title: const Text('Add to Playlist'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddToPlaylistDialog(context, song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit Tags, Art & Lyrics'),
              onTap: () {
                Navigator.pop(ctx);
                SongEditorSheet.show(context, song);
              },
            ),
            if (song.hasAppCopy && !song.hasDeviceCopy)
              ListTile(
                leading: const Icon(Icons.drive_file_move_outline),
                title: const Text('Copy to Device Music Folder'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await lib.copySongToDeviceStorage(song);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Saved copy to Music/Cadence')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copy failed: $e')),
                      );
                    }
                  }
                },
              ),
            if (!song.hasAppCopy && song.hasDeviceCopy)
              ListTile(
                leading: const Icon(Icons.download_for_offline_outlined),
                title: const Text('Save Offline Copy in App'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await lib.copySongToAppStorage(song);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Saved copy in app storage')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copy failed: $e')),
                      );
                    }
                  }
                },
              ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: cs.error),
              title: Text('Delete Song...', style: TextStyle(color: cs.error)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(context, song);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showAddToPlaylistDialog(BuildContext context, Song song) {
    final lib = context.read<LibraryProvider>();
    final playlists = lib.playlists;
    final ctrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add to Playlist'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      decoration: const InputDecoration(hintText: 'New playlist name'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      if (ctrl.text.trim().isEmpty) return;
                      final pl = await lib.createPlaylist(ctrl.text.trim());
                      await lib.addSongToPlaylist(pl.id, song.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Create'),
                  ),
                ],
              ),
              if (playlists.isNotEmpty) ...[
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlists.length,
                    itemBuilder: (_, idx) {
                      final pl = playlists[idx];
                      final exists = pl.songIds.contains(song.id);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.queue_music_rounded),
                        title: Text(pl.name),
                        subtitle: Text('${pl.songIds.length} songs'),
                        trailing: exists ? const Icon(Icons.check_rounded) : null,
                        onTap: () async {
                          await lib.addSongToPlaylist(pl.id, song.id);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, Song song) {
    var delApp = song.hasAppCopy;
    var delDevice = song.hasDeviceCopy;
    final lib = context.read<LibraryProvider>();
    final audio = context.read<AudioPlayerService>();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Delete Storage Copies'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose which copies of "${song.title}" to remove:'),
              const SizedBox(height: 10),
              if (song.hasAppCopy)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: delApp,
                  title: const Text('App internal storage copy'),
                  onChanged: (v) => setStateDialog(() => delApp = v ?? false),
                ),
              if (song.hasDeviceCopy)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: delDevice,
                  title: Text('Device Music folder (${song.deviceDisplayPath ?? 'Music/Cadence'})'),
                  onChanged: (v) => setStateDialog(() => delDevice = v ?? false),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: (!delApp && !delDevice)
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      await lib.deleteSong(
                        song,
                        deleteAppCopy: delApp,
                        deleteDeviceCopy: delDevice,
                      );
                      if (delApp && delDevice) {
                        await audio.removeSongById(song.id);
                      }
                    },
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryProvider>();
    final audio = context.watch<AudioPlayerService>();
    final cs = Theme.of(context).colorScheme;
    final songs = lib.filteredSongs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          IconButton(
            onPressed: _importing ? null : _importLocalAudio,
            tooltip: 'Import audio from device',
            icon: _importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.audio_file_outlined),
          ),
          PopupMenuButton<SongSort>(
            tooltip: 'Sort songs',
            icon: const Icon(Icons.sort_rounded),
            initialValue: lib.sortBy,
            onSelected: lib.setSortBy,
            itemBuilder: (_) => SongSort.values
                .map((s) => PopupMenuItem(value: s, child: Text(s.label)))
                .toList(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: lib.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search title, artist, album...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              lib.setSearchQuery('');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    FilterChip(
                      label: const Text('Favorites'),
                      selected: lib.favoritesOnly,
                      avatar: Icon(
                        lib.favoritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        size: 16,
                      ),
                      onSelected: (_) => lib.toggleFavoritesOnly(),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${songs.length} track${songs.length == 1 ? '' : 's'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                    const Spacer(),
                    if (songs.isNotEmpty) ...[
                      TextButton.icon(
                        onPressed: () => audio.playQueue(songs, initialIndex: 0),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Play All'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: lib.isLoading
                ? const Center(child: CircularProgressIndicator())
                : songs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: cs.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  Icons.library_music_rounded,
                                  color: cs.primary,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                lib.allSongs.isEmpty
                                    ? 'Your library is empty'
                                    : 'No songs match your filter',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Download direct audio URLs or RSS podcast episodes into both app and device storage, or import local files.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: cs.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                alignment: WrapAlignment.center,
                                children: [
                                  FilledButton.icon(
                                    onPressed: widget.onOpenDownloads,
                                    icon: const Icon(Icons.download_rounded, size: 18),
                                    label: const Text('Download from Link'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _importLocalAudio,
                                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                                    label: const Text('Import Files'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 92),
                        itemCount: songs.length,
                        itemBuilder: (context, idx) {
                          final song = songs[idx];
                          final isCurrent = audio.currentSong?.id == song.id;
                          return ListTile(
                            selected: isCurrent,
                            selectedTileColor: cs.primary.withValues(alpha: 0.1),
                            onTap: () => audio.playQueue(songs, initialIndex: idx),
                            leading: CoverArt(
                              seed: song.id,
                              coverPath: song.coverPath,
                              size: 48,
                              borderRadius: 10,
                            ),
                            title: Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                                color: isCurrent ? cs.primary : cs.onSurface,
                              ),
                            ),
                            subtitle: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '${song.artist}${song.durationMs > 0 ? ' · ${Formatters.durationMs(song.durationMs)}' : ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurface.withValues(alpha: 0.65),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: (song.hasAppCopy && song.hasDeviceCopy
                                            ? cs.secondary
                                            : cs.outline)
                                        .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    song.hasAppCopy && song.hasDeviceCopy
                                        ? 'Both'
                                        : (song.hasAppCopy ? 'App' : 'Device'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: song.hasAppCopy && song.hasDeviceCopy
                                          ? cs.secondary
                                          : cs.onSurface.withValues(alpha: 0.72),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: () => lib.toggleFavorite(song.id),
                                  icon: Icon(
                                    song.isFavorite
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: song.isFavorite ? cs.error : cs.onSurface.withValues(alpha: 0.55),
                                    size: 20,
                                  ),
                                  tooltip: 'Favorite',
                                ),
                                IconButton(
                                  onPressed: () => _showSongOptions(context, song),
                                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                                  tooltip: 'More options',
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
