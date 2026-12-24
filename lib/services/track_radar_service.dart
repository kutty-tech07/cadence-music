import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../models/detected_track.dart';
import '../utils/formatters.dart';

class TrackRadarService {
  TrackRadarService._();
  static final TrackRadarService instance = TrackRadarService._();

  static const _methodChannel = MethodChannel('com.cadence.music/radar');
  static const _sharedTextEvents = EventChannel('com.cadence.music/shared_text_events');
  static const _userAgent = 'CadenceMusic/1.2 (Android; TrackRadar)';
  static const _uuid = Uuid();

  Stream<String> get sharedTextStream {
    if (!Platform.isAndroid) return const Stream.empty();
    return _sharedTextEvents
        .receiveBroadcastStream()
        .where((e) => e is String && e.trim().isNotEmpty)
        .map((e) => (e as String).trim())
        .handleError((_) {});
  }

  Future<String?> getInitialSharedText() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _methodChannel.invokeMethod<String>('getInitialSharedText');
    } catch (_) {
      return null;
    }
  }

  Future<bool> openExternalUrl(String url) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _methodChannel.invokeMethod<bool>('openExternalUrl', {'url': url}) ?? false;
    } catch (_) {
      return false;
    }
  }

  // =========================================================================
  // Open-Audio Search (Internet Archive public-domain / CC JSON API)
  // =========================================================================
  Future<List<OnlineAudioResult>> searchInternetArchive({
    required String title,
    String artist = '',
  }) async {
    final cleanTitle = _cleanQueryTerm(title);
    final cleanArtist = _cleanQueryTerm(artist);
    if (cleanTitle.isEmpty) return const [];

    final queryParts = <String>['mediatype:audio'];
    if (cleanArtist.isNotEmpty && cleanArtist.toLowerCase() != 'unknown artist') {
      queryParts.add('(title:("$cleanTitle") OR (title:$cleanTitle AND creator:$cleanArtist))');
    } else {
      queryParts.add('title:("$cleanTitle")');
    }

    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': queryParts.join(' AND '),
      'fl[]': 'identifier,title,creator,format',
      'rows': '8',
      'output': 'json',
    });

    final resp = await http
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return const [];

    final jsonMap = jsonDecode(resp.body) as Map<String, dynamic>;
    final docs = ((jsonMap['response'] as Map<String, dynamic>?)?['docs'] as List?) ?? const [];
    final results = <OnlineAudioResult>[];

    for (final rawDoc in docs.take(6)) {
      final doc = rawDoc as Map<String, dynamic>;
      final identifier = (doc['identifier'] as String?)?.trim();
      if (identifier == null || identifier.isEmpty) continue;

      final docTitle = _extractStringOrFirst(doc['title']) ?? cleanTitle;
      final docCreator = _extractStringOrFirst(doc['creator']) ?? 'Internet Archive';
      final pageUrl = 'https://archive.org/details/$identifier';

      OnlineAudioResult? fileHit;
      try {
        final metaUri = Uri.https('archive.org', '/metadata/$identifier/files');
        final metaResp = await http
            .get(metaUri, headers: {'User-Agent': _userAgent})
            .timeout(const Duration(seconds: 10));
        if (metaResp.statusCode == 200) {
          final files = ((jsonDecode(metaResp.body) as Map<String, dynamic>)['result'] as List?) ?? const [];
          Map<String, dynamic>? best;
          for (final rawFile in files) {
            final f = rawFile as Map<String, dynamic>;
            final name = (f['name'] as String?) ?? '';
            final lower = name.toLowerCase();
            if (!(lower.endsWith('.mp3') ||
                lower.endsWith('.m4a') ||
                lower.endsWith('.ogg') ||
                lower.endsWith('.flac'))) {
              continue;
            }
            if (best == null) {
              best = f;
            } else {
              final bestName = ((best['name'] as String?) ?? '').toLowerCase();
              if (!bestName.endsWith('.mp3') && lower.endsWith('.mp3')) {
                best = f;
              }
            }
          }
          if (best != null) {
            final name = best['name'] as String;
            final encoded = name.split('/').map(Uri.encodeComponent).join('/');
            final directUrl = 'https://archive.org/download/$identifier/$encoded';
            final size = int.tryParse('${best['size'] ?? 0}') ?? 0;
            final lengthSec = double.tryParse('${best['length'] ?? 0}') ?? 0;
            fileHit = OnlineAudioResult(
              title: docTitle,
              artist: docCreator,
              sourceName: 'Internet Archive',
              pageUrl: pageUrl,
              directDownloadUrl: directUrl,
              formatLabel: (best['format'] as String?) ?? name.split('.').last.toUpperCase(),
              sizeBytes: size,
              durationMs: (lengthSec * 1000).round(),
              isDirectDownload: true,
            );
          }
        }
      } catch (_) {}

      results.add(
        fileHit ??
            OnlineAudioResult(
              title: docTitle,
              artist: docCreator,
              sourceName: 'Internet Archive',
              pageUrl: pageUrl,
              isDirectDownload: false,
            ),
      );
    }

    return results;
  }

  /// Builds curated site & search links for opening in the built-in browser or externally.
  List<SearchLinkItem> buildSearchLinks({
    required String title,
    String artist = '',
  }) {
    final cleanArtist = artist.toLowerCase() == 'unknown artist' ? '' : artist.trim();
    final q = [cleanArtist, title.trim()].where((e) => e.isNotEmpty).join(' ');
    final enc = Uri.encodeQueryComponent(q);

    return [
      SearchLinkItem(
        label: 'Internet Archive Audio',
        subtitle: 'Public-domain & Creative Commons MP3/FLAC downloads',
        url: 'https://archive.org/search?query=$enc&and%5B%5D=mediatype%3A%22audio%22',
        kind: 'open_audio',
      ),
      SearchLinkItem(
        label: 'Jamendo Music',
        subtitle: 'Free & Creative Commons licensed music downloads',
        url: 'https://www.jamendo.com/search?qs=q%3D$enc',
        kind: 'open_audio',
      ),
      SearchLinkItem(
        label: 'Bandcamp',
        subtitle: 'Artist pages & DRM-free downloads',
        url: 'https://bandcamp.com/search?q=$enc&item_type=t',
        kind: 'store',
      ),
      SearchLinkItem(
        label: 'Spotify Web',
        subtitle: 'Open song or playlist in built-in browser',
        url: 'https://open.spotify.com/search/$enc',
        kind: 'stream',
      ),
      SearchLinkItem(
        label: 'YouTube Music',
        subtitle: 'Open official track or live performance',
        url: 'https://music.youtube.com/search?q=$enc',
        kind: 'stream',
      ),
      SearchLinkItem(
        label: 'Web Search (Download Sites)',
        subtitle: 'Search the web for official download links',
        url: 'https://www.google.com/search?q=${Uri.encodeQueryComponent('$q mp3 download official')}',
        kind: 'web',
      ),
    ];
  }

  // =========================================================================
  // External Track & Playlist Link Fetcher
  // (Deezer / Spotify oEmbed / YouTube oEmbed / SoundCloud oEmbed / M3U)
  // =========================================================================
  Future<ExternalPlaylistResult> fetchPlaylistOrTrackLink(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('Please enter a valid http:// or https:// song or playlist link.');
    }

    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();

    // 1. Deezer public playlist / album / track API
    if (host.contains('deezer.com')) {
      return _fetchDeezerLink(uri);
    }

    // 2. Spotify public track / album / playlist oEmbed API
    if (host.contains('spotify.com')) {
      return _fetchSpotifyOEmbed(rawUrl.trim());
    }

    // 3. YouTube / YouTube Music public oEmbed API
    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      return _fetchYouTubeOEmbed(rawUrl.trim());
    }

    // 4. SoundCloud public oEmbed API
    if (host.contains('soundcloud.com')) {
      return _fetchSoundCloudOEmbed(rawUrl.trim());
    }

    // 5. M3U / M3U8 playlist file URL
    if (path.endsWith('.m3u') || path.endsWith('.m3u8')) {
      final resp = await http
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) {
        throw HttpException('Could not load playlist (HTTP ${resp.statusCode}).');
      }
      final tracks = parseM3uPlaylist(
        resp.body,
        playlistName: uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'M3U Playlist',
      );
      if (tracks.isEmpty) {
        throw const FormatException('No playable tracks found in this M3U playlist.');
      }
      return ExternalPlaylistResult(
        title: uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'M3U Playlist',
        sourceName: 'M3U Playlist',
        sourceUrl: rawUrl.trim(),
        tracks: tracks,
      );
    }

    // 6. Direct audio file link pasted into Radar
    if (RegExp(r'\.(mp3|m4a|wav|flac|ogg|opus|aac|webm)$').hasMatch(path)) {
      final fileName = uri.pathSegments.isNotEmpty ? Uri.decodeComponent(uri.pathSegments.last) : 'Audio Track';
      final parsed = Formatters.parseTrackName(fileName);
      final track = DetectedTrack(
        id: _uuid.v4(),
        title: parsed.title,
        artist: parsed.artist,
        sourceApp: 'Direct Link',
        sourceUrl: rawUrl.trim(),
        directAudioUrl: rawUrl.trim(),
        detectedAt: DateTime.now(),
      );
      return ExternalPlaylistResult(
        title: track.title,
        sourceName: 'Direct Audio URL',
        sourceUrl: rawUrl.trim(),
        tracks: [track],
        note: 'Direct audio file detected — tap the track to download it directly to both App and Device storage.',
      );
    }

    throw const FormatException(
      'Supported links: Spotify, YouTube / YouTube Music, SoundCloud, Deezer, M3U/M3U8, or direct audio URLs (.mp3, .m4a, .wav, .flac, .ogg). You can also type a song name or open any site in the built-in browser!',
    );
  }

  Future<ExternalPlaylistResult> _fetchDeezerLink(Uri uri) async {
    final segs = uri.pathSegments;
    String? kind;
    String? id;
    for (var i = 0; i < segs.length - 1; i++) {
      if (['playlist', 'album', 'track'].contains(segs[i].toLowerCase())) {
        kind = segs[i].toLowerCase();
        id = segs[i + 1].split('?').first;
        break;
      }
    }
    if (kind == null || id == null || !RegExp(r'^\d+$').hasMatch(id)) {
      throw const FormatException('Could not read Deezer playlist, album, or track ID from URL.');
    }

    final apiUri = Uri.https('api.deezer.com', '/$kind/$id');
    final resp = await http
        .get(apiUri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw HttpException('Deezer API returned HTTP ${resp.statusCode}.');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    if (data.containsKey('error')) {
      throw const FormatException('Deezer link could not be loaded or is private.');
    }

    final now = DateTime.now();
    if (kind == 'track') {
      final track = DetectedTrack(
        id: _uuid.v4(),
        title: (data['title'] as String?) ?? 'Untitled',
        artist: ((data['artist'] as Map<String, dynamic>?)?['name'] as String?) ?? 'Unknown Artist',
        album: ((data['album'] as Map<String, dynamic>?)?['title'] as String?) ?? '',
        durationMs: ((data['duration'] as num?)?.toInt() ?? 0) * 1000,
        sourceApp: 'Deezer',
        sourceUrl: (data['link'] as String?) ?? uri.toString(),
        coverUrl: (data['album'] as Map<String, dynamic>?)?['cover_medium'] as String?,
        detectedAt: now,
      );
      return ExternalPlaylistResult(
        title: track.title,
        sourceName: 'Deezer Track',
        sourceUrl: uri.toString(),
        thumbnailUrl: track.coverUrl,
        tracks: [track],
      );
    }

    final plTitle = (data['title'] as String?) ?? 'Deezer $kind';
    final plCover = (data['picture_medium'] as String?) ?? (data['cover_medium'] as String?);
    final rawTracks = ((data['tracks'] as Map<String, dynamic>?)?['data'] as List?) ?? const [];
    final tracks = rawTracks.map((raw) {
      final t = raw as Map<String, dynamic>;
      final albumMap = t['album'] as Map<String, dynamic>?;
      return DetectedTrack(
        id: _uuid.v4(),
        title: (t['title'] as String?) ?? 'Untitled',
        artist: ((t['artist'] as Map<String, dynamic>?)?['name'] as String?) ?? 'Unknown Artist',
        album: (albumMap?['title'] as String?) ?? plTitle,
        durationMs: ((t['duration'] as num?)?.toInt() ?? 0) * 1000,
        sourceApp: 'Deezer',
        sourceUrl: (t['link'] as String?) ?? uri.toString(),
        playlistName: plTitle,
        coverUrl: (albumMap?['cover_medium'] as String?) ?? plCover,
        detectedAt: now,
      );
    }).toList();

    return ExternalPlaylistResult(
      title: plTitle,
      sourceName: kind == 'album' ? 'Deezer Album' : 'Deezer Playlist',
      sourceUrl: uri.toString(),
      thumbnailUrl: plCover,
      tracks: tracks,
      note: 'Fetched ${tracks.length} tracks. Tap any track to browse sites or search open-audio downloads.',
    );
  }

  Future<ExternalPlaylistResult> _fetchSpotifyOEmbed(String url) async {
    final oembedUri = Uri.https('open.spotify.com', '/oembed', {'url': url});
    final resp = await http
        .get(oembedUri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw HttpException('Spotify oEmbed returned HTTP ${resp.statusCode}.');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTitle = (data['title'] as String?)?.trim() ?? 'Spotify Item';
    final thumb = data['thumbnail_url'] as String?;
    final isPlaylist = url.contains('/playlist/');
    final isAlbum = url.contains('/album/');

    final track = DetectedTrack(
      id: _uuid.v4(),
      title: rawTitle,
      artist: isPlaylist ? 'Spotify Playlist' : (isAlbum ? 'Spotify Album' : 'Spotify'),
      album: isPlaylist ? rawTitle : '',
      sourceApp: 'Spotify',
      sourceUrl: url,
      playlistName: isPlaylist ? rawTitle : null,
      coverUrl: thumb,
      detectedAt: DateTime.now(),
    );

    return ExternalPlaylistResult(
      title: rawTitle,
      sourceName: isPlaylist ? 'Spotify Playlist' : (isAlbum ? 'Spotify Album' : 'Spotify Track'),
      sourceUrl: url,
      thumbnailUrl: thumb,
      tracks: [track],
      note: isPlaylist
          ? 'Open Spotify Web in the built-in browser to view your playlist, or import a CSV/TXT export to search every track.'
          : 'Captured details from Spotify! Tap the track to search download sites, open-audio matches, or open Spotify Web inside the app.',
    );
  }

  Future<ExternalPlaylistResult> _fetchYouTubeOEmbed(String url) async {
    final oembedUri = Uri.https('www.youtube.com', '/oembed', {'url': url, 'format': 'json'});
    final resp = await http
        .get(oembedUri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw HttpException('YouTube oEmbed returned HTTP ${resp.statusCode}.');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTitle = (data['title'] as String?)?.trim() ?? 'YouTube Track';
    final author = (data['author_name'] as String?)?.trim() ?? 'YouTube';
    final thumb = data['thumbnail_url'] as String?;
    final parsed = Formatters.parseTrackName(rawTitle);

    final track = DetectedTrack(
      id: _uuid.v4(),
      title: parsed.title,
      artist: parsed.artist != 'Unknown Artist' ? parsed.artist : author,
      sourceApp: url.contains('music.youtube.com') ? 'YouTube Music' : 'YouTube',
      sourceUrl: url,
      coverUrl: thumb,
      detectedAt: DateTime.now(),
    );

    return ExternalPlaylistResult(
      title: track.title,
      sourceName: track.sourceApp,
      sourceUrl: url,
      thumbnailUrl: thumb,
      tracks: [track],
      note: 'Captured song details. Tap the track to see sites, open-audio matches, and built-in browser links.',
    );
  }

  Future<ExternalPlaylistResult> _fetchSoundCloudOEmbed(String url) async {
    final oembedUri = Uri.https('soundcloud.com', '/oembed', {'format': 'json', 'url': url});
    final resp = await http
        .get(oembedUri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw HttpException('SoundCloud oEmbed returned HTTP ${resp.statusCode}.');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTitle = (data['title'] as String?)?.trim() ?? 'SoundCloud Track';
    final author = (data['author_name'] as String?)?.trim() ?? 'SoundCloud';
    final thumb = data['thumbnail_url'] as String?;

    final track = DetectedTrack(
      id: _uuid.v4(),
      title: rawTitle,
      artist: author,
      sourceApp: 'SoundCloud',
      sourceUrl: url,
      coverUrl: thumb,
      detectedAt: DateTime.now(),
    );

    return ExternalPlaylistResult(
      title: rawTitle,
      sourceName: 'SoundCloud',
      sourceUrl: url,
      thumbnailUrl: thumb,
      tracks: [track],
      note: 'Captured track details from SoundCloud. Tap to search sites & open-audio matches.',
    );
  }

  // =========================================================================
  // Local Playlist Text / CSV / M3U Parsers
  // =========================================================================
  List<DetectedTrack> parseM3uPlaylist(String content, {String playlistName = 'Imported M3U'}) {
    final lines = content.split(RegExp(r'\r?\n'));
    final tracks = <DetectedTrack>[];
    String? pendingTitle;
    var pendingDurationMs = 0;
    final now = DateTime.now();

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXTINF:')) {
        final commaIdx = line.indexOf(',');
        if (commaIdx != -1) {
          final meta = line.substring(8, commaIdx).trim();
          final durSec = int.tryParse(meta.split(' ').first) ?? 0;
          pendingDurationMs = durSec > 0 ? durSec * 1000 : 0;
          pendingTitle = line.substring(commaIdx + 1).trim();
        }
        continue;
      }
      if (line.startsWith('#')) continue;

      final isHttp = line.startsWith('http://') || line.startsWith('https://');
      final rawName = pendingTitle ??
          (Uri.tryParse(line)?.pathSegments.isNotEmpty == true
              ? Uri.decodeComponent(Uri.parse(line).pathSegments.last)
              : line);
      final parsed = Formatters.parseTrackName(rawName);
      tracks.add(
        DetectedTrack(
          id: _uuid.v4(),
          title: parsed.title,
          artist: parsed.artist,
          album: playlistName,
          durationMs: pendingDurationMs,
          sourceApp: 'M3U Playlist',
          sourceUrl: isHttp ? line : null,
          directAudioUrl: isHttp ? line : null,
          playlistName: playlistName,
          detectedAt: now,
        ),
      );
      pendingTitle = null;
      pendingDurationMs = 0;
    }

    return tracks;
  }

  List<DetectedTrack> parseCsvOrTextPlaylist(String content, {String playlistName = 'Imported Playlist'}) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return const [];
    if (trimmed.contains('#EXTINF:') || trimmed.startsWith('#EXTM3U')) {
      return parseM3uPlaylist(trimmed, playlistName: playlistName);
    }

    final lines = trimmed.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return const [];
    final now = DateTime.now();

    final header = lines.first.toLowerCase();
    if (header.contains(',') && (header.contains('track') || header.contains('title')) && header.contains('artist')) {
      final headers = _splitCsvLine(lines.first).map((e) => e.toLowerCase().trim()).toList();
      final titleIdx = headers.indexWhere((h) => h.contains('track name') || h == 'title' || h == 'track');
      final artistIdx = headers.indexWhere((h) => h.contains('artist'));
      final albumIdx = headers.indexWhere((h) => h.contains('album'));
      final durIdx = headers.indexWhere((h) => h.contains('duration'));

      if (titleIdx >= 0) {
        final result = <DetectedTrack>[];
        for (var i = 1; i < lines.length; i++) {
          final cols = _splitCsvLine(lines[i]);
          if (titleIdx >= cols.length) continue;
          final title = cols[titleIdx].trim();
          if (title.isEmpty) continue;
          final artist = (artistIdx >= 0 && artistIdx < cols.length && cols[artistIdx].trim().isNotEmpty)
              ? cols[artistIdx].trim()
              : 'Unknown Artist';
          final album = (albumIdx >= 0 && albumIdx < cols.length) ? cols[albumIdx].trim() : playlistName;
          final durMs = (durIdx >= 0 && durIdx < cols.length)
              ? (int.tryParse(cols[durIdx].trim()) ?? 0)
              : 0;
          result.add(
            DetectedTrack(
              id: _uuid.v4(),
              title: title,
              artist: artist,
              album: album,
              durationMs: durMs,
              sourceApp: 'CSV Import',
              playlistName: playlistName,
              detectedAt: now,
            ),
          );
        }
        return result;
      }
    }

    return lines.map((line) {
      final parsed = Formatters.parseTrackName(line.trim());
      return DetectedTrack(
        id: _uuid.v4(),
        title: parsed.title,
        artist: parsed.artist,
        album: playlistName,
        sourceApp: 'Text Import',
        playlistName: playlistName,
        detectedAt: now,
      );
    }).toList();
  }

  List<String> _splitCsvLine(String line) {
    final out = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString());
    return out;
  }

  String _cleanQueryTerm(String s) {
    return s
        .replaceAll(RegExp(r'\([^)]*(feat|ft|remaster|official|video|audio|lyric)[^)]*\)', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[[^\]]*\]'), '')
        .replaceAll('"', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String? _extractStringOrFirst(dynamic v) {
    if (v is String && v.trim().isNotEmpty) return v.trim();
    if (v is List && v.isNotEmpty) return '${v.first}'.trim();
    return null;
  }
}
