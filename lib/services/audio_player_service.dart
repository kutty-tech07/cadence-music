import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';

class EqualizerPreset {
  const EqualizerPreset(this.name, this.gainsDb);
  final String name;
  final List<double> gainsDb;
}

class AudioPlayerService extends ChangeNotifier {
  AudioPlayerService({
    required this.onDurationLearned,
    required this.onSongStarted,
  }) {
    _equalizer = Platform.isAndroid ? AndroidEqualizer() : null;
    _loudnessEnhancer = Platform.isAndroid ? AndroidLoudnessEnhancer() : null;

    _player = AudioPlayer(
      audioPipeline: Platform.isAndroid
          ? AudioPipeline(
              androidAudioEffects: [
                ?_equalizer,
                ?_loudnessEnhancer,
              ],
            )
          : null,
    );

    _init();
  }

  final Future<void> Function(String songId, int durationMs) onDurationLearned;
  final Future<void> Function(String songId) onSongStarted;

  late final AudioPlayer _player;
  late final AndroidEqualizer? _equalizer;
  late final AndroidLoudnessEnhancer? _loudnessEnhancer;

  AudioPlayer get player => _player;

  List<Song> _queue = [];
  List<Song> get queue => List.unmodifiable(_queue);

  int? _currentIndex;
  int? get currentIndex => _currentIndex;

  Song? get currentSong {
    final idx = _currentIndex;
    if (idx == null || idx < 0 || idx >= _queue.length) return null;
    return _queue[idx];
  }

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  Duration _position = Duration.zero;
  Duration get position => _position;

  Duration _duration = Duration.zero;
  Duration get duration => _duration;

  bool _shuffleEnabled = false;
  bool get shuffleEnabled => _shuffleEnabled;

  LoopMode _loopMode = LoopMode.all;
  LoopMode get loopMode => _loopMode;

  double _speed = 1.0;
  double get speed => _speed;

  double _volume = 1.0;
  double get volume => _volume;

  // Equalizer state
  bool _eqEnabled = false;
  bool get eqEnabled => _eqEnabled;

  String _activePreset = 'Flat';
  String get activePreset => _activePreset;

  List<AndroidEqualizerBand> _eqBands = [];
  List<AndroidEqualizerBand> get eqBands => _eqBands;

  List<double> _savedBandGains = [];
  double _loudnessGainDb = 0.0;
  double get loudnessGainDb => _loudnessGainDb;
  bool _loudnessEnabled = false;
  bool get loudnessEnabled => _loudnessEnabled;

  static const List<EqualizerPreset> presets = [
    EqualizerPreset('Flat', [0, 0, 0, 0, 0]),
    EqualizerPreset('Warm', [3, 1.5, 0, -1, -2]),
    EqualizerPreset('Bass Boost', [6, 4, 0, -1, 0]),
    EqualizerPreset('Vocal', [-2, 0, 3.5, 3, 1]),
    EqualizerPreset('Electronic', [5, 1.5, -1, 2.5, 4]),
    EqualizerPreset('Rock', [4, 2, -1, 2, 4]),
    EqualizerPreset('Acoustic', [2, 1, 1.5, 2, 1.5]),
  ];

  // Sleep timer state
  Timer? _sleepTimer;
  Duration? _sleepRemaining;
  Duration? get sleepRemaining => _sleepRemaining;
  bool _sleepAtEndOfTrack = false;
  bool get sleepAtEndOfTrack => _sleepAtEndOfTrack;

  String? _lastCountedSongId;
  bool _eqInitialized = false;

  final List<StreamSubscription<dynamic>> _subs = [];

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    await _loadPrefs();

    _subs.add(_player.playingStream.listen((playing) {
      _isPlaying = playing;
      notifyListeners();
    }));

    _subs.add(_player.positionStream.listen((pos) {
      _position = pos;
      notifyListeners();
    }));

    _subs.add(_player.durationStream.listen((dur) {
      if (dur != null && dur > Duration.zero) {
        _duration = dur;
        final song = currentSong;
        if (song != null && song.durationMs != dur.inMilliseconds) {
          onDurationLearned(song.id, dur.inMilliseconds);
        }
        notifyListeners();
      }
    }));

    _subs.add(_player.currentIndexStream.listen((idx) {
      final prevSongId = currentSong?.id;
      if (_sleepAtEndOfTrack && prevSongId != null && idx != _currentIndex) {
        _sleepAtEndOfTrack = false;
        _player.pause();
      }
      _currentIndex = idx;
      final song = currentSong;
      if (song != null && song.id != _lastCountedSongId) {
        _lastCountedSongId = song.id;
        onSongStarted(song.id);
      }
      if (!_eqInitialized) {
        _initEqualizerParameters();
      }
      notifyListeners();
    }));

    _subs.add(_player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed && _sleepAtEndOfTrack) {
        _sleepAtEndOfTrack = false;
        _player.pause();
        notifyListeners();
      }
    }));

    await _player.setLoopMode(_loopMode);
    await _player.setSpeed(_speed);
    await _player.setShuffleModeEnabled(_shuffleEnabled);
  }

  Future<void> _initEqualizerParameters() async {
    if (_equalizer == null) return;
    try {
      final params = await _equalizer.parameters;
      _eqBands = params.bands;
      _eqInitialized = true;

      await _equalizer.setEnabled(_eqEnabled);
      for (var i = 0; i < _eqBands.length; i++) {
        if (i < _savedBandGains.length) {
          final clamped = _savedBandGains[i].clamp(params.minDecibels, params.maxDecibels);
          await _eqBands[i].setGain(clamped);
        }
      }
      if (_loudnessEnhancer != null) {
        await _loudnessEnhancer.setEnabled(_loudnessEnabled);
        await _loudnessEnhancer.setTargetGain(_loudnessGainDb);
      }
      notifyListeners();
    } catch (_) {
      // Some Android emulators delay audio effect initialization until playback starts.
    }
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _speed = prefs.getDouble('player_speed') ?? 1.0;
    _shuffleEnabled = prefs.getBool('player_shuffle') ?? false;
    final loopIdx = prefs.getInt('player_loop') ?? LoopMode.all.index;
    _loopMode = LoopMode.values[loopIdx.clamp(0, LoopMode.values.length - 1)];
    _eqEnabled = prefs.getBool('eq_enabled') ?? false;
    _activePreset = prefs.getString('eq_preset') ?? 'Flat';
    _loudnessEnabled = prefs.getBool('loudness_enabled') ?? false;
    _loudnessGainDb = prefs.getDouble('loudness_gain_db') ?? 0.0;
    final rawGains = prefs.getStringList('eq_gains');
    if (rawGains != null) {
      _savedBandGains = rawGains.map((e) => double.tryParse(e) ?? 0.0).toList();
    }
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('player_speed', _speed);
    await prefs.setBool('player_shuffle', _shuffleEnabled);
    await prefs.setInt('player_loop', _loopMode.index);
    await prefs.setBool('eq_enabled', _eqEnabled);
    await prefs.setString('eq_preset', _activePreset);
    await prefs.setBool('loudness_enabled', _loudnessEnabled);
    await prefs.setDouble('loudness_gain_db', _loudnessGainDb);
    await prefs.setStringList(
      'eq_gains',
      _eqBands.isNotEmpty
          ? _eqBands.map((b) => b.gain.toStringAsFixed(2)).toList()
          : _savedBandGains.map((g) => g.toStringAsFixed(2)).toList(),
    );
  }

  AudioSource _toAudioSource(Song song) {
    final uri = song.playableUri;
    if (uri == null) {
      throw StateError('Song "${song.title}" has no accessible file on app or device storage.');
    }
    return AudioSource.uri(
      uri,
      tag: MediaItem(
        id: song.id,
        title: song.title,
        artist: song.artist,
        album: song.album,
        duration: song.durationMs > 0 ? Duration(milliseconds: song.durationMs) : null,
        artUri: (song.coverPath != null && song.coverPath!.isNotEmpty)
            ? Uri.file(song.coverPath!)
            : null,
      ),
    );
  }

  Future<void> playQueue(List<Song> songs, {int initialIndex = 0}) async {
    final playable = songs.where((s) => s.playableUri != null).toList();
    if (playable.isEmpty) return;

    _queue = playable;
    final targetIdx = initialIndex.clamp(0, playable.length - 1);
    final sources = playable.map(_toAudioSource).toList();

    await _player.setAudioSources(
      sources,
      initialIndex: targetIdx,
      initialPosition: Duration.zero,
    );
    _currentIndex = targetIdx;
    _lastCountedSongId = null;
    await _player.setSpeed(_speed);
    await _player.play();
    await _initEqualizerParameters();
    notifyListeners();
  }

  Future<void> playSong(Song song, {List<Song>? contextList}) async {
    final list = contextList ?? [song];
    final idx = list.indexWhere((s) => s.id == song.id);
    await playQueue(list, initialIndex: idx >= 0 ? idx : 0);
  }

  Future<void> addToQueue(Song song) async {
    if (song.playableUri == null) return;
    if (_queue.isEmpty) {
      await playQueue([song]);
      return;
    }
    _queue = [..._queue, song];
    await _player.addAudioSource(_toAudioSource(song));
    notifyListeners();
  }

  Future<void> playNext(Song song) async {
    if (song.playableUri == null) return;
    if (_queue.isEmpty || _currentIndex == null) {
      await playQueue([song]);
      return;
    }
    final insertAt = (_currentIndex! + 1).clamp(0, _queue.length);
    final updated = [..._queue]..insert(insertAt, song);
    _queue = updated;
    await _player.insertAudioSource(insertAt, _toAudioSource(song));
    notifyListeners();
  }

  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _queue.length) return;
    final updated = [..._queue]..removeAt(index);
    _queue = updated;
    await _player.removeAudioSourceAt(index);
    notifyListeners();
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex < 0 || newIndex >= _queue.length || oldIndex == newIndex) return;

    final updated = [..._queue];
    final item = updated.removeAt(oldIndex);
    updated.insert(newIndex, item);
    _queue = updated;

    await _player.moveAudioSource(oldIndex, newIndex);
    notifyListeners();
  }

  /// Sync updated song metadata (title, artist, cover, lyrics) into queue without interrupting playback.
  void syncUpdatedSong(Song updated) {
    final idx = _queue.indexWhere((s) => s.id == updated.id);
    if (idx >= 0) {
      final list = [..._queue];
      list[idx] = updated;
      _queue = list;
      notifyListeners();
    }
  }

  Future<void> removeSongById(String songId) async {
    for (var i = _queue.length - 1; i >= 0; i--) {
      if (_queue[i].id == songId) {
        await removeFromQueue(i);
      }
    }
  }

  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> seekToIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    await _player.seek(Duration.zero, index: index);
    await _player.play();
  }

  Future<void> skipNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (_queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: 0);
    }
  }

  Future<void> skipPrevious() async {
    if (_position.inSeconds > 3) {
      await _player.seek(Duration.zero);
    } else if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else if (_queue.isNotEmpty) {
      await _player.seek(Duration.zero, index: _queue.length - 1);
    }
  }

  Future<void> toggleShuffle() async {
    _shuffleEnabled = !_shuffleEnabled;
    if (_shuffleEnabled) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(_shuffleEnabled);
    await _savePrefs();
    notifyListeners();
  }

  Future<void> cycleLoopMode() async {
    switch (_loopMode) {
      case LoopMode.off:
        _loopMode = LoopMode.all;
        break;
      case LoopMode.all:
        _loopMode = LoopMode.one;
        break;
      case LoopMode.one:
        _loopMode = LoopMode.off;
        break;
    }
    await _player.setLoopMode(_loopMode);
    await _savePrefs();
    notifyListeners();
  }

  Future<void> setSpeed(double newSpeed) async {
    _speed = newSpeed.clamp(0.5, 2.5);
    await _player.setSpeed(_speed);
    await _savePrefs();
    notifyListeners();
  }

  Future<void> setVolume(double newVolume) async {
    _volume = newVolume.clamp(0.0, 1.0);
    await _player.setVolume(_volume);
    notifyListeners();
  }

  // ---- Equalizer & Loudness / Bass Boost ----
  Future<void> ensureEqLoaded() async {
    if (!_eqInitialized) await _initEqualizerParameters();
  }

  Future<void> setEqEnabled(bool enabled) async {
    _eqEnabled = enabled;
    if (_equalizer != null) {
      try {
        await _equalizer.setEnabled(enabled);
      } catch (_) {}
    }
    await _savePrefs();
    notifyListeners();
  }

  Future<void> setBandGain(int index, double gainDb) async {
    if (index < 0 || index >= _eqBands.length) return;
    _activePreset = 'Custom';
    await _eqBands[index].setGain(gainDb);
    await _savePrefs();
    notifyListeners();
  }

  Future<void> applyPreset(EqualizerPreset preset) async {
    _activePreset = preset.name;
    _eqEnabled = true;
    if (_equalizer != null) {
      try {
        await _equalizer.setEnabled(true);
        final params = await _equalizer.parameters;
        for (var i = 0; i < _eqBands.length && i < preset.gainsDb.length; i++) {
          final clamped = preset.gainsDb[i].clamp(params.minDecibels, params.maxDecibels);
          await _eqBands[i].setGain(clamped);
        }
      } catch (_) {}
    }
    _savedBandGains = List<double>.from(preset.gainsDb);
    await _savePrefs();
    notifyListeners();
  }

  Future<void> setLoudnessEnabled(bool enabled) async {
    _loudnessEnabled = enabled;
    if (_loudnessEnhancer != null) {
      try {
        await _loudnessEnhancer.setEnabled(enabled);
      } catch (_) {}
    }
    await _savePrefs();
    notifyListeners();
  }

  Future<void> setLoudnessGainDb(double db) async {
    _loudnessGainDb = db.clamp(0.0, 10.0);
    if (_loudnessEnhancer != null) {
      try {
        await _loudnessEnhancer.setTargetGain(_loudnessGainDb);
        if (_loudnessGainDb > 0 && !_loudnessEnabled) {
          _loudnessEnabled = true;
          await _loudnessEnhancer.setEnabled(true);
        }
      } catch (_) {}
    }
    await _savePrefs();
    notifyListeners();
  }

  // ---- Sleep Timer ----
  void startSleepTimer(Duration duration) {
    cancelSleepTimer();
    _sleepRemaining = duration;
    _sleepAtEndOfTrack = false;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final rem = _sleepRemaining;
      if (rem == null || rem.inSeconds <= 1) {
        timer.cancel();
        _sleepTimer = null;
        _sleepRemaining = null;
        await _player.pause();
        await _player.setVolume(_volume);
        notifyListeners();
        return;
      }
      _sleepRemaining = rem - const Duration(seconds: 1);
      // Gentle fade out in the last 10 seconds
      if (_sleepRemaining!.inSeconds <= 10) {
        await _player.setVolume(_volume * (_sleepRemaining!.inSeconds / 10));
      }
      notifyListeners();
    });
    notifyListeners();
  }

  void setSleepAtEndOfTrack(bool enabled) {
    if (enabled) {
      _sleepTimer?.cancel();
      _sleepTimer = null;
      _sleepRemaining = null;
    }
    _sleepAtEndOfTrack = enabled;
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepRemaining = null;
    _sleepAtEndOfTrack = false;
    _player.setVolume(_volume);
    notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }
}
