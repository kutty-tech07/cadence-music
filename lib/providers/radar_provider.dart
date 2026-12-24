import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/custom_source.dart';
import '../models/detected_track.dart';
import '../services/database_service.dart';
import '../services/track_radar_service.dart';
import '../utils/formatters.dart';

class RadarProvider extends ChangeNotifier {
  static const _uuid = Uuid();
  static const _sourcesKey = 'radar_custom_sources_v1';
  static const _defaultSourceIdKey = 'radar_default_source_id';

  List<DetectedTrack> _history = [];
  List<DetectedTrack> get history => List.unmodifiable(_history);

  List<CustomSource> _sources = List<CustomSource>.from(CustomSource.defaults);
  List<CustomSource> get sources => List.unmodifiable(_sources);
  List<CustomSource> get enabledSources =>
      _sources.where((s) => s.enabled).toList();

  String _selectedSourceId = CustomSource.defaults.first.id;
  String get selectedSourceId => _selectedSourceId;

  CustomSource get selectedSource {
    final found = _sources.where((s) => s.id == _selectedSourceId && s.enabled).firstOrNull;
    if (found != null) return found;
    return enabledSources.isNotEmpty ? enabledSources.first : CustomSource.defaults.first;
  }

  ExternalPlaylistResult? _lastPlaylist;
  ExternalPlaylistResult? get lastPlaylist => _lastPlaylist;

  bool _isFetchingLink = false;
  bool get isFetchingLink => _isFetchingLink;

  String? _linkError;
  String? get linkError => _linkError;

  Future<void> init() async {
    _history = await DatabaseService.instance.getAllDetectedTracks();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sourcesKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = CustomSource.decodeList(raw);
        if (decoded.isNotEmpty) _sources = decoded;
      } catch (_) {}
    }
    _selectedSourceId = prefs.getString(_defaultSourceIdKey) ?? CustomSource.defaults.first.id;
    notifyListeners();
  }

  Future<void> _saveSources() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sourcesKey, CustomSource.encodeList(_sources));
    await prefs.setString(_defaultSourceIdKey, _selectedSourceId);
  }

  Future<void> setSelectedSourceId(String id) async {
    _selectedSourceId = id;
    await _saveSources();
    notifyListeners();
  }

  Future<void> addCustomSource({
    required String name,
    required String urlTemplate,
    String subtitle = 'Custom site',
  }) async {
    final cleanedUrl = urlTemplate.trim();
    if (!cleanedUrl.startsWith('http://') && !cleanedUrl.startsWith('https://')) {
      throw const FormatException('URL must start with https:// or http://');
    }
    final source = CustomSource(
      id: 'custom_${_uuid.v4().substring(0, 8)}',
      name: name.trim(),
      urlTemplate: cleanedUrl,
      subtitle: subtitle.trim().isEmpty ? 'Custom site' : subtitle.trim(),
      enabled: true,
      isBuiltIn: false,
    );
    _sources = [..._sources, source];
    _selectedSourceId = source.id;
    await _saveSources();
    notifyListeners();
  }

  Future<void> toggleSourceEnabled(String id, bool enabled) async {
    _sources = _sources
        .map((s) => s.id == id ? s.copyWith(enabled: enabled) : s)
        .toList();
    if (!enabled && _selectedSourceId == id && enabledSources.isNotEmpty) {
      _selectedSourceId = enabledSources.first.id;
    }
    await _saveSources();
    notifyListeners();
  }

  Future<void> removeCustomSource(String id) async {
    _sources = _sources.where((s) => s.id != id || s.isBuiltIn).toList();
    if (_selectedSourceId == id && enabledSources.isNotEmpty) {
      _selectedSourceId = enabledSources.first.id;
    }
    await _saveSources();
    notifyListeners();
  }

  Future<void> resetSourcesToDefaults() async {
    _sources = List<CustomSource>.from(CustomSource.defaults);
    _selectedSourceId = _sources.first.id;
    await _saveSources();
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
