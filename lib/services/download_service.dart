import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';

import '../models/song.dart';
import '../utils/formatters.dart';
import 'device_storage_service.dart';

class DownloadCanceledException implements Exception {
  @override
  String toString() => 'Download canceled';
}

class DownloadService {
  DownloadService._();
  static final DownloadService instance = DownloadService._();

  static const _uuid = Uuid();
  static const _userAgent = 'CadenceMusic/1.0 (Android; DirectAudioDownloader)';

  Future<Directory> getSongsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'songs'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> getCoversDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'covers'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<bool> ensureDeviceWritePermission() async {
    if (!Platform.isAndroid) return false;
    final sdk = await DeviceStorageService.instance.getAndroidSdkInt();
    // Android 10 (API 29) and newer use Scoped Storage MediaStore (no write permission needed)
    if (sdk >= 29) return true;
    final status = await Permission.storage.request();
    return status.isGranted;
  }

  /// Checks whether a URL likely points to an RSS/Atom podcast feed or direct audio file.
  Future<({bool isFeed, List<RssEpisode> episodes, String? feedTitle})> probeUrl(
    String rawUrl,
  ) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('Please enter a valid http:// or https:// URL.');
    }

    final lowerPath = uri.path.toLowerCase();
    final looksAudio = RegExp(r'\.(mp3|m4a|wav|flac|ogg|opus|aac|webm)$').hasMatch(lowerPath);
    if (looksAudio) {
      return (isFeed: false, episodes: const <RssEpisode>[], feedTitle: null);
    }

    // Fetch headers / snippet to detect RSS XML vs direct audio
    final client = http.Client();
    try {
      final req = http.Request('GET', uri)..headers['User-Agent'] = _userAgent;
      final resp = await client.send(req).timeout(const Duration(seconds: 20));
      if (resp.statusCode >= 400) {
        throw HttpException('Server returned HTTP ${resp.statusCode}.');
      }
      final ct = (resp.headers['content-type'] ?? '').toLowerCase();
      if (ct.startsWith('audio/') || ct.contains('octet-stream')) {
        return (isFeed: false, episodes: const <RssEpisode>[], feedTitle: null);
      }

      if (ct.contains('xml') || ct.contains('rss') || ct.contains('atom') || lowerPath.endsWith('.xml') || lowerPath.endsWith('.rss')) {
        final body = await resp.stream.bytesToString();
        final parsed = parseRssFeed(body);
        return (isFeed: true, episodes: parsed.episodes, feedTitle: parsed.title);
      }

      // Inspect leading bytes in case server sent text/plain or generic type
      final bytes = <int>[];
      await for (final chunk in resp.stream) {
        bytes.addAll(chunk);
        if (bytes.length > 250000) break;
      }
      final snippet = String.fromCharCodes(bytes.take(512)).trimLeft().toLowerCase();
      if (snippet.startsWith('<?xml') || snippet.contains('<rss') || snippet.contains('<feed')) {
        final body = String.fromCharCodes(bytes);
        final parsed = parseRssFeed(body);
        return (isFeed: true, episodes: parsed.episodes, feedTitle: parsed.title);
      }

      if (ct.contains('text/html')) {
        throw const FormatException(
          'This link points to a web page, not an audio file or RSS feed. Paste a direct audio URL (.mp3, .m4a, .wav, .ogg, .flac) or podcast RSS link.',
        );
      }
      return (isFeed: false, episodes: const <RssEpisode>[], feedTitle: null);
    } finally {
      client.close();
    }
  }

  ({String? title, List<RssEpisode> episodes}) parseRssFeed(String xmlText) {
    final doc = XmlDocument.parse(xmlText);
    final channel = doc.findAllElements('channel').firstOrNull;
    final feedTitle = channel?.getElement('title')?.innerText.trim();
    final channelAuthor = channel
            ?.findElements('itunes:author')
            .firstOrNull
            ?.innerText
            .trim() ??
        channel?.getElement('author')?.innerText.trim() ??
        feedTitle ??
        'Podcast';
    final channelImage = channel
            ?.findElements('itunes:image')
            .firstOrNull
            ?.getAttribute('href') ??
        channel?.getElement('image')?.getElement('url')?.innerText.trim();

    final episodes = <RssEpisode>[];
    for (final item in doc.findAllElements('item')) {
      final enclosure = item.getElement('enclosure');
      final url = enclosure?.getAttribute('url')?.trim();
      if (url == null || url.isEmpty) continue;
      final mime = enclosure?.getAttribute('type')?.trim();
      if (mime != null && mime.isNotEmpty && !mime.toLowerCase().contains('audio') && !url.toLowerCase().contains('.mp3') && !url.toLowerCase().contains('.m4a')) {
        continue;
      }

      final title = item.getElement('title')?.innerText.trim() ?? 'Untitled Episode';
      final author = item.findElements('itunes:author').firstOrNull?.innerText.trim() ??
          channelAuthor;
      final durRaw = item.findElements('itunes:duration').firstOrNull?.innerText.trim();
      final epImage = item
              .findElements('itunes:image')
              .firstOrNull
              ?.getAttribute('href') ??
          channelImage;
      final pubDate = item.getElement('pubDate')?.innerText.trim();
      final desc = item.getElement('description')?.innerText.trim();

      episodes.add(
        RssEpisode(
          title: title,
          audioUrl: url,
          artist: author.isEmpty ? 'Podcast' : author,
          album: (feedTitle == null || feedTitle.isEmpty) ? 'RSS Feed' : feedTitle,
          durationMs: Formatters.parseItunesDurationMs(durRaw),
          imageUrl: epImage,
          mimeType: mime,
          publishedText: pubDate,
          description: desc?.replaceAll(RegExp(r'<[^>]+>'), '').trim(),
        ),
      );
    }

    // Also handle Atom <entry> with audio enclosure link
    if (episodes.isEmpty) {
      for (final entry in doc.findAllElements('entry')) {
        final links = entry.findElements('link');
        for (final link in links) {
          final rel = (link.getAttribute('rel') ?? '').toLowerCase();
          final type = (link.getAttribute('type') ?? '').toLowerCase();
          final href = link.getAttribute('href')?.trim();
          if (href != null && href.isNotEmpty && (rel == 'enclosure' || type.startsWith('audio/'))) {
            final title = entry.getElement('title')?.innerText.trim() ?? 'Untitled Audio';
            final author = entry.getElement('author')?.getElement('name')?.innerText.trim() ?? 'Audio Feed';
            episodes.add(
              RssEpisode(
                title: title,
                audioUrl: href,
                artist: author,
                album: feedTitle ?? 'Atom Feed',
                mimeType: type.isEmpty ? null : type,
              ),
            );
            break;
          }
        }
      }
    }

    if (episodes.isEmpty) {
      throw const FormatException('No downloadable audio episodes found in this feed.');
    }
    return (title: feedTitle, episodes: episodes);
  }

  /// Downloads a direct audio URL and stores it according to [task.storageMode].
  Future<Song> downloadTrack({
    required DownloadTask task,
    required bool Function() isCanceled,
    required void Function(int received, int total) onProgress,
    required void Function(DownloadStatus status) onStatus,
  }) async {
    final songId = _uuid.v4();
    final songsDir = await getSongsDir();
    final uri = Uri.parse(task.url.trim());

    onStatus(DownloadStatus.downloading);

    final client = http.Client();
    File? tempFile;
    try {
      final request = http.Request('GET', uri)..headers['User-Agent'] = _userAgent;
      final response = await client.send(request).timeout(const Duration(seconds: 30));

      if (response.statusCode >= 400) {
        throw HttpException('Download failed (HTTP ${response.statusCode}).');
      }

      final contentType = (response.headers['content-type'] ?? '').toLowerCase();
      if (contentType.contains('text/html')) {
        throw const FormatException(
          'Link returned an HTML web page instead of an audio file. Use a direct audio link.',
        );
      }

      final total = response.contentLength ?? 0;
      final disposition = response.headers['content-disposition'];
      String? headerFileName;
      if (disposition != null) {
        final match = RegExp(r'''filename\*?=(?:UTF-8'')?["']?([^"';]+)''', caseSensitive: false)
            .firstMatch(disposition);
        if (match != null) {
          headerFileName = Uri.decodeComponent(match.group(1)!.trim());
        }
      }

      final fallbackName = uri.pathSegments.isNotEmpty ? Uri.decodeComponent(uri.pathSegments.last) : task.title;
      final ext = Formatters.guessExtensionFromUrlOrMime(
        headerFileName ?? task.url,
        contentType.isEmpty ? null : contentType,
      );
      final mimeType = contentType.startsWith('audio/')
          ? contentType.split(';').first.trim()
          : Formatters.mimeFromExtension(ext);

      if (task.title.trim().isEmpty || task.title == 'Audio Track') {
        final parsed = Formatters.parseTrackName(headerFileName ?? fallbackName);
        task.title = parsed.title;
        if (task.artist == 'Unknown Artist' && parsed.artist != 'Unknown Artist') {
          task.artist = parsed.artist;
        }
      }

      tempFile = File(p.join(songsDir.path, '$songId.$ext.part'));
      final sink = tempFile.openWrite();
      var received = 0;

      try {
        await for (final chunk in response.stream) {
          if (isCanceled()) {
            await sink.close();
            if (await tempFile.exists()) await tempFile.delete();
            throw DownloadCanceledException();
          }
          sink.add(chunk);
          received += chunk.length;
          onProgress(received, total);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }

      if (received == 0) {
        if (await tempFile.exists()) await tempFile.delete();
        throw const FormatException('Downloaded file was empty (0 bytes).');
      }

      final finalAppPath = p.join(songsDir.path, '$songId.$ext');
      final appFile = await tempFile.rename(finalAppPath);
      tempFile = null;

      // Download cover art silently if provided
      String? coverPath;
      if (task.coverUrl != null && task.coverUrl!.trim().isNotEmpty) {
        coverPath = await downloadCoverArt(songId, task.coverUrl!.trim());
      }

      // Save to Android device Music/Cadence folder if requested
      String? deviceUri;
      String? deviceDisplayPath;
      if (task.storageMode == StorageMode.both || task.storageMode == StorageMode.deviceOnly) {
        onStatus(DownloadStatus.savingDevice);
        final permitted = await ensureDeviceWritePermission();
        if (permitted) {
          final safeBase = Formatters.sanitizeFileName(
            task.artist != 'Unknown Artist' ? '${task.artist} - ${task.title}' : task.title,
          );
          final deviceRes = await DeviceStorageService.instance.saveToDeviceMusic(
            sourcePath: appFile.path,
            fileName: '$safeBase.$ext',
            mimeType: mimeType,
            title: task.title,
            artist: task.artist,
            album: task.album,
          );
          deviceUri = deviceRes.uri;
          deviceDisplayPath = deviceRes.displayPath;
        } else if (task.storageMode == StorageMode.deviceOnly) {
          throw Exception('Storage permission denied — cannot save to device Music folder.');
        }
      }

      String? storedAppPath = appFile.path;
      final sizeBytes = await appFile.length();
      if (task.storageMode == StorageMode.deviceOnly && deviceUri != null) {
        await appFile.delete();
        storedAppPath = null;
      }

      return Song(
        id: songId,
        title: task.title.trim().isEmpty ? 'Untitled Track' : task.title.trim(),
        artist: task.artist.trim().isEmpty ? 'Unknown Artist' : task.artist.trim(),
        album: task.album.trim().isEmpty ? 'Cadence Downloads' : task.album.trim(),
        durationMs: 0,
        sourceUrl: task.url.trim(),
        appFilePath: storedAppPath,
        deviceFileUri: deviceUri,
        deviceDisplayPath: deviceDisplayPath,
        coverPath: coverPath,
        storageMode: task.storageMode,
        fileSizeBytes: sizeBytes,
        mimeType: mimeType,
        dateAdded: DateTime.now(),
      );
    } catch (e) {
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<String?> downloadCoverArt(String songId, String coverUrl) async {
    try {
      final uri = Uri.tryParse(coverUrl);
      if (uri == null || !uri.hasScheme) return null;
      final resp = await http
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) return null;
      final dir = await getCoversDir();
      final ct = (resp.headers['content-type'] ?? '').toLowerCase();
      final ext = ct.contains('png') ? 'png' : 'jpg';
      final file = File(p.join(dir.path, '$songId.$ext'));
      await file.writeAsBytes(resp.bodyBytes);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<String> copyCustomCoverArt(String songId, String sourceFilePath) async {
    final dir = await getCoversDir();
    final ext = p.extension(sourceFilePath).replaceAll('.', '').toLowerCase();
    final safeExt = (ext == 'png' || ext == 'webp' || ext == 'jpeg') ? ext : 'jpg';
    final dest = File(p.join(dir.path, '${songId}_${DateTime.now().millisecondsSinceEpoch}.$safeExt'));
    await File(sourceFilePath).copy(dest.path);
    return dest.path;
  }

  /// Imports a local audio file into app storage and optionally mirrors it to Music/Cadence.
  Future<Song> importLocalFile({
    required String sourcePath,
    required String originalName,
    required StorageMode storageMode,
  }) async {
    final songId = _uuid.v4();
    final songsDir = await getSongsDir();
    final ext = Formatters.guessExtensionFromUrlOrMime(originalName, null);
    final mimeType = Formatters.mimeFromExtension(ext);
    final parsed = Formatters.parseTrackName(originalName);

    final src = File(sourcePath);
    final destApp = File(p.join(songsDir.path, '$songId.$ext'));
    await src.copy(destApp.path);
    final sizeBytes = await destApp.length();

    String? deviceUri;
    String? deviceDisplayPath;
    if (storageMode == StorageMode.both || storageMode == StorageMode.deviceOnly) {
      final ok = await ensureDeviceWritePermission();
      if (ok) {
        final safeBase = Formatters.sanitizeFileName(
          parsed.artist != 'Unknown Artist'
              ? '${parsed.artist} - ${parsed.title}'
              : parsed.title,
        );
        final res = await DeviceStorageService.instance.saveToDeviceMusic(
          sourcePath: destApp.path,
          fileName: '$safeBase.$ext',
          mimeType: mimeType,
          title: parsed.title,
          artist: parsed.artist,
          album: 'Imported Music',
        );
        deviceUri = res.uri;
        deviceDisplayPath = res.displayPath;
      }
    }

    String? appPath = destApp.path;
    if (storageMode == StorageMode.deviceOnly && deviceUri != null) {
      await destApp.delete();
      appPath = null;
    }

    return Song(
      id: songId,
      title: parsed.title,
      artist: parsed.artist,
      album: 'Imported Music',
      durationMs: 0,
      sourceUrl: null,
      appFilePath: appPath,
      deviceFileUri: deviceUri,
      deviceDisplayPath: deviceDisplayPath,
      storageMode: storageMode,
      fileSizeBytes: sizeBytes,
      mimeType: mimeType,
      dateAdded: DateTime.now(),
    );
  }
}
