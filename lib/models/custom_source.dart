import 'dart:convert';

class CustomSource {
  const CustomSource({
    required this.id,
    required this.name,
    required this.urlTemplate,
    this.subtitle = 'Custom search site',
    this.enabled = true,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  /// URL template supporting `{query}` placeholder (URL-encoded automatically).
  /// If `{query}` is omitted, the URL opens directly as a homepage/bookmark.
  final String urlTemplate;
  final String subtitle;
  final bool enabled;
  final bool isBuiltIn;

  String resolveUrl(String query) {
    final trimmed = query.trim();
    if (!urlTemplate.contains('{query}')) return urlTemplate;
    return urlTemplate.replaceAll('{query}', Uri.encodeQueryComponent(trimmed));
  }

  CustomSource copyWith({
    String? name,
    String? urlTemplate,
    String? subtitle,
    bool? enabled,
  }) {
    return CustomSource(
      id: id,
      name: name ?? this.name,
      urlTemplate: urlTemplate ?? this.urlTemplate,
      subtitle: subtitle ?? this.subtitle,
      enabled: enabled ?? this.enabled,
      isBuiltIn: isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'urlTemplate': urlTemplate,
        'subtitle': subtitle,
        'enabled': enabled,
        'isBuiltIn': isBuiltIn,
      };

  static CustomSource fromJson(Map<String, dynamic> json) => CustomSource(
        id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
        name: (json['name'] as String?) ?? 'Site',
        urlTemplate: (json['urlTemplate'] as String?) ?? 'https://archive.org',
        subtitle: (json['subtitle'] as String?) ?? 'Custom site',
        enabled: (json['enabled'] as bool?) ?? true,
        isBuiltIn: (json['isBuiltIn'] as bool?) ?? false,
      );

  static String encodeList(List<CustomSource> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<CustomSource> decodeList(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map(CustomSource.fromJson)
        .toList();
  }

  static const List<CustomSource> defaults = [
    CustomSource(
      id: 'builtin_archive',
      name: 'Internet Archive Audio',
      subtitle: 'Public-domain & Creative Commons MP3/FLAC',
      urlTemplate: 'https://archive.org/search?query={query}&and%5B%5D=mediatype%3A%22audio%22',
      isBuiltIn: true,
    ),
    CustomSource(
      id: 'builtin_jamendo',
      name: 'Jamendo Music',
      subtitle: 'Free & Creative Commons licensed tracks',
      urlTemplate: 'https://www.jamendo.com/search?qs=q%3D{query}',
      isBuiltIn: true,
    ),
    CustomSource(
      id: 'builtin_bandcamp',
      name: 'Bandcamp',
      subtitle: 'Artist pages & DRM-free downloads',
      urlTemplate: 'https://bandcamp.com/search?q={query}&item_type=t',
      isBuiltIn: true,
    ),
    CustomSource(
      id: 'builtin_spotify',
      name: 'Spotify Web',
      subtitle: 'Browse song, album & playlist pages',
      urlTemplate: 'https://open.spotify.com/search/{query}',
      isBuiltIn: true,
    ),
    CustomSource(
      id: 'builtin_ytmusic',
      name: 'YouTube Music',
      subtitle: 'Official tracks & live sessions',
      urlTemplate: 'https://music.youtube.com/search?q={query}',
      isBuiltIn: true,
    ),
    CustomSource(
      id: 'builtin_google',
      name: 'Web Search',
      subtitle: 'Find official sites & releases',
      urlTemplate: 'https://www.google.com/search?q={query}',
      isBuiltIn: true,
    ),
  ];
}

class PlayHistoryEntry {
  const PlayHistoryEntry({
    required this.id,
    required this.songId,
    required this.title,
    required this.artist,
    required this.album,
    required this.playedAt,
  });

  final int? id;
  final String songId;
  final String title;
  final String artist;
  final String album;
  final DateTime playedAt;

  Map<String, Object?> toMap() => {
        'song_id': songId,
        'title': title,
        'artist': artist,
        'album': album,
        'played_at': playedAt.millisecondsSinceEpoch,
      };

  static PlayHistoryEntry fromMap(Map<String, Object?> map) => PlayHistoryEntry(
        id: map['id'] as int?,
        songId: (map['song_id'] as String?) ?? '',
        title: (map['title'] as String?) ?? 'Untitled',
        artist: (map['artist'] as String?) ?? 'Unknown Artist',
        album: (map['album'] as String?) ?? '',
        playedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['played_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
