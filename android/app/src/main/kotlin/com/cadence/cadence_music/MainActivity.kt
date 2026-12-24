package com.cadence.cadence_music

import android.content.ContentValues
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

class MainActivity : AudioServiceActivity() {
    private val storageChannelName = "com.cadence.music/storage"
    private val radarChannelName = "com.cadence.music/radar"
    private val nowPlayingEventsName = "com.cadence.music/now_playing_events"
    private val sharedTextEventsName = "com.cadence.music/shared_text_events"

    private var pendingSharedText: String? = null
    private var sharedTextSink: EventChannel.EventSink? = null
    private var nowPlayingSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractSharedText(intent, emitLive = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractSharedText(intent, emitLive = true)
    }

    private fun extractSharedText(intent: Intent?, emitLive: Boolean) {
        if (intent?.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val shared = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            if (!shared.isNullOrEmpty()) {
                if (emitLive && sharedTextSink != null) {
                    sharedTextSink?.success(shared)
                } else {
                    pendingSharedText = shared
                }
            }
        }
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        return enabled.split(":").any { it.contains(packageName) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // Storage bridge (MediaStore dual-storage)
        MethodChannel(messenger, storageChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAndroidSdkInt" -> result.success(Build.VERSION.SDK_INT)

                    "saveToDeviceMusic" -> {
                        val sourcePath = call.argument<String>("sourcePath")
                        val fileName = call.argument<String>("fileName")
                        val mimeType = call.argument<String>("mimeType") ?: "audio/mpeg"
                        val title = call.argument<String>("title") ?: fileName?.substringBeforeLast('.')
                        val artist = call.argument<String>("artist") ?: "Unknown Artist"
                        val album = call.argument<String>("album") ?: "Cadence Downloads"

                        if (sourcePath.isNullOrBlank() || fileName.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "sourcePath and fileName are required", null)
                            return@setMethodCallHandler
                        }

                        Thread {
                            try {
                                val src = File(sourcePath)
                                if (!src.exists()) {
                                    runOnUiThread {
                                        result.error("FILE_NOT_FOUND", "Source file does not exist", null)
                                    }
                                    return@Thread
                                }

                                val saved = saveAudioToDeviceMusic(
                                    src = src,
                                    fileName = fileName,
                                    mimeType = mimeType,
                                    title = title ?: fileName,
                                    artist = artist,
                                    album = album
                                )
                                runOnUiThread { result.success(saved) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("SAVE_FAILED", e.message ?: "Failed to save to device storage", null)
                                }
                            }
                        }.start()
                    }

                    "deleteFromDeviceMusic" -> {
                        val uriString = call.argument<String>("uri")
                        if (uriString.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            result.success(deleteAudioFromDevice(uriString))
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "deviceFileExists" -> {
                        val uriString = call.argument<String>("uri")
                        if (uriString.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(checkDeviceFileExists(uriString))
                    }

                    "copyDeviceUriToApp" -> {
                        val uriString = call.argument<String>("uri")
                        val destPath = call.argument<String>("destPath")
                        if (uriString.isNullOrBlank() || destPath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "uri and destPath are required", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val dest = File(destPath)
                                dest.parentFile?.mkdirs()
                                if (uriString.startsWith("content://")) {
                                    contentResolver.openInputStream(Uri.parse(uriString))?.use { input ->
                                        FileOutputStream(dest).use { output ->
                                            input.copyTo(output)
                                        }
                                    } ?: throw IllegalStateException("Unable to open content URI")
                                } else {
                                    FileInputStream(File(uriString)).use { input ->
                                        FileOutputStream(dest).use { output ->
                                            input.copyTo(output)
                                        }
                                    }
                                }
                                runOnUiThread { result.success(dest.length()) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("COPY_FAILED", e.message ?: "Copy failed", null)
                                }
                            }
                        }.start()
                    }

                    else -> result.notImplemented()
                }
            }

        // Track Radar bridge (NotificationListener, Share Intent, external URL viewer)
        MethodChannel(messenger, radarChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationListenerEnabled" -> result.success(isNotificationListenerEnabled())

                    "openNotificationListenerSettings" -> {
                        try {
                            val i = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(i)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "getCurrentExternalTrack" -> {
                        MediaSessionListenerService.triggerRefresh()
                        result.success(MediaSessionListenerService.latestTrack)
                    }

                    "getInitialSharedText" -> {
                        val value = pendingSharedText
                        pendingSharedText = null
                        result.success(value)
                    }

                    "openExternalUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank() || (!url.startsWith("https://") && !url.startsWith("http://"))) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(viewIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(messenger, nowPlayingEventsName).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    nowPlayingSink = events
                    MediaSessionListenerService.onTrackDetected = { map ->
                        runOnUiThread { nowPlayingSink?.success(map) }
                    }
                    MediaSessionListenerService.latestTrack?.let { events?.success(it) }
                    MediaSessionListenerService.triggerRefresh()
                }

                override fun onCancel(arguments: Any?) {
                    nowPlayingSink = null
                    MediaSessionListenerService.onTrackDetected = null
                }
            }
        )

        EventChannel(messenger, sharedTextEventsName).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sharedTextSink = events
                    pendingSharedText?.let {
                        events?.success(it)
                        pendingSharedText = null
                    }
                }

                override fun onCancel(arguments: Any?) {
                    sharedTextSink = null
                }
            }
        )
    }

    private fun saveAudioToDeviceMusic(
        src: File,
        fileName: String,
        mimeType: String,
        title: String,
        artist: String,
        album: String
    ): Map<String, Any> {
        val safeName = fileName.replace(Regex("[\\\\/:*?\"<>|]"), "_").trim().ifEmpty { "track.mp3" }
        val relPath = "${Environment.DIRECTORY_MUSIC}/Cadence"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, safeName)
                put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
                put(MediaStore.Audio.Media.TITLE, title)
                put(MediaStore.Audio.Media.ARTIST, artist)
                put(MediaStore.Audio.Media.ALBUM, album)
                put(MediaStore.Audio.Media.IS_MUSIC, 1)
                put(MediaStore.Audio.Media.RELATIVE_PATH, relPath)
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }

            val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val uri = contentResolver.insert(collection, values)
                ?: throw IllegalStateException("MediaStore failed to allocate URI")

            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(src).use { input ->
                        input.copyTo(out)
                    }
                } ?: throw IllegalStateException("Unable to open MediaStore output stream")

                val done = ContentValues().apply {
                    put(MediaStore.Audio.Media.IS_PENDING, 0)
                }
                contentResolver.update(uri, done, null, null)

                return mapOf(
                    "uri" to uri.toString(),
                    "displayPath" to "$relPath/$safeName",
                    "sizeBytes" to src.length()
                )
            } catch (e: Exception) {
                try {
                    contentResolver.delete(uri, null, null)
                } catch (_: Exception) {
                }
                throw e
            }
        } else {
            val musicDir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
                "Cadence"
            )
            if (!musicDir.exists()) musicDir.mkdirs()

            var dest = File(musicDir, safeName)
            var counter = 1
            val base = safeName.substringBeforeLast('.')
            val ext = if (safeName.contains('.')) ".${safeName.substringAfterLast('.')}" else ""
            while (dest.exists()) {
                dest = File(musicDir, "$base ($counter)$ext")
                counter++
            }

            FileInputStream(src).use { input ->
                FileOutputStream(dest).use { out ->
                    input.copyTo(out)
                }
            }

            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(dest.absolutePath),
                arrayOf(mimeType),
                null
            )

            return mapOf(
                "uri" to dest.absolutePath,
                "displayPath" to "$relPath/${dest.name}",
                "sizeBytes" to dest.length()
            )
        }
    }

    private fun deleteAudioFromDevice(uriString: String): Boolean {
        return if (uriString.startsWith("content://")) {
            val rows = contentResolver.delete(Uri.parse(uriString), null, null)
            rows > 0
        } else {
            val file = File(uriString)
            if (file.exists()) file.delete() else false
        }
    }

    private fun checkDeviceFileExists(uriString: String): Boolean {
        return try {
            if (uriString.startsWith("content://")) {
                contentResolver.openAssetFileDescriptor(Uri.parse(uriString), "r")?.use { true } ?: false
            } else {
                File(uriString).exists()
            }
        } catch (_: Exception) {
            false
        }
    }
}
