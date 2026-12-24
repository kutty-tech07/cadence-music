package com.cadence.cadence_music

import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class MediaSessionListenerService : NotificationListenerService() {

    private var sessionManager: MediaSessionManager? = null
    private var activeControllers: List<MediaController> = emptyList()
    private val mainHandler = Handler(Looper.getMainLooper())

    private val controllerCallback = object : MediaController.Callback() {
        override fun onMetadataChanged(metadata: MediaMetadata?) {
            refreshActiveMedia()
        }

        override fun onPlaybackStateChanged(state: android.media.session.PlaybackState?) {
            refreshActiveMedia()
        }
    }

    private val sessionsListener =
        MediaSessionManager.OnActiveSessionsChangedListener { controllers ->
            attachControllers(controllers.orEmpty())
            refreshActiveMedia()
        }

    override fun onListenerConnected() {
        super.onListenerConnected()
        instance = this
        try {
            sessionManager = getSystemService(Context.MEDIA_SESSION_SERVICE) as MediaSessionManager
            val component = ComponentName(this, MediaSessionListenerService::class.java)
            sessionManager?.addOnActiveSessionsChangedListener(sessionsListener, component)
            attachControllers(sessionManager?.getActiveSessions(component).orEmpty())
            refreshActiveMedia()
        } catch (_: SecurityException) {
            // Permission revoked mid-flight; ignore safely.
        }
    }

    override fun onListenerDisconnected() {
        detachControllers()
        try {
            sessionManager?.removeOnActiveSessionsChangedListener(sessionsListener)
        } catch (_: Exception) {
        }
        instance = null
        super.onListenerDisconnected()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        if (sbn == null || sbn.packageName == packageName) return
        // Debounce slightly so MediaSession metadata finishes updating.
        mainHandler.postDelayed({ refreshActiveMedia(fallbackSbn = sbn) }, 250)
    }

    private fun attachControllers(controllers: List<MediaController>) {
        detachControllers()
        activeControllers = controllers.filter { it.packageName != packageName }
        activeControllers.forEach { ctrl ->
            try {
                ctrl.registerCallback(controllerCallback, mainHandler)
            } catch (_: Exception) {
            }
        }
    }

    private fun detachControllers() {
        activeControllers.forEach { ctrl ->
            try {
                ctrl.unregisterCallback(controllerCallback)
            } catch (_: Exception) {
            }
        }
        activeControllers = emptyList()
    }

    fun refreshActiveMedia(fallbackSbn: StatusBarNotification? = null) {
        try {
            val component = ComponentName(this, MediaSessionListenerService::class.java)
            val controllers = sessionManager?.getActiveSessions(component)
                ?.filter { it.packageName != packageName }
                .orEmpty()

            // Prefer a controller that is actively playing; otherwise take the first with a title.
            val picked = controllers.firstOrNull { ctrl ->
                val st = ctrl.playbackState?.state
                st == android.media.session.PlaybackState.STATE_PLAYING &&
                    !ctrl.metadata?.getString(MediaMetadata.METADATA_KEY_TITLE).isNullOrBlank()
            } ?: controllers.firstOrNull { ctrl ->
                !ctrl.metadata?.getString(MediaMetadata.METADATA_KEY_TITLE).isNullOrBlank()
            }

            if (picked != null && picked.metadata != null) {
                val meta = picked.metadata!!
                val title = meta.getString(MediaMetadata.METADATA_KEY_TITLE)?.trim().orEmpty()
                if (title.isNotEmpty()) {
                    val artist = meta.getString(MediaMetadata.METADATA_KEY_ARTIST)?.trim()
                        ?: meta.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST)?.trim()
                        ?: "Unknown Artist"
                    val album = meta.getString(MediaMetadata.METADATA_KEY_ALBUM)?.trim().orEmpty()
                    val durationMs = meta.getLong(MediaMetadata.METADATA_KEY_DURATION).coerceAtLeast(0L)
                    val isPlaying = picked.playbackState?.state ==
                        android.media.session.PlaybackState.STATE_PLAYING

                    emitTrack(
                        mapOf(
                            "title" to title,
                            "artist" to artist,
                            "album" to album,
                            "durationMs" to durationMs,
                            "packageName" to picked.packageName,
                            "sourceApp" to friendlyAppName(picked.packageName),
                            "isPlaying" to isPlaying,
                            "timestampMs" to System.currentTimeMillis()
                        )
                    )
                    return
                }
            }
        } catch (_: SecurityException) {
        } catch (_: Exception) {
        }

        // Fallback: check notification extras for media-style apps that don't expose MediaMetadata.
        if (fallbackSbn != null && fallbackSbn.packageName != packageName) {
            val extras = fallbackSbn.notification?.extras ?: return
            val template = extras.getString("android.template") ?: ""
            if (!template.contains("MediaStyle", ignoreCase = true)) return
            val title = extras.getCharSequence("android.title")?.toString()?.trim().orEmpty()
            val text = extras.getCharSequence("android.text")?.toString()?.trim().orEmpty()
            if (title.isNotEmpty()) {
                emitTrack(
                    mapOf(
                        "title" to title,
                        "artist" to text.ifEmpty { "Unknown Artist" },
                        "album" to extras.getCharSequence("android.subText")?.toString()?.trim().orEmpty(),
                        "durationMs" to 0L,
                        "packageName" to fallbackSbn.packageName,
                        "sourceApp" to friendlyAppName(fallbackSbn.packageName),
                        "isPlaying" to true,
                        "timestampMs" to System.currentTimeMillis()
                    )
                )
            }
        }
    }

    private fun emitTrack(payload: Map<String, Any>) {
        val signature = "${payload["packageName"]}|${payload["title"]}|${payload["artist"]}|${payload["isPlaying"]}"
        if (signature == lastSignature) return
        lastSignature = signature
        latestTrack = payload
        mainHandler.post {
            onTrackDetected?.invoke(payload)
        }
    }

    private fun friendlyAppName(pkg: String): String {
        val map = mapOf(
            "com.spotify.music" to "Spotify",
            "com.spotify.lite" to "Spotify Lite",
            "com.google.android.apps.youtube.music" to "YouTube Music",
            "com.google.android.youtube" to "YouTube",
            "com.apple.android.music" to "Apple Music",
            "com.amazon.mp3" to "Amazon Music",
            "com.jio.media.jiobeats" to "JioSaavn",
            "com.gaana" to "Gaana",
            "com.bsbportal.music" to "Wynk Music",
            "com.soundcloud.android" to "SoundCloud",
            "deezer.android.app" to "Deezer",
            "com.aspiro.tidal" to "TIDAL",
            "org.videolan.vlc" to "VLC",
            "com.maxmpz.audioplayer" to "Poweramp",
            "in.krosbits.musicolet" to "Musicolet",
            "com.shaiban.audioplayer.mplayer" to "Pulsar",
            "com.sec.android.app.music" to "Samsung Music"
        )
        map[pkg]?.let { return it }
        return try {
            val ai = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(ai).toString()
        } catch (_: Exception) {
            pkg.substringAfterLast('.').replaceFirstChar { it.uppercase() }
        }
    }

    companion object {
        @Volatile
        var instance: MediaSessionListenerService? = null

        @Volatile
        var latestTrack: Map<String, Any>? = null

        @Volatile
        var onTrackDetected: ((Map<String, Any>) -> Unit)? = null

        @Volatile
        private var lastSignature: String = ""

        fun triggerRefresh() {
            instance?.refreshActiveMedia()
        }
    }
}
