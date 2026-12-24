enum StorageMode {
  both('both', 'App + Device'),
  appOnly('app_only', 'App Only'),
  deviceOnly('device_only', 'Device Only');

  const StorageMode(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static StorageMode fromDb(String? v) {
    switch (v) {
      case 'app_only':
        return StorageMode.appOnly;
      case 'device_only':
        return StorageMode.deviceOnly;
      default:
        return StorageMode.both;
    }
  }
}

class Song {
  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    this.genre = 'Music',
    this.durationMs = 0,
    this.sourceUrl,
    this.appFilePath,
    this.deviceFileUri,
    this.deviceDisplayPath,
    this.coverPath,
    this.lyrics,
    this.storageMode = StorageMode.both,
    this.isFavorite = false,
    this.playCount = 0,
    this.fileSizeBytes = 0,
    this.mimeType = 'audio/mpeg',
    required this.dateAdded,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String genre;
  final int durationMs;
  final String? sourceUrl;
  final String? appFilePath;
  final String? deviceFileUri;
  final String? deviceDisplayPath;
  final String? coverPath;
  final String? lyrics;
  final StorageMode storageMode;
  final bool isFavorite;
  final int playCount;
  final int fileSizeBytes;
  final String mimeType;
  final DateTime dateAdded;

  bool get hasAppCopy => appFilePath != null && appFilePath!.isNotEmpty;
  bool get hasDeviceCopy => deviceFileUri != null && deviceFileUri!.isNotEmpty;

  String get storageBadge {
    if (hasAppCopy && hasDeviceCopy) return 'App + Device';
    if (hasAppCopy) return 'App Only';
    if (hasDeviceCopy) return 'Device Only';
    return 'Missing';
  }

  /// Prefer private app storage copy for guaranteed offline playback, fall back to MediaStore URI.
  Uri? get playableUri {
    if (hasAppCopy) return Uri.file(appFilePath!);
    if (hasDeviceCopy) {
      if (deviceFileUri!.startsWith('content://')) {
        return Uri.parse(deviceFileUri!);
      }
      return Uri.file(deviceFileUri!);
    }
    return null;
  }

  Song copyWith({
    String? title,
    String? artist,
    String? album,
    String? genre,
    int? durationMs,
    String? sourceUrl,
    String? appFilePath,
    bool clearAppFile = false,
    String? deviceFileUri,
    bool clearDeviceFile = false,
    String? deviceDisplayPath,
    String? coverPath,
    bool clearCover = false,
    String? lyrics,
    bool clearLyrics = false,
    StorageMode? storageMode,
    bool? isFavorite,
    int? playCount,
    int? fileSizeBytes,
    String? mimeType,
  }) {
    return Song(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      genre: genre ?? this.genre,
      durationMs: durationMs ?? this.durationMs,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      appFilePath: clearAppFile ? null : (appFilePath ?? this.appFilePath),
      deviceFileUri:
          clearDeviceFile ? null : (deviceFileUri ?? this.deviceFileUri),
      deviceDisplayPath: clearDeviceFile
          ? null
          : (deviceDisplayPath ?? this.deviceDisplayPath),
      coverPath: clearCover ? null : (coverPath ?? this.coverPath),
      lyrics: clearLyrics ? null : (lyrics ?? this.lyrics),
      storageMode: storageMode ?? this.storageMode,
      isFavorite: isFavorite ?? this.isFavorite,
      playCount: playCount ?? this.playCount,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      mimeType: mimeType ?? this.mimeType,
      dateAdded: dateAdded,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'genre': genre,
        'duration_ms': durationMs,
        'source_url': sourceUrl,
        'app_file_path': appFilePath,
        'device_file_uri': deviceFileUri,
        'device_display_path': deviceDisplayPath,
        'cover_path': coverPath,
        'lyrics': lyrics,
        'storage_mode': storageMode.dbValue,
        'is_favorite': isFavorite ? 1 : 0,
        'play_count': playCount,
        'file_size_bytes': fileSizeBytes,
        'mime_type': mimeType,
        'date_added': dateAdded.millisecondsSinceEpoch,
      };

  static Song fromMap(Map<String, Object?> map) {
    return Song(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? 'Untitled',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      album: (map['album'] as String?) ?? 'Cadence Downloads',
      genre: (map['genre'] as String?) ?? 'Music',
      durationMs: (map['duration_ms'] as int?) ?? 0,
      sourceUrl: map['source_url'] as String?,
      appFilePath: map['app_file_path'] as String?,
      deviceFileUri: map['device_file_uri'] as String?,
      deviceDisplayPath: map['device_display_path'] as String?,
      coverPath: map['cover_path'] as String?,
      lyrics: map['lyrics'] as String?,
      storageMode: StorageMode.fromDb(map['storage_mode'] as String?),
      isFavorite: ((map['is_favorite'] as int?) ?? 0) == 1,
      playCount: (map['play_count'] as int?) ?? 0,
      fileSizeBytes: (map['file_size_bytes'] as int?) ?? 0,
      mimeType: (map['mime_type'] as String?) ?? 'audio/mpeg',
      dateAdded: DateTime.fromMillisecondsSinceEpoch(
        (map['date_added'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    this.description = '',
    required this.songIds,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String description;
  final List<String> songIds;
  final DateTime createdAt;

  Playlist copyWith({
    String? name,
    String? description,
    List<String>? songIds,
  }) {
    return Playlist(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      songIds: songIds ?? this.songIds,
      createdAt: createdAt,
    );
  }
}

class LyricLine {
  const LyricLine({required this.timestamp, required this.text});
  final Duration? timestamp;
  final String text;
}

class RssEpisode {
  const RssEpisode({
    required this.title,
    required this.audioUrl,
    required this.artist,
    required this.album,
    this.durationMs = 0,
    this.imageUrl,
    this.mimeType,
    this.publishedText,
    this.description,
  });

  final String title;
  final String audioUrl;
  final String artist;
  final String album;
  final int durationMs;
  final String? imageUrl;
  final String? mimeType;
  final String? publishedText;
  final String? description;
}

enum DownloadStatus { queued, downloading, savingDevice, completed, failed, canceled }

class DownloadTask {
  DownloadTask({
    required this.id,
    required this.url,
    required this.title,
    required this.artist,
    required this.album,
    this.coverUrl,
    required this.storageMode,
    this.status = DownloadStatus.queued,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.errorMessage,
    this.savedSongId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String url;
  String title;
  String artist;
  String album;
  final String? coverUrl;
  final StorageMode storageMode;
  DownloadStatus status;
  int receivedBytes;
  int totalBytes;
  String? errorMessage;
  String? savedSongId;
  final DateTime createdAt;

  double? get progress =>
      totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : null;
}
