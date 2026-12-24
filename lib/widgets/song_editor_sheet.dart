import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/song.dart';
import '../providers/library_provider.dart';
import '../services/audio_player_service.dart';
import '../services/download_service.dart';
import 'cover_art.dart';

class SongEditorSheet extends StatefulWidget {
  const SongEditorSheet({super.key, required this.song});
  final Song song;

  static Future<Song?> show(BuildContext context, Song song) {
    return showModalBottomSheet<Song?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SongEditorSheet(song: song),
    );
  }

  @override
  State<SongEditorSheet> createState() => _SongEditorSheetState();
}

class _SongEditorSheetState extends State<SongEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _artistCtrl;
  late final TextEditingController _albumCtrl;
  late final TextEditingController _genreCtrl;
  late final TextEditingController _lyricsCtrl;
  String? _coverPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.song.title);
    _artistCtrl = TextEditingController(text: widget.song.artist);
    _albumCtrl = TextEditingController(text: widget.song.album);
    _genreCtrl = TextEditingController(text: widget.song.genre);
    _lyricsCtrl = TextEditingController(text: widget.song.lyrics ?? '');
    _coverPath = widget.song.coverPath;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _genreCtrl.dispose();
    _lyricsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final srcPath = files.first.path;
    if (srcPath == null) return;
    final copied = await DownloadService.instance.copyCustomCoverArt(widget.song.id, srcPath);
    if (!mounted) return;
    setState(() => _coverPath = copied);
  }

  Future<void> _importLrcFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['lrc', 'txt'],
    );
    if (files.isEmpty) return;
    final path = files.first.path;
    if (path == null) return;
    final text = await File(path).readAsString();
    if (!mounted) return;
    setState(() => _lyricsCtrl.text = text);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lyrics imported! Tap Save to apply.')),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final updated = widget.song.copyWith(
      title: _titleCtrl.text.trim().isEmpty ? widget.song.title : _titleCtrl.text.trim(),
      artist: _artistCtrl.text.trim().isEmpty ? 'Unknown Artist' : _artistCtrl.text.trim(),
      album: _albumCtrl.text.trim().isEmpty ? 'Cadence Downloads' : _albumCtrl.text.trim(),
      genre: _genreCtrl.text.trim().isEmpty ? 'Music' : _genreCtrl.text.trim(),
      coverPath: _coverPath,
      lyrics: _lyricsCtrl.text.trim().isEmpty ? null : _lyricsCtrl.text.trim(),
      clearLyrics: _lyricsCtrl.text.trim().isEmpty,
    );

    final lib = context.read<LibraryProvider>();
    final audio = context.read<AudioPlayerService>();
    await lib.updateSong(updated);
    audio.syncUpdatedSong(updated);
    if (mounted) Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            const SizedBox(height: 16),
            const Text(
              'Edit Tags, Art & Lyrics',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                GestureDetector(
                  onTap: _pickCoverImage,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CoverArt(
                        seed: widget.song.id,
                        coverPath: _coverPath,
                        size: 76,
                        borderRadius: 14,
                      ),
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: cs.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          size: 13,
                          color: cs.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickCoverImage,
                        icon: const Icon(Icons.image_outlined, size: 17),
                        label: const Text('Change Cover Art'),
                      ),
                      if (_coverPath != null && _coverPath!.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => _coverPath = null),
                          child: const Text('Reset to default art'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _artistCtrl,
                    decoration: const InputDecoration(labelText: 'Artist'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _genreCtrl,
                    decoration: const InputDecoration(labelText: 'Genre'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _albumCtrl,
              decoration: const InputDecoration(labelText: 'Album'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Lyrics (.lrc synced or plain text)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: _importLrcFile,
                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                  label: const Text('Import .lrc'),
                ),
              ],
            ),
            TextField(
              controller: _lyricsCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: '[00:12.00] First line of synced lyrics...\n[00:16.50] Second line...',
              ),
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
