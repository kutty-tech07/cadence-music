import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/detected_track.dart';
import '../services/database_service.dart';
import '../services/track_radar_service.dart';

class RadarProvider extends ChangeNotifier {
  static const _uuid = Uuid();

  bool _listenerEnabled = false;
  bool get listenerEnabled => _listenerEnabled;

  bool _autoCapture = true;
  bool get autoCapture => _autoCapture;

  LiveExternalTrack? _liveTrack;
  LiveExternalTrack? get liveTrack => _liveTrack;

  List<DetectedTrack> _history = [];
  List<DetectedTrack> get history => List.unmodifiable(_history);

  ExternalPlaylistResult? _lastPlaylist;
  ExternalPlaylistResult? get lastPlaylist => _lastPlaylist;

  bool _isFetchingLink = false;
  bool get isFetchingLink => _isFetchingLink;

  String? _linkError;
  String? get linkError => _linkError;

  StreamSubscription<LiveExternalTrack?>? _sub;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _autoCapture = prefs.getBool('radar_auto_capture') ?? true;
    _history = await DatabaseService.instance.getAllDetectedTracks();
    _listenerEnabled = await TrackRadarService.instance.isListenerEnabled();

    _sub?.cancel();
    _sub = TrackRadarService.instance.nowPlayingStream.listen((track) {
      if (track == null) return;
      _liveTrack = track;
      if (_autoCapture && track.isPlaying) {
        _recordLiveTrack(track);
      }
      notifyListeners();
    });

    if (_listenerEnabled) {
      _liveTrack = await TrackRadarService.instance.getCurrentExternalTrack();
    }
    notifyListeners();
  }

  Future<void> refreshPermissionAndTrack() async {
    _listenerEnabled = await TrackRadarService.instance.isListenerEnabled();
    if (_listenerEnabled) {
      final current = await TrackRadarService.instance.getCurrentExternalTrack();
      if (current != null) {
        _liveTrack = current;
        if (_autoCapture && current.isPlaying) {
          await _recordLiveTrack(current);
        }
      }
    }
    notifyListeners();
  }

  Future<void> setAutoCapture(bool value) async {
    _autoCapture = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('radar_auto_capture', value);
    notifyListeners();
  }

  Future<void> _recordLiveTrack(LiveExternalTrack live) async {
    // Avoid spamming duplicates when the same song emits play/pause updates.
    final recentMatch = _history.any((item) =>
        item.title.toLowerCase() == live.title.toLowerCase() &&
        item.artist.toLowerCase() == live.artist.toLowerCase() &&
        DateTime.now().difference(item.detectedAt).inMinutes < 10);
    if (recentMatch) return;

    final track = DetectedTrack(
      id: _uuid.v4(),
      title: live.title,
      artist: live.artist,
      album: live.album,
      durationMs: live.durationMs,
      sourceApp: live.sourceApp,
      detectedAt: DateTime.now(),
    );
    await addTrack(track);
  }

  Future<DetectedTrack> saveCurrentLiveTrack() async {
    final live = _liveTrack!;
    final existing = _history
        .where((e) =>
            e.title.toLowerCase() == live.title.toLowerCase() &&
            e.artist.toLowerCase() == live.artist.toLowerCase())
        .firstOrNull;
    if (existing != null) return existing;

    final track = DetectedTrack(
      id: _uuid.v4(),
      title: live.title,
      artist: live.artist,
      album: live.album,
      durationMs: live.durationMs,
      sourceApp: live.sourceApp,
      detectedAt: DateTime.now(),
    );
    await addTrack(track);
    return track;
  }

  Future<void> addTrack(DetectedTrack track) async {
    await DatabaseService.instance.upsertDetectedTrack(track);
    _history = [track, ..._history.where((t) => t.id != track.id)];
    notifyListeners();
  }

  Future<void> addTracks(List<DetectedTrack> tracks) async {
    for (final t in tracks.reversed) {
      await DatabaseService.instance.upsertDetectedTrack(t);
    }
    final ids = tracks.map((t) => t.id).toSet();
    _history = [...tracks, ..._history.where((t) => !ids.contains(t.id))];
    notifyListeners();
  }

  Future<void> markDownloaded(String trackId, String songId) async {
    final idx = _history.indexWhere((t) => t.id == trackId);
    if (idx < 0) return;
    final updated = _history[idx].copyWith(matchedSongId: songId);
    await DatabaseService.instance.upsertDetectedTrack(updated);
    final list = [..._history];
    list[idx] = updated;
    _history = list;
    notifyListeners();
  }

  Future<void> deleteTrack(String id) async {
    await DatabaseService.instance.deleteDetectedTrack(id);
    _history = _history.where((t) => t.id != id).toList();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await DatabaseService.instance.clearDetectedTracks();
    _history = [];
    notifyListeners();
  }

  Future<ExternalPlaylistResult?> fetchLink(String url) async {
    _linkError = null;
    _isFetchingLink = true;
    notifyListeners();

    try {
      final result = await TrackRadarService.instance.fetchPlaylistOrTrackLink(url);
      _lastPlaylist = result;
      if (result.tracks.isNotEmpty) {
        await addTracks(result.tracks);
      }
      _isFetchingLink = false;
      notifyListeners();
      return result;
    } catch (e) {
      _linkError = e
          .toString()
          .replaceFirst('FormatException: ', '')
          .replaceFirst('HttpException: ', '');
      _isFetchingLink = false;
      notifyListeners();
      return null;
    }
  }

  void clearLastPlaylist() {
    _lastPlaylist = null;
    _linkError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
