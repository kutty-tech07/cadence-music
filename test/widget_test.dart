import 'package:cadence_music/models/custom_source.dart';
import 'package:cadence_music/models/detected_track.dart';
import 'package:cadence_music/models/song.dart';
import 'package:cadence_music/services/download_service.dart';
import 'package:cadence_music/services/track_radar_service.dart';
import 'package:cadence_music/utils/formatters.dart';
import 'package:cadence_music/utils/lrc_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Formatters', () {
    test('formats durations properly', () {
      expect(Formatters.duration(const Duration(seconds: 75)), '1:15');
      expect(Formatters.duration(const Duration(hours: 1, minutes: 2, seconds: 5)), '1:02:05');
    });

    test('parses track names with artist separator', () {
      final res = Formatters.parseTrackName('Artist_One - Great_Song.mp3');
      expect(res.artist, 'Artist One');
      expect(res.title, 'Great Song');
    });

    test('guesses extensions and MIME types', () {
      expect(Formatters.guessExtensionFromUrlOrMime('https://x.com/a.flac?t=1', null), 'flac');
      expect(Formatters.guessExtensionFromUrlOrMime('https://x.com/stream', 'audio/mp4'), 'm4a');
      expect(Formatters.mimeFromExtension('ogg'), 'audio/ogg');
    });

    test('parses iTunes durations', () {
      expect(Formatters.parseItunesDurationMs('185'), 185000);
      expect(Formatters.parseItunesDurationMs('03:10'), 190000);
      expect(Formatters.parseItunesDurationMs('1:00:05'), 3605000);
    });
  });

  group('LrcParser', () {
    test('parses synced timestamps and resolves active line', () {
      const sample = '''
[ar:Cadence]
[00:05.00] First line
[00:12.50] Second line
[00:20.00] Third line
''';
      expect(LrcParser.hasSyncedTimestamps(sample), isTrue);
      final lines = LrcParser.parse(sample);
      expect(lines.length, 3);
      expect(lines[0].text, 'First line');
      expect(LrcParser.activeIndexAt(lines, const Duration(seconds: 2)), -1);
      expect(LrcParser.activeIndexAt(lines, const Duration(seconds: 6)), 0);
      expect(LrcParser.activeIndexAt(lines, const Duration(seconds: 15)), 1);
      expect(LrcParser.activeIndexAt(lines, const Duration(seconds: 25)), 2);
    });

    test('parses plain text lyrics', () {
      const sample = 'Line one\nLine two';
      expect(LrcParser.hasSyncedTimestamps(sample), isFalse);
      final lines = LrcParser.parse(sample);
      expect(lines.length, 2);
      expect(lines[0].timestamp, isNull);
    });
  });

  group('Song dual-storage model', () {
    test('round-trips map serialization and badges', () {
      final song = Song(
        id: 's1',
        title: 'Drift',
        artist: 'Cadence',
        album: 'Test',
        appFilePath: '/data/songs/s1.mp3',
        deviceFileUri: 'content://media/external/audio/media/42',
        deviceDisplayPath: 'Music/Cadence/Cadence - Drift.mp3',
        storageMode: StorageMode.both,
        isFavorite: true,
        dateAdded: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      expect(song.hasAppCopy, isTrue);
      expect(song.hasDeviceCopy, isTrue);
      expect(song.storageBadge, 'App + Device');
      final restored = Song.fromMap(song.toMap());
      expect(restored.id, song.id);
      expect(restored.isFavorite, isTrue);
      expect(restored.deviceFileUri, song.deviceFileUri);
      expect(restored.appFilePath, song.appFilePath);
    });
  });

  group('RSS parser', () {
    test('extracts audio enclosure episodes from RSS XML', () {
      const rss = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
  <channel>
    <title>Indie Radio</title>
    <itunes:author>Host Name</itunes:author>
    <item>
      <title>Episode 1</title>
      <enclosure url="https://example.com/ep1.mp3" type="audio/mpeg" />
      <itunes:duration>04:12</itunes:duration>
    </item>
  </channel>
</rss>''';
      final parsed = DownloadService.instance.parseRssFeed(rss);
      expect(parsed.title, 'Indie Radio');
      expect(parsed.episodes.length, 1);
      expect(parsed.episodes.first.title, 'Episode 1');
      expect(parsed.episodes.first.audioUrl, 'https://example.com/ep1.mp3');
      expect(parsed.episodes.first.durationMs, 252000);
    });
  });

  group('TrackRadarService parsers & links', () {
    test('parses M3U playlist with EXTINF durations and HTTP stream URLs', () {
      const m3u = '''#EXTM3U
#EXTINF:215,Artist A - Song One
https://example.com/song1.mp3
#EXTINF:180,Song Two
https://example.com/song2.mp3
''';
      final tracks = TrackRadarService.instance.parseM3uPlaylist(m3u, playlistName: 'Roadtrip');
      expect(tracks.length, 2);
      expect(tracks[0].artist, 'Artist A');
      expect(tracks[0].title, 'Song One');
      expect(tracks[0].durationMs, 215000);
      expect(tracks[0].directAudioUrl, 'https://example.com/song1.mp3');
      expect(tracks[1].title, 'Song Two');
    });

    test('parses Exportify-style CSV playlists', () {
      const csv = '''Track Name,Artist Name(s),Album Name,Duration (ms)
"Midnight City","M83","Hurry Up, We're Dreaming",243960
"Sunroof","Nicky Youre, dazy","Sunroof",163025
''';
      final tracks = TrackRadarService.instance.parseCsvOrTextPlaylist(csv, playlistName: 'Favorites');
      expect(tracks.length, 2);
      expect(tracks[0].title, 'Midnight City');
      expect(tracks[0].artist, 'M83');
      expect(tracks[0].album, "Hurry Up, We're Dreaming");
      expect(tracks[0].durationMs, 243960);
      expect(tracks[1].artist, 'Nicky Youre, dazy');
    });

    test('builds search links for open-audio, store, and streaming sources', () {
      final links = TrackRadarService.instance.buildSearchLinks(
        title: 'Moonlight Sonata',
        artist: 'Beethoven',
      );
      expect(links.length, greaterThanOrEqualTo(5));
      expect(links.any((l) => l.url.contains('archive.org')), isTrue);
      expect(links.any((l) => l.url.contains('bandcamp.com')), isTrue);
    });

    test('DetectedTrack round-trips SQLite map', () {
      final t = DetectedTrack(
        id: 'dt1',
        title: 'Test Track',
        artist: 'Test Artist',
        album: 'Test Album',
        durationMs: 120000,
        sourceApp: 'Spotify',
        playlistName: 'Chill',
        detectedAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      final restored = DetectedTrack.fromMap(t.toMap());
      expect(restored.title, 'Test Track');
      expect(restored.sourceApp, 'Spotify');
      expect(restored.playlistName, 'Chill');
      expect(restored.durationMs, 120000);
    });
  });

  group('CustomSource & PlayHistoryEntry', () {
    test('resolves {query} templates and round-trips JSON list', () {
      const src = CustomSource(
        id: 'c1',
        name: 'My Site',
        urlTemplate: 'https://example.com/search?q={query}',
      );
      expect(src.resolveUrl('A R Rahman - Roja'), 'https://example.com/search?q=A+R+Rahman+-+Roja');

      final encoded = CustomSource.encodeList([src]);
      final decoded = CustomSource.decodeList(encoded);
      expect(decoded.length, 1);
      expect(decoded.first.name, 'My Site');
      expect(decoded.first.urlTemplate, src.urlTemplate);
    });

    test('PlayHistoryEntry round-trips SQLite map', () {
      final entry = PlayHistoryEntry(
        id: 5,
        songId: 's1',
        title: 'Midnight Drift',
        artist: 'Cadence',
        album: 'Study',
        playedAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      final restored = PlayHistoryEntry.fromMap(entry.toMap());
      expect(restored.songId, 's1');
      expect(restored.title, 'Midnight Drift');
      expect(restored.artist, 'Cadence');
    });
  });
}
