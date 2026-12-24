import '../models/song.dart';

class LrcParser {
  static final RegExp _timeTag = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');

  static bool hasSyncedTimestamps(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    return _timeTag.hasMatch(raw);
  }

  static List<LyricLine> parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];

    final synced = <LyricLine>[];
    final plain = <LyricLine>[];

    for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final matches = _timeTag.allMatches(line).toList();
      if (matches.isNotEmpty) {
        final text = line.replaceAll(_timeTag, '').trim();
        for (final m in matches) {
          final min = int.tryParse(m.group(1) ?? '0') ?? 0;
          final sec = int.tryParse(m.group(2) ?? '0') ?? 0;
          final fracRaw = m.group(3) ?? '0';
          final fracMs = fracRaw.length == 1
              ? (int.tryParse(fracRaw) ?? 0) * 100
              : fracRaw.length == 2
                  ? (int.tryParse(fracRaw) ?? 0) * 10
                  : (int.tryParse(fracRaw.substring(0, 3)) ?? 0);
          synced.add(
            LyricLine(
              timestamp: Duration(minutes: min, seconds: sec, milliseconds: fracMs),
              text: text.isEmpty ? '♪' : text,
            ),
          );
        }
      } else {
        // Ignore standard LRC metadata headers like [ar:...], [ti:...], [al:...]
        if (RegExp(r'^\[(ar|ti|al|by|offset|length|re|ve):.*\]$', caseSensitive: false)
            .hasMatch(line)) {
          continue;
        }
        plain.add(LyricLine(timestamp: null, text: line));
      }
    }

    if (synced.isNotEmpty) {
      synced.sort((a, b) => a.timestamp!.compareTo(b.timestamp!));
      return synced;
    }
    return plain;
  }

  static int activeIndexAt(List<LyricLine> lines, Duration position) {
    if (lines.isEmpty || lines.first.timestamp == null) return -1;
    var active = -1;
    for (var i = 0; i < lines.length; i++) {
      final ts = lines[i].timestamp;
      if (ts != null && position >= ts) {
        active = i;
      } else if (ts != null && position < ts) {
        break;
      }
    }
    return active;
  }
}
