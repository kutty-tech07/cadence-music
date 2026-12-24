class Formatters {
  static String duration(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static String durationMs(int ms) => duration(Duration(milliseconds: ms));

  static String bytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static String sanitizeFileName(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\r\n\t]+'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'track';
    return cleaned.length > 96 ? cleaned.substring(0, 96).trim() : cleaned;
  }

  static String guessExtensionFromUrlOrMime(String url, String? mime) {
    final m = (mime ?? '').toLowerCase();
    if (m.contains('flac')) return 'flac';
    if (m.contains('wav') || m.contains('x-wav')) return 'wav';
    if (m.contains('ogg') || m.contains('opus')) return 'ogg';
    if (m.contains('mp4') || m.contains('m4a') || m.contains('aac')) return 'm4a';
    if (m.contains('mpeg') || m.contains('mp3')) return 'mp3';

    final uri = Uri.tryParse(url);
    final path = (uri?.path ?? url).toLowerCase();
    for (final ext in ['mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus', 'webm']) {
      if (path.endsWith('.$ext')) return ext;
    }
    return 'mp3';
  }

  static String mimeFromExtension(String ext) {
    switch (ext.toLowerCase().replaceAll('.', '')) {
      case 'flac':
        return 'audio/flac';
      case 'wav':
        return 'audio/wav';
      case 'ogg':
      case 'opus':
        return 'audio/ogg';
      case 'm4a':
        return 'audio/mp4';
      case 'aac':
        return 'audio/aac';
      case 'webm':
        return 'audio/webm';
      default:
        return 'audio/mpeg';
    }
  }

  static ({String artist, String title}) parseTrackName(String raw) {
    final noExt = raw
        .replaceAll(RegExp(r'\.(mp3|m4a|wav|flac|ogg|opus|aac|webm)$', caseSensitive: false), '')
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (noExt.contains(' - ')) {
      final parts = noExt.split(' - ');
      final artist = parts.first.trim();
      final title = parts.sublist(1).join(' - ').trim();
      if (artist.isNotEmpty && title.isNotEmpty) {
        return (artist: artist, title: title);
      }
    }
    return (artist: 'Unknown Artist', title: noExt.isEmpty ? 'Untitled Track' : noExt);
  }

  static int parseItunesDurationMs(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 0;
    final trimmed = raw.trim();
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      return int.tryParse(trimmed)! * 1000;
    }
    final parts = trimmed.split(':').map((e) => int.tryParse(e) ?? 0).toList();
    if (parts.length == 3) {
      return ((parts[0] * 3600) + (parts[1] * 60) + parts[2]) * 1000;
    }
    if (parts.length == 2) {
      return ((parts[0] * 60) + parts[1]) * 1000;
    }
    return 0;
  }
}
