import 'dart:io';

import 'package:flutter/services.dart';

class DeviceSaveResult {
  const DeviceSaveResult({
    required this.uri,
    required this.displayPath,
    required this.sizeBytes,
  });

  final String uri;
  final String displayPath;
  final int sizeBytes;
}

class DeviceStorageService {
  DeviceStorageService._();
  static final DeviceStorageService instance = DeviceStorageService._();

  static const MethodChannel _channel = MethodChannel('com.cadence.music/storage');

  Future<int> getAndroidSdkInt() async {
    if (!Platform.isAndroid) return 0;
    try {
      return await _channel.invokeMethod<int>('getAndroidSdkInt') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<DeviceSaveResult> saveToDeviceMusic({
    required String sourcePath,
    required String fileName,
    required String mimeType,
    required String title,
    required String artist,
    required String album,
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Device Music MediaStore saving is only available on Android.');
    }

    final result = await _channel.invokeMapMethod<String, dynamic>(
      'saveToDeviceMusic',
      {
        'sourcePath': sourcePath,
        'fileName': fileName,
        'mimeType': mimeType,
        'title': title,
        'artist': artist,
        'album': album,
      },
    );

    if (result == null || result['uri'] == null) {
      throw Exception('Failed to save file to device Music folder.');
    }

    return DeviceSaveResult(
      uri: result['uri'] as String,
      displayPath: (result['displayPath'] as String?) ?? 'Music/Cadence/$fileName',
      sizeBytes: (result['sizeBytes'] as int?) ?? File(sourcePath).lengthSync(),
    );
  }

  Future<bool> deleteFromDeviceMusic(String uri) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('deleteFromDeviceMusic', {'uri': uri}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deviceFileExists(String uri) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('deviceFileExists', {'uri': uri}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<int> copyDeviceUriToApp(String uri, String destPath) async {
    if (!Platform.isAndroid) return 0;
    final len = await _channel.invokeMethod<int>('copyDeviceUriToApp', {
      'uri': uri,
      'destPath': destPath,
    });
    return len ?? 0;
  }
}
