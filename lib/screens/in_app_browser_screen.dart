import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/download_provider.dart';
import '../services/track_radar_service.dart';
import '../utils/formatters.dart';

class InAppBrowserScreen extends StatefulWidget {
  const InAppBrowserScreen({
    super.key,
    required this.initialUrl,
    this.initialTitle,
    this.onCaptureLink,
  });

  final String initialUrl;
  final String? initialTitle;
  final void Function(String url)? onCaptureLink;

  static Future<void> open(
    BuildContext context, {
    required String url,
    String? title,
    void Function(String url)? onCaptureLink,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InAppBrowserScreen(
          initialUrl: url,
          initialTitle: title,
          onCaptureLink: onCaptureLink,
        ),
      ),
    );
  }

  @override
  State<InAppBrowserScreen> createState() => _InAppBrowserScreenState();
}

class _InAppBrowserScreenState extends State<InAppBrowserScreen> {
  MethodChannel? _webChannel;
  late final TextEditingController _urlCtrl;

  String _currentUrl = '';
  String _pageTitle = '';
  int _progress = 0;
  bool _canGoBack = false;
  bool _canGoForward = false;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.initialUrl;
    _pageTitle = widget.initialTitle ?? '';
    _urlCtrl = TextEditingController(text: widget.initialUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _webChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _onPlatformViewCreated(int viewId) {
    final ch = MethodChannel('com.cadence.music/webview_$viewId');
    _webChannel = ch;
    ch.setMethodCallHandler((call) async {
      if (!mounted) return;
      final args = (call.arguments is Map) ? Map<String, dynamic>.from(call.arguments as Map) : const <String, dynamic>{};

      switch (call.method) {
        case 'onProgress':
          setState(() => _progress = (args['progress'] as num?)?.toInt() ?? 0);
          break;
        case 'onTitleChanged':
          setState(() {
            final t = (args['title'] as String?) ?? '';
            if (t.isNotEmpty) _pageTitle = t;
          });
          break;
        case 'onPageStarted':
        case 'onPageFinished':
          final url = (args['url'] as String?) ?? _currentUrl;
          setState(() {
            _currentUrl = url;
            _urlCtrl.text = url;
            final t = (args['title'] as String?) ?? '';
            if (t.isNotEmpty) _pageTitle = t;
            _canGoBack = (args['canGoBack'] as bool?) ?? _canGoBack;
            _canGoForward = (args['canGoForward'] as bool?) ?? _canGoForward;
            if (call.method == 'onPageFinished') _progress = 100;
          });
          break;
        case 'onDownloadDetected':
          final dlUrl = (args['url'] as String?) ?? '';
          if (dlUrl.isNotEmpty) {
            _handleDirectDownload(dlUrl);
          }
          break;
      }
    });
  }

  void _handleDirectDownload(String url) {
    final uri = Uri.tryParse(url);
    final rawName = (uri != null && uri.pathSegments.isNotEmpty)
        ? Uri.decodeComponent(uri.pathSegments.last)
        : 'Audio Track';
    final parsed = Formatters.parseTrackName(rawName);
    final dl = context.read<DownloadProvider>();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download Audio File?'),
        content: Text(
          'Cadence caught a downloadable link:\n\n${parsed.title}\n\nSave to ${dl.defaultStorageMode.label}?',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              dl.enqueueDirectDownload(
                url: url,
                title: parsed.title,
                artist: parsed.artist,
                album: 'Browser Downloads',
                storageMode: dl.defaultStorageMode,
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Downloading "${parsed.title}" → ${dl.defaultStorageMode.label}')),
              );
            },
            child: const Text('Download'),
          ),
        ],
      ),
    );
  }

  void _submitAddress(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return;
    FocusScope.of(context).unfocus();
    String target;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      target = trimmed;
    } else if (trimmed.contains('.') && !trimmed.contains(' ')) {
      target = 'https://$trimmed';
    } else {
      target = 'https://www.google.com/search?q=${Uri.encodeQueryComponent(trimmed)}';
    }
    _webChannel?.invokeMethod<bool>('loadUrl', {'url': target});
  }

  bool get _isCapturableUrl {
    final lower = _currentUrl.toLowerCase();
    return lower.contains('open.spotify.com/') ||
        lower.contains('deezer.com/') ||
        lower.contains('youtube.com/watch') ||
        lower.contains('music.youtube.com/watch') ||
        lower.contains('youtu.be/') ||
        lower.contains('soundcloud.com/') ||
        lower.endsWith('.m3u') ||
        lower.endsWith('.m3u8');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hostLabel = Uri.tryParse(_currentUrl)?.host ?? '';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close browser',
        ),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextField(
            controller: _urlCtrl,
            textInputAction: TextInputAction.go,
            keyboardType: TextInputType.url,
            onSubmitted: _submitAddress,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              hintText: 'Search or enter URL',
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                onPressed: () => _submitAddress(_urlCtrl.text),
              ),
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: _progress > 0 && _progress < 100
              ? LinearProgressIndicator(value: _progress / 100, minHeight: 3)
              : const SizedBox(height: 3),
        ),
      ),
      body: Column(
        children: [
          if (widget.onCaptureLink != null && _isCapturableUrl)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: cs.primary.withValues(alpha: 0.14),
              child: Row(
                children: [
                  Icon(Icons.radar_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _pageTitle.isNotEmpty ? _pageTitle : 'Track/playlist detected on $hostLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () {
                      final url = _currentUrl;
                      Navigator.pop(context);
                      widget.onCaptureLink!(url);
                    },
                    child: const Text('Fetch in Radar'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Platform.isAndroid
                ? PlatformViewLink(
                    viewType: 'com.cadence.music/webview',
                    surfaceFactory: (context, controller) {
                      return AndroidViewSurface(
                        controller: controller as AndroidViewController,
                        gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
                        hitTestBehavior: PlatformViewHitTestBehavior.opaque,
                      );
                    },
                    onCreatePlatformView: (params) {
                      return PlatformViewsService.initSurfaceAndroidView(
                        id: params.id,
                        viewType: 'com.cadence.music/webview',
                        layoutDirection: TextDirection.ltr,
                        creationParams: {'initialUrl': widget.initialUrl},
                        creationParamsCodec: const StandardMessageCodec(),
                        onFocus: () => params.onFocusChanged(true),
                      )
                        ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
                        ..addOnPlatformViewCreatedListener(_onPlatformViewCreated)
                        ..create();
                    },
                  )
                : const Center(
                    child: Text('Built-in browser is available on Android.'),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border(top: BorderSide(color: cs.outline)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                onPressed: _canGoBack ? () => _webChannel?.invokeMethod<bool>('goBack') : null,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
                tooltip: 'Back',
              ),
              IconButton(
                onPressed: _canGoForward ? () => _webChannel?.invokeMethod<bool>('goForward') : null,
                icon: const Icon(Icons.arrow_forward_ios_rounded, size: 19),
                tooltip: 'Forward',
              ),
              IconButton(
                onPressed: () => _webChannel?.invokeMethod<bool>('reload'),
                icon: const Icon(Icons.refresh_rounded, size: 21),
                tooltip: 'Reload',
              ),
              IconButton(
                onPressed: () => _webChannel?.invokeMethod<bool>(
                  'loadUrl',
                  {'url': 'https://open.spotify.com'},
                ),
                icon: const Icon(Icons.library_music_outlined, size: 20),
                tooltip: 'Spotify Web',
              ),
              IconButton(
                onPressed: () => _webChannel?.invokeMethod<bool>(
                  'loadUrl',
                  {'url': 'https://archive.org/details/audio'},
                ),
                icon: const Icon(Icons.public_rounded, size: 20),
                tooltip: 'Internet Archive',
              ),
              IconButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _currentUrl));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied page URL')),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 19),
                tooltip: 'Copy URL',
              ),
              IconButton(
                onPressed: () => TrackRadarService.instance.openExternalUrl(_currentUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 19),
                tooltip: 'Open in external browser',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
