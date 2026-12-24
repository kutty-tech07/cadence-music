import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../models/detected_track.dart';
import '../models/song.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../services/audio_player_service.dart';
import '../utils/formatters.dart';
import '../utils/lrc_parser.dart';
import '../widgets/cover_art.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/queue_sheet.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/song_editor_sheet.dart';
import '../widgets/track_search_sheet.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  bool _showLyrics = false;
  double? _dragValueMs;
  final _lyricScrollCtrl = ScrollController();
  int _lastActiveLyricIdx = -1;

  static const _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  void dispose() {
    _lyricScrollCtrl.dispose();
    super.dispose();
  }

  void _cycleSpeed(AudioPlayerService audio) {
    final idx = _speeds.indexWhere((s) => (s - audio.speed).abs() < 0.05);
    final next = _speeds[(idx + 1) % _speeds.length];
    audio.setSpeed(next);
  }

  void _scrollToLyric(int index) {
    if (!_showLyrics || !_lyricScrollCtrl.hasClients || index < 0) return;
    if (index == _lastActiveLyricIdx) return;
    _lastActiveLyricIdx = index;
    final target = (index * 44.0 - 96.0).clamp(
      0.0,
      _lyricScrollCtrl.position.maxScrollExtent,
    );
    _lyricScrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerService>();
    final lib = context.watch<LibraryProvider>();
    final cs = Theme.of(context).colorScheme;
    final song = audio.currentSong;

    if (song == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('No song selected')),
      );
    }

    // Grab latest song metadata from LibraryProvider (for live edits/favorites)
    final liveSong = lib.allSongs.where((s) => s.id == song.id).firstOrNull ?? song;

    final totalMs = (audio.duration.inMilliseconds > 0
            ? audio.duration.inMilliseconds
            : liveSong.durationMs)
        .toDouble();
    final curMs = (_dragValueMs ?? audio.position.inMilliseconds.toDouble())
        .clamp(0.0, totalMs > 0 ? totalMs : 1.0);

    final lyrics = LrcParser.parse(liveSong.lyrics);
    final activeLyricIdx = LrcParser.activeIndexAt(lyrics, audio.position);
    if (_showLyrics && activeLyricIdx >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLyric(activeLyricIdx));
    }

    final sleepActive = audio.sleepRemaining != null || audio.sleepAtEndOfTrack;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
          tooltip: 'Minimize',
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'NOW PLAYING',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: cs.onSurface.withValues(alpha: 0.58),
              ),
            ),
            Text(
              liveSong.storageBadge,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: liveSong.hasAppCopy && liveSong.hasDeviceCopy
                    ? cs.secondary
                    : cs.onSurface.withValues(alpha: 0.72),
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () => SongEditorSheet.show(context, liveSong),
            icon: const Icon(Icons.edit_outlined, size: 21),
            tooltip: 'Edit tags, art & lyrics',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
          child: Column(
            children: [
              // Artwork or Synced Lyrics Stage
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: _showLyrics
                      ? _LyricsView(
                          key: const ValueKey('lyrics'),
                          song: liveSong,
                          lines: lyrics,
                          activeIndex: activeLyricIdx,
                          scrollController: _lyricScrollCtrl,
                          onSeek: (ts) => audio.seek(ts),
                          onEditLyrics: () => SongEditorSheet.show(context, liveSong),
                        )
                      : Center(
                          key: const ValueKey('art'),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final size = (constraints.maxWidth * 0.86)
                                  .clamp(180.0, constraints.maxHeight.clamp(180.0, 320.0));
                              return Hero(
                                tag: 'cover_${liveSong.id}',
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.28),
                                        blurRadius: 28,
                                        offset: const Offset(0, 14),
                                      ),
                                    ],
                                  ),
                                  child: CoverArt(
                                    seed: liveSong.id,
                                    coverPath: liveSong.coverPath,
                                    size: size,
                                    borderRadius: 24,
                                    iconSize: size * 0.34,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 18),

              // Song Title + Artist + Favorite
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          liveSong.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${liveSong.artist} · ${liveSong.album}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: cs.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => lib.toggleFavorite(liveSong.id),
                    icon: Icon(
                      liveSong.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: liveSong.isFavorite ? cs.error : cs.onSurface.withValues(alpha: 0.7),
                      size: 26,
                    ),
                    tooltip: 'Favorite',
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Scrubber
              Slider(
                value: curMs,
                min: 0,
                max: totalMs > 0 ? totalMs : 1.0,
                onChanged: totalMs > 0 ? (v) => setState(() => _dragValueMs = v) : null,
                onChangeEnd: totalMs > 0
                    ? (v) {
                        setState(() => _dragValueMs = null);
                        audio.seek(Duration(milliseconds: v.round()));
                      }
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      Formatters.durationMs(curMs.round()),
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.62),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      Formatters.durationMs(totalMs.round()),
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurface.withValues(alpha: 0.62),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Transport Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: audio.toggleShuffle,
                    icon: Icon(
                      Icons.shuffle_rounded,
                      color: audio.shuffleEnabled
                          ? cs.primary
                          : cs.onSurface.withValues(alpha: 0.65),
                    ),
                    tooltip: 'Shuffle',
                  ),
                  IconButton(
                    onPressed: audio.skipPrevious,
                    icon: const Icon(Icons.skip_previous_rounded, size: 36),
                    tooltip: 'Previous',
                  ),
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: audio.togglePlayPause,
                      child: Icon(
                        audio.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 40,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: audio.skipNext,
                    icon: const Icon(Icons.skip_next_rounded, size: 36),
                    tooltip: 'Next',
                  ),
                  IconButton(
                    onPressed: audio.cycleLoopMode,
                    icon: Icon(
                      audio.loopMode == LoopMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      color: audio.loopMode == LoopMode.off
                          ? cs.onSurface.withValues(alpha: 0.65)
                          : cs.primary,
                    ),
                    tooltip: 'Repeat mode',
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Utility Action Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _UtilButton(
                    icon: Icons.lyrics_outlined,
                    label: 'Lyrics',
                    active: _showLyrics,
                    onTap: () => setState(() => _showLyrics = !_showLyrics),
                  ),
                  _UtilButton(
                    icon: Icons.graphic_eq_rounded,
                    label: 'EQ',
                    active: audio.eqEnabled || audio.loudnessEnabled,
                    onTap: () => EqualizerSheet.show(context),
                  ),
                  _UtilButton(
                    icon: Icons.speed_rounded,
                    label: '${audio.speed == audio.speed.roundToDouble() ? audio.speed.toStringAsFixed(1) : audio.speed}×',
                    active: (audio.speed - 1.0).abs() > 0.05,
                    onTap: () => _cycleSpeed(audio),
                  ),
                  _UtilButton(
                    icon: Icons.bedtime_outlined,
                    label: audio.sleepRemaining != null
                        ? Formatters.duration(audio.sleepRemaining!)
                        : 'Timer',
                    active: sleepActive,
                    onTap: () => SleepTimerSheet.show(context),
                  ),
                  _UtilButton(
                    icon: Icons.travel_explore_rounded,
                    label: 'Sites',
                    active: false,
                    onTap: () {
                      final track = DetectedTrack(
                        id: 'np_${liveSong.id}',
                        title: liveSong.title,
                        artist: liveSong.artist,
                        album: liveSong.album,
                        durationMs: liveSong.durationMs,
                        sourceApp: 'Cadence Player',
                        sourceUrl: liveSong.sourceUrl,
                        detectedAt: DateTime.now(),
                      );
                      TrackSearchSheet.show(
                        context,
                        track: track,
                        onUseInDownloads: (t, a, u) {
                          context.read<DownloadProvider>().setPrefill(title: t, artist: a, url: u);
                          Navigator.pop(context);
                        },
                      );
                    },
                  ),
                  _UtilButton(
                    icon: Icons.queue_music_rounded,
                    label: 'Queue',
                    active: false,
                    onTap: () => QueueSheet.show(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LyricsView extends StatelessWidget {
  const _LyricsView({
    super.key,
    required this.song,
    required this.lines,
    required this.activeIndex,
    required this.scrollController,
    required this.onSeek,
    required this.onEditLyrics,
  });

  final Song song;
  final List<LyricLine> lines;
  final int activeIndex;
  final ScrollController scrollController;
  final void Function(Duration) onSeek;
  final VoidCallback onEditLyrics;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lyrics_outlined, size: 42, color: cs.onSurface.withValues(alpha: 0.4)),
            const SizedBox(height: 12),
            Text(
              'No lyrics added for this song yet.',
              style: TextStyle(color: cs.onSurface.withValues(alpha: 0.65)),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onEditLyrics,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Add or Import .lrc'),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outline),
      ),
      child: ListView.builder(
        controller: scrollController,
        itemCount: lines.length,
        itemBuilder: (context, idx) {
          final line = lines[idx];
          final isCurrent = idx == activeIndex;
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: line.timestamp != null ? () => onSeek(line.timestamp!) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
              child: Text(
                line.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: isCurrent ? 18 : 15,
                  fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
                  color: isCurrent
                      ? cs.primary
                      : cs.onSurface.withValues(alpha: activeIndex >= 0 ? 0.52 : 0.85),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _UtilButton extends StatelessWidget {
  const _UtilButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = active ? cs.primary : cs.onSurface.withValues(alpha: 0.72);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
