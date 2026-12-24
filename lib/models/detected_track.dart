class DetectedTrack {
  const DetectedTrack({
    required this.id,
    required this.title,
    required this.artist,
    this.album = '',
    this.durationMs = 0,
    required this.sourceApp,
    this.sourceUrl,
    this.directAudioUrl,
    this.playlistName,
    this.coverUrl,
    required this.detectedAt,
    this.matchedSongId,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final String sourceApp;
  final String? sourceUrl;
  final String? directAudioUrl;
  final String? playlistName;
  final String? coverUrl;
  final DateTime detectedAt;
  final String? matchedSongId;

  bool get isDownloaded => matchedSongId != null && matchedSongId!.isNotEmpty;

  String get searchQuery {
    final a = artist.trim();
    if (a.isEmpty || a.toLowerCase() == 'unknown artist') return title.trim();
    return '$a - $title'.trim();
  }

  DetectedTrack copyWith({
    String? matchedSongId,
    String? directAudioUrl,
    String? sourceUrl,
    String? playlistName,
    String? coverUrl,
  }) {
    return DetectedTrack(
      id: id,
      title: title,
      artist: artist,
      album: album,
      durationMs: durationMs,
      sourceApp: sourceApp,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      directAudioUrl: directAudioUrl ?? this.directAudioUrl,
      playlistName: playlistName ?? this.playlistName,
      coverUrl: coverUrl ?? this.coverUrl,
      detectedAt: detectedAt,
      matchedSongId: matchedSongId ?? this.matchedSongId,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'duration_ms': durationMs,
        'source_app': sourceApp,
        'source_url': sourceUrl,
        'direct_audio_url': directAudioUrl,
        'playlist_name': playlistName,
        'cover_url': coverUrl,
        'detected_at': detectedAt.millisecondsSinceEpoch,
        'matched_song_id': matchedSongId,
      };

  static DetectedTrack fromMap(Map<String, Object?> map) => DetectedTrack(
        id: map['id'] as String,
        title: (map['title'] as String?) ?? 'Untitled',
        artist: (map['artist'] as String?) ?? 'Unknown Artist',
        album: (map['album'] as String?) ?? '',
        durationMs: (map['duration_ms'] as int?) ?? 0,
        sourceApp: (map['source_app'] as String?) ?? 'Media Player',
        sourceUrl: map['source_url'] as String?,
        directAudioUrl: map['direct_audio_url'] as String?,
        playlistName: map['playlist_name'] as String?,
        coverUrl: map['cover_url'] as String?,
        detectedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['detected_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
        matchedSongId: map['matched_song_id'] as String?,
      );
}

class LiveExternalTrack {
  const LiveExternalTrack({
    required this.title,
    required this.artist,
    required this.album,
    required this.durationMs,
    required this.packageName,
    required this.sourceApp,
    required this.isPlaying,
    required this.timestampMs,
  });

  final String title;
  final String artist;
  final String album;
  final int durationMs;
  final String packageName;
  final String sourceApp;
  final bool isPlaying;
  final int timestampMs;

  static LiveExternalTrack? fromDynamic(dynamic raw) {
    if (raw is! Map) return null;
    final title = (raw['title'] as String?)?.trim() ?? '';
    if (title.isEmpty) return null;
    return LiveExternalTrack(
      title: title,
      artist: (raw['artist'] as String?)?.trim().isNotEmpty == true
          ? (raw['artist'] as String).trim()
          : 'Unknown Artist',
      album: (raw['album'] as String?)?.trim() ?? '',
      durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
      packageName: (raw['packageName'] as String?) ?? '',
      sourceApp: (raw['sourceApp'] as String?) ?? 'Media Player',
      isPlaying: (raw['isPlaying'] as bool?) ?? true,
      timestampMs: (raw['timestampMs'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
    );
  }
}

class OnlineAudioResult {
  const OnlineAudioResult({
    required this.title,
    required this.artist,
    required this.sourceName,
    required this.pageUrl,
    this.directDownloadUrl,
    this.formatLabel,
    this.sizeBytes = 0,
    this.durationMs = 0,
    this.isDirectDownload = false,
  });

  final String title;
  final String artist;
  final String sourceName;
  final String pageUrl;
  final String? directDownloadUrl;
  final String? formatLabel;
  final int sizeBytes;
  final int durationMs;
  final bool isDirectDownload;
}

class SearchLinkItem {
  const SearchLinkItem({
    required this.label,
    required this.subtitle,
    required this.url,
    required this.kind,
  });

  final String label;
  final String subtitle;
  final String url;
  final String kind; // 'open_audio' | 'store' | 'stream' | 'web'
}

class ExternalPlaylistResult {
  const ExternalPlaylistResult({
    required this.title,
    required this.sourceName,
    required this.sourceUrl,
    this.thumbnailUrl,
    required this.tracks,
    this.note,
  });

  final String title;
  final String sourceName;
  final String sourceUrl;
  final String? thumbnailUrl;
  final List<DetectedTrack> tracks;
  final String? note;
}
