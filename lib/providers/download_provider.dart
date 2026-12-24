import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/song.dart';
import '../services/download_service.dart';
import '../utils/formatters.dart';
import 'library_provider.dart';

class DownloadProvider extends ChangeNotifier {
  DownloadProvider({required this.libraryProvider}) {
    _loadDefaultStorageMode();
  }

  final LibraryProvider libraryProvider;
  static const _uuid = Uuid();

  StorageMode _defaultStorageMode = StorageMode.both;
  StorageMode get defaultStorageMode => _defaultStorageMode;

  final List<DownloadTask> _tasks = [];
  List<DownloadTask> get tasks => List.unmodifiable(_tasks);

  final Set<String> _canceledIds = {};

  bool _isProbing = false;
  bool get isProbing => _isProbing;

  String? _probeError;
  String? get probeError => _probeError;

  String? _feedTitle;
  String? get feedTitle => _feedTitle;

  List<RssEpisode> _feedEpisodes = [];
  List<RssEpisode> get feedEpisodes => List.unmodifiable(_feedEpisodes);

  ({String title, String artist, String? url})? _pendingPrefill;
  ({String title, String artist, String? url})? consumePrefill() {
    final val = _pendingPrefill;
    _pendingPrefill = null;
    return val;
  }

  void setPrefill({required String title, required String artist, String? url}) {
    _pendingPrefill = (title: title, artist: artist, url: url);
    notifyListeners();
  }

  Future<void> _loadDefaultStorageMode() async {
    final prefs = await SharedPreferences.getInstance();
    _defaultStorageMode = StorageMode.fromDb(prefs.getString('default_storage_mode'));
    notifyListeners();
  }

  Future<void> setDefaultStorageMode(StorageMode mode) async {
    _defaultStorageMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_storage_mode', mode.dbValue);
    notifyListeners();
  }

  void clearFeed() {
    _feedTitle = null;
    _feedEpisodes = [];
    _probeError = null;
    notifyListeners();
  }

  /// Inspects a URL: if it's an RSS/Atom feed, loads episodes; if direct audio, starts download immediately.
  Future<bool> submitUrl({
    required String rawUrl,
    String? customTitle,
    String? customArtist,
    StorageMode? storageMode,
  }) async {
    _probeError = null;
    _isProbing = true;
    notifyListeners();

    try {
      final probe = await DownloadService.instance.probeUrl(rawUrl);
      if (probe.isFeed) {
        _feedTitle = probe.feedTitle;
        _feedEpisodes = probe.episodes;
        _isProbing = false;
        notifyListeners();
        return true; // RSS feed discovered
      }

      _isProbing = false;
      notifyListeners();

      final uri = Uri.parse(rawUrl.trim());
      final tail = uri.pathSegments.isNotEmpty
          ? Uri.decodeComponent(uri.pathSegments.last)
          : 'Audio Track';
      final parsed = Formatters.parseTrackName(tail);

      enqueueDirectDownload(
        url: rawUrl.trim(),
        title: (customTitle != null && customTitle.trim().isNotEmpty)
            ? customTitle.trim()
            : parsed.title,
        artist: (customArtist != null && customArtist.trim().isNotEmpty)
            ? customArtist.trim()
            : parsed.artist,
        album: 'Cadence Downloads',
        storageMode: storageMode ?? _defaultStorageMode,
      );
      return false;
    } catch (e) {
      _isProbing = false;
      _probeError = e.toString().replaceFirst('FormatException: ', '').replaceFirst('HttpException: ', '');
      notifyListeners();
      return false;
    }
  }

  void enqueueEpisode(RssEpisode episode, {StorageMode? storageMode}) {
    enqueueDirectDownload(
      url: episode.audioUrl,
      title: episode.title,
      artist: episode.artist,
      album: episode.album,
      coverUrl: episode.imageUrl,
      storageMode: storageMode ?? _defaultStorageMode,
    );
  }

  void enqueueDirectDownload({
    required String url,
    required String title,
    required String artist,
    required String album,
    String? coverUrl,
    required StorageMode storageMode,
  }) {
    final task = DownloadTask(
      id: _uuid.v4(),
      url: url,
      title: title,
      artist: artist,
      album: album,
      coverUrl: coverUrl,
      storageMode: storageMode,
    );
    _tasks.insert(0, task);
    notifyListeners();
    _runTask(task);
  }

  Future<void> _runTask(DownloadTask task) async {
    _canceledIds.remove(task.id);
    try {
      final song = await DownloadService.instance.downloadTrack(
        task: task,
        isCanceled: () => _canceledIds.contains(task.id),
        onProgress: (received, total) {
          task.receivedBytes = received;
          task.totalBytes = total;
          notifyListeners();
        },
        onStatus: (status) {
          task.status = status;
          notifyListeners();
        },
      );

      await libraryProvider.addSong(song);
      task.status = DownloadStatus.completed;
      task.savedSongId = song.id;
      notifyListeners();
    } on DownloadCanceledException {
      task.status = DownloadStatus.canceled;
      task.errorMessage = 'Canceled';
      notifyListeners();
    } catch (e) {
      task.status = DownloadStatus.failed;
      task.errorMessage = e.toString().replaceFirst('Exception: ', '').replaceFirst('FormatException: ', '').replaceFirst('HttpException: ', '');
      notifyListeners();
    }
  }

  void cancelTask(String taskId) {
    _canceledIds.add(taskId);
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx >= 0) {
      _tasks[idx].status = DownloadStatus.canceled;
      notifyListeners();
    }
  }

  void retryTask(String taskId) {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final task = _tasks[idx];
    task.receivedBytes = 0;
    task.totalBytes = 0;
    task.errorMessage = null;
    task.status = DownloadStatus.queued;
    notifyListeners();
    _runTask(task);
  }

  void clearCompleted() {
    _tasks.removeWhere(
      (t) =>
          t.status == DownloadStatus.completed ||
          t.status == DownloadStatus.canceled,
    );
    notifyListeners();
  }
}
