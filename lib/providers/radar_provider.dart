import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/detected_track.dart';
import '../services/database_service.dart';
import '../services/track_radar_service.dart';
import '../utils/formatters.dart';

class RadarProvider extends ChangeNotifier {
  static const _uuid = Uuid();

  List<DetectedTrack> _history = [];
  List<DetectedTrack> get history => List.unmodifiable(_history);

  ExternalPlaylistResult? _lastPlaylist;
  ExternalPlaylistResult? get lastPlaylist => _lastPlaylist;

  bool _isFetchingLink = false;
  bool get isFetchingLink => _isFetchingLink;

  String? _linkError;
  String? get linkError => _linkError;

  Future<void> init() async {
    _history = await DatabaseService.instance.getAllDetectedTracks();
    notifyListeners();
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

  /// Accepts either a link (Spotify/YouTube/SoundCloud/Deezer/M3U/audio) OR a plain song name.
  Future<ExternalPlaylistResult?> fetchLinkOrQuery(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    _linkError = null;
    _isFetchingLink = true;
    notifyListeners();

    final looksLikeUrl = trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (!looksLikeUrl) {
      final parsed = Formatters.parseTrackName(trimmed);
      final track = DetectedTrack(
        id: _uuid.v4(),
        title: parsed.title,
        artist: parsed.artist,
        sourceApp: 'Search',
        detectedAt: DateTime.now(),
      );
      await addTrack(track);
      final result = ExternalPlaylistResult(
        title: track.title,
        sourceName: 'Search Query',
        sourceUrl: '',
        tracks: [track],
      );
      _lastPlaylist = result;
      _isFetchingLink = false;
      notifyListeners();
      return result;
    }

    try {
      final result = await TrackRadarService.instance.fetchPlaylistOrTrackLink(trimmed);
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
}
