import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import 'providers/download_provider.dart';
import 'providers/library_provider.dart';
import 'providers/radar_provider.dart';
import 'screens/home_shell.dart';
import 'services/audio_player_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.cadence.cadence_music.playback',
    androidNotificationChannelName: 'Cadence Music Playback',
    androidNotificationOngoing: true,
    androidShowNotificationBadge: false,
  );

  final libraryProvider = LibraryProvider();
  await libraryProvider.load();

  final radarProvider = RadarProvider();
  await radarProvider.init();

  final audioService = AudioPlayerService(
    onDurationLearned: libraryProvider.updateDurationIfNeeded,
    onSongStarted: libraryProvider.incrementPlayCount,
  );

  final downloadProvider = DownloadProvider(libraryProvider: libraryProvider);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<LibraryProvider>.value(value: libraryProvider),
        ChangeNotifierProvider<AudioPlayerService>.value(value: audioService),
        ChangeNotifierProvider<DownloadProvider>.value(value: downloadProvider),
        ChangeNotifierProvider<RadarProvider>.value(value: radarProvider),
      ],
      child: const CadenceApp(),
    ),
  );
}

class CadenceApp extends StatelessWidget {
  const CadenceApp({super.key});

  @override
  Widget build(BuildContext context) {
    final modeIdx = context.select<LibraryProvider, int>((l) => l.themeModeIndex);
    final themeMode = modeIdx == 0
        ? ThemeMode.system
        : (modeIdx == 1 ? ThemeMode.dark : ThemeMode.light);

    return MaterialApp(
      title: 'Cadence Music',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const HomeShell(),
    );
  }
}
