import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/custom_source.dart';
import '../models/song.dart';
import '../services/database_service.dart';
import '../services/device_storage_service.dart';
import '../services/download_service.dart';
import '../utils/formatters.dart';

enum SongSort { dateAdded, title, artist, duration, playCount }

extension SongSortLabel on SongSort {
  String get label {
    switch (this) {
      case SongSort.dateAdded:
        return 'Recently Added';
      case SongSort.title:
        return 'Title (A–Z)';
      case SongSort.artist:
        return 'Artist (A–Z)';
      case SongSort.duration:
        return 'Duration';
      case SongSort.playCount:
        return 'Most Played';
    }
  }
}

class LibraryProvider extends ChangeNotifier {
  static const _uuid = Uuid();

  List<Song> _songs = [];
  List<Song> get allSongs => List.unmodifiable(_songs);

  List<Playlist> _playlists = [];
  List<Playlist> get playlists => List.unmodifiable(_playlists);

  List<PlayHistoryEntry> _playHistory = [];
  List<PlayHistoryEntry> get playHistory => List.unmodifiable(_playHistory);

  int get totalPlays => _songs.fold<int>(0, (acc, s) => acc + s.playCount);

  List<({String artist, int plays})> get topArtists {
    final counts = <String, int>{};
    for (final s in _songs) {
      if (s.playCount <= 0) continue;
      final key = s.artist.trim().isEmpty ? 'Unknown Artist' : s.artist.trim();
      counts[key] = (counts[key] ?? 0) + s.playCount;
    }
    final list = counts.entries
        .map((e) => (artist: e.key, plays: e.value))
        .toList()
      ..sort((a, b) => b.plays.compareTo(a.plays));
    return list.take(15).toList();
  }

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  SongSort _sortBy = SongSort.dateAdded;
  SongSort get sortBy => _sortBy;

  bool _favoritesOnly = false;
  bool get favoritesOnly => _favoritesOnly;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  int _themeModeIndex = 0; // 0 = system, 1 = dark, 2 = light
  int get themeModeIndex => _themeModeIndex;

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    _themeModeIndex = prefs.getInt('theme_mode') ?? 1; // Dark default
    _songs = await DatabaseService.instance.getAllSongs();
    _playlists = await DatabaseService.instance.getAllPlaylists();
    _playHistory = await DatabaseService.instance.getPlayHistory();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> clearPlayHistory() async {
    await DatabaseService.instance.clearPlayHistory();
    _playHistory = [];
    notifyListeners();
  }

  Future<void> setThemeModeIndex(int index) async {
    _themeModeIndex = index;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', index);
    notifyListeners();
  }

  List<Song> get filteredSongs {
    final q = _searchQuery.trim().toLowerCase();
    final list = _songs.where((s) {
      if (_favoritesOnly && !s.isFavorite) return false;
      if (q.isEmpty) return true;
      return '${s.title} ${s.artist} ${s.album} ${s.genre}'.toLowerCase().contains(q);
    }).toList();

    switch (_sortBy) {
      case SongSort.dateAdded:
        list.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
        break;
      case SongSort.title:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case SongSort.artist:
        list.sort((a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()));
        break;
      case SongSort.duration:
        list.sort((a, b) => b.durationMs.compareTo(a.durationMs));
        break;
      case SongSort.playCount:
        list.sort((a, b) => b.playCount.compareTo(a.playCount));
        break;
    }
    return list;
  }

  List<Song> get favoriteSongs => _songs.where((s) => s.isFavorite).toList();

  List<Song> get mostPlayedSongs {
    final list = [..._songs]..sort((a, b) => b.playCount.compareTo(a.playCount));
    return list.where((s) => s.playCount > 0).take(25).toList();
  }

  int get totalAppStorageBytes => _songs
      .where((s) => s.hasAppCopy)
      .fold<int>(0, (acc, s) => acc + s.fileSizeBytes);

  int get totalDeviceStorageBytes => _songs
      .where((s) => s.hasDeviceCopy)
      .fold<int>(0, (acc, s) => acc + s.fileSizeBytes);

  int get dualStoredCount => _songs.where((s) => s.hasAppCopy && s.hasDeviceCopy).length;

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void setSortBy(SongSort sort) {
    _sortBy = sort;
    notifyListeners();
  }

  void toggleFavoritesOnly() {
    _favoritesOnly = !_favoritesOnly;
    notifyListeners();
  }

  Future<void> addSong(Song song) async {
    await DatabaseService.instance.upsertSong(song);
    _songs = [song, ..._songs.where((s) => s.id != song.id)];
    notifyListeners();
  }

  Future<Song?> updateSong(Song updated) async {
    await DatabaseService.instance.upsertSong(updated);
    final idx = _songs.indexWhere((s) => s.id == updated.id);
    if (idx >= 0) {
      final list = [..._songs];
      list[idx] = updated;
      _songs = list;
      notifyListeners();
    }
    return updated;
  }

  Future<void> updateDurationIfNeeded(String songId, int durationMs) async {
    final idx = _songs.indexWhere((s) => s.id == songId);
    if (idx < 0) return;
    final current = _songs[idx];
    if (current.durationMs == durationMs) return;
    final updated = current.copyWith(durationMs: durationMs);
    await DatabaseService.instance.upsertSong(updated);
    final list = [..._songs];
    list[idx] = updated;
    _songs = list;
    notifyListeners();
  }

  Future<void> incrementPlayCount(String songId) async {
    await DatabaseService.instance.incrementPlayCount(songId);
    final idx = _songs.indexWhere((s) => s.id == songId);
    if (idx >= 0) {
      final list = [..._songs];
      final updated = list[idx].copyWith(playCount: list[idx].playCount + 1);
      list[idx] = updated;
      _songs = list;
      final entry = PlayHistoryEntry(
        id: null,
        songId: updated.id,
        title: updated.title,
        artist: updated.artist,
        album: updated.album,
        playedAt: DateTime.now(),
      );
      await DatabaseService.instance.insertPlayHistory(entry);
      _playHistory = [entry, ..._playHistory].take(150).toList();
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(String songId) async {
    final idx = _songs.indexWhere((s) => s.id == songId);
    if (idx < 0) return;
    final updated = _songs[idx].copyWith(isFavorite: !_songs[idx].isFavorite);
    await updateSong(updated);
  }

  /// Syncs an App-Only song into public device Music/Cadence storage.
  Future<Song> copySongToDeviceStorage(Song song) async {
    if (!song.hasAppCopy) throw Exception('No app copy available to copy.');
    final permitted = await DownloadService.instance.ensureDeviceWritePermission();
    if (!permitted) throw Exception('Storage permission denied.');
    final ext = Formatters.guessExtensionFromUrlOrMime(song.appFilePath!, song.mimeType);
    final base = Formatters.sanitizeFileName(
      song.artist != 'Unknown Artist' ? '${song.artist} - ${song.title}' : song.title,
    );
    final res = await DeviceStorageService.instance.saveToDeviceMusic(
      sourcePath: song.appFilePath!,
      fileName: '$base.$ext',
      mimeType: song.mimeType,
      title: song.title,
      artist: song.artist,
      album: song.album,
    );
    final updated = song.copyWith(
      deviceFileUri: res.uri,
      deviceDisplayPath: res.displayPath,
      storageMode: StorageMode.both,
    );
    await updateSong(updated);
    return updated;
  }

  /// Syncs a Device-Only song into private internal app storage.
  Future<Song> copySongToAppStorage(Song song) async {
    if (!song.hasDeviceCopy) throw Exception('No device copy available to copy.');
    final dir = await DownloadService.instance.getSongsDir();
    final ext = Formatters.guessExtensionFromUrlOrMime(song.deviceDisplayPath ?? song.deviceFileUri!, song.mimeType);
    final destPath = p.join(dir.path, '${song.id}.$ext');
    final bytes = await DeviceStorageService.instance.copyDeviceUriToApp(
      song.deviceFileUri!,
      destPath,
    );
    final updated = song.copyWith(
      appFilePath: destPath,
      fileSizeBytes: bytes > 0 ? bytes : song.fileSizeBytes,
      storageMode: StorageMode.both,
    );
    await updateSong(updated);
    return updated;
  }

  /// Removes a song with fine-grained control over app copy vs public device copy.
  Future<void> deleteSong(
    Song song, {
    required bool deleteAppCopy,
    required bool deleteDeviceCopy,
  }) async {
    var updated = song;

    if (deleteAppCopy && song.hasAppCopy) {
      final f = File(song.appFilePath!);
      if (await f.exists()) {
        try {
          await f.delete();
        } catch (_) {}
      }
      updated = updated.copyWith(clearAppFile: true);
    }

    if (deleteDeviceCopy && song.hasDeviceCopy) {
      await DeviceStorageService.instance.deleteFromDeviceMusic(song.deviceFileUri!);
      updated = updated.copyWith(clearDeviceFile: true);
    }

    if (!updated.hasAppCopy && !updated.hasDeviceCopy) {
      if (song.coverPath != null && song.coverPath!.isNotEmpty) {
        final cf = File(song.coverPath!);
        if (await cf.exists()) {
          try {
            await cf.delete();
          } catch (_) {}
        }
      }
      await DatabaseService.instance.deleteSong(song.id);
      _songs = _songs.where((s) => s.id != song.id).toList();
      _playlists = _playlists
          .map((pl) => pl.copyWith(songIds: pl.songIds.where((id) => id != song.id).toList()))
          .toList();
    } else {
      final newMode = (updated.hasAppCopy && updated.hasDeviceCopy)
          ? StorageMode.both
          : (updated.hasAppCopy ? StorageMode.appOnly : StorageMode.deviceOnly);
      updated = updated.copyWith(storageMode: newMode);
      await DatabaseService.instance.upsertSong(updated);
      final idx = _songs.indexWhere((s) => s.id == song.id);
      if (idx >= 0) {
        final list = [..._songs];
        list[idx] = updated;
        _songs = list;
      }
    }
    notifyListeners();
  }

  /// Verifies all songs still exist on device/app storage and clears broken links.
  Future<int> verifyStorageLinks() async {
    var repaired = 0;
    for (final song in List<Song>.from(_songs)) {
      var updated = song;
      var changed = false;
      if (song.hasAppCopy && !await File(song.appFilePath!).exists()) {
        updated = updated.copyWith(clearAppFile: true);
        changed = true;
      }
      if (song.hasDeviceCopy &&
          !await DeviceStorageService.instance.deviceFileExists(song.deviceFileUri!)) {
        updated = updated.copyWith(clearDeviceFile: true);
        changed = true;
      }
      if (changed) {
        repaired++;
        final mode = (updated.hasAppCopy && updated.hasDeviceCopy)
            ? StorageMode.both
            : (updated.hasAppCopy ? StorageMode.appOnly : StorageMode.deviceOnly);
        await updateSong(updated.copyWith(storageMode: mode));
      }
    }
    return repaired;
  }

  // ---- Playlists ----
  Future<Playlist> createPlaylist(String name, {String description = ''}) async {
    final pl = Playlist(
      id: _uuid.v4(),
      name: name.trim(),
      description: description.trim(),
      songIds: const [],
      createdAt: DateTime.now(),
    );
    await DatabaseService.instance.upsertPlaylist(pl);
    _playlists = [pl, ..._playlists];
    notifyListeners();
    return pl;
  }

  Future<void> renamePlaylist(Playlist pl, String name) async {
    final updated = pl.copyWith(name: name.trim());
    await DatabaseService.instance.upsertPlaylist(updated);
    final idx = _playlists.indexWhere((p) => p.id == pl.id);
    if (idx >= 0) {
      final list = [..._playlists];
      list[idx] = updated;
      _playlists = list;
      notifyListeners();
    }
  }

  Future<void> deletePlaylist(String playlistId) async {
    await DatabaseService.instance.deletePlaylist(playlistId);
    _playlists = _playlists.where((p) => p.id != playlistId).toList();
    notifyListeners();
  }

  Future<void> addSongToPlaylist(String playlistId, String songId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final pl = _playlists[idx];
    if (pl.songIds.contains(songId)) return;
    final updated = pl.copyWith(songIds: [...pl.songIds, songId]);
    await DatabaseService.instance.upsertPlaylist(updated);
    final list = [..._playlists];
    list[idx] = updated;
    _playlists = list;
    notifyListeners();
  }

  Future<void> removeSongFromPlaylist(String playlistId, String songId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final pl = _playlists[idx];
    final updated = pl.copyWith(songIds: pl.songIds.where((id) => id != songId).toList());
    await DatabaseService.instance.upsertPlaylist(updated);
    final list = [..._playlists];
    list[idx] = updated;
    _playlists = list;
    notifyListeners();
  }

  Future<void> reorderPlaylist(String playlistId, int oldIndex, int newIndex) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final pl = _playlists[idx];
    final ids = [...pl.songIds];
    final item = ids.removeAt(oldIndex);
    ids.insert(newIndex, item);
    final updated = pl.copyWith(songIds: ids);
    await DatabaseService.instance.upsertPlaylist(updated);
    final list = [..._playlists];
    list[idx] = updated;
    _playlists = list;
    notifyListeners();
  }

  List<Song> songsForPlaylist(Playlist pl) {
    final map = {for (final s in _songs) s.id: s};
    return pl.songIds.map((id) => map[id]).whereType<Song>().toList();
  }
}
