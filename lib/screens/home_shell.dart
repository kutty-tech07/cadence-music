import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../providers/download_provider.dart';
import '../providers/radar_provider.dart';
import '../services/track_radar_service.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_search_sheet.dart';
import 'downloads_screen.dart';
import 'library_screen.dart';
import 'playlists_screen.dart';
import 'radar_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  StreamSubscription<String>? _shareSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestNotificationPermission();
      _initShareHandling();
    });
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  Future<void> _requestNotificationPermission() async {
    if (!Platform.isAndroid) return;
    try {
      final status = await Permission.notification.status;
      if (status.isDenied) {
        await Permission.notification.request();
      }
    } catch (_) {}
  }

  Future<void> _initShareHandling() async {
    final initial = await TrackRadarService.instance.getInitialSharedText();
    if (initial != null && initial.trim().isNotEmpty && mounted) {
      _handleSharedText(initial.trim());
    }
    _shareSub = TrackRadarService.instance.sharedTextStream.listen((text) {
      if (mounted) _handleSharedText(text);
    });
  }

  Future<void> _handleSharedText(String raw) async {
    final urlMatch = RegExp(r'https?://[^\s]+').firstMatch(raw);
    final url = urlMatch?.group(0);

    if (url != null) {
      final lower = url.toLowerCase();
      final isDirectOrRss =
          RegExp(r'\.(mp3|m4a|wav|flac|ogg|opus|aac|webm|rss|xml)(\?|$)').hasMatch(lower);
      if (isDirectOrRss) {
        context.read<DownloadProvider>().setPrefill(title: '', artist: '', url: url);
        setState(() => _index = 1);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link ready in Downloads — tap Fetch & Download')),
        );
        return;
      }

      setState(() => _index = 2);
      final res = await context.read<RadarProvider>().fetchLinkOrQuery(url);
      if (res != null && res.tracks.isNotEmpty && mounted) {
        if (res.tracks.length == 1) {
          TrackSearchSheet.show(
            context,
            track: res.tracks.first,
            onUseInDownloads: _openDownloadsWithPrefill,
            onCaptureFromBrowser: (u) => _handleSharedText(u),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Fetched ${res.tracks.length} tracks from ${res.sourceName}')),
          );
        }
      }
      return;
    }

    setState(() => _index = 2);
    final res = await context.read<RadarProvider>().fetchLinkOrQuery(raw);
    if (res != null && res.tracks.isNotEmpty && mounted) {
      TrackSearchSheet.show(
        context,
        track: res.tracks.first,
        onUseInDownloads: _openDownloadsWithPrefill,
        onCaptureFromBrowser: (u) => _handleSharedText(u),
      );
    }
  }

  void _openDownloadsWithPrefill(String title, String artist, String? url) {
    context.read<DownloadProvider>().setPrefill(title: title, artist: artist, url: url);
    setState(() => _index = 1);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      LibraryScreen(onOpenDownloads: () => setState(() => _index = 1)),
      const DownloadsScreen(),
      RadarScreen(onUseInDownloads: _openDownloadsWithPrefill),
      const PlaylistsScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: pages,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (idx) => setState(() => _index = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.download_outlined),
                selectedIcon: Icon(Icons.download_rounded),
                label: 'Downloads',
              ),
              NavigationDestination(
                icon: Icon(Icons.travel_explore_outlined),
                selectedIcon: Icon(Icons.travel_explore_rounded),
                label: 'Radar',
              ),
              NavigationDestination(
                icon: Icon(Icons.queue_music_outlined),
                selectedIcon: Icon(Icons.queue_music_rounded),
                label: 'Playlists',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
