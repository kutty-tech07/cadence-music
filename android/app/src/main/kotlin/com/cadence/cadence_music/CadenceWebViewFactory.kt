package com.cadence.cadence_music

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class CadenceWebViewFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val params = args as? Map<String, Any?>
        val initialUrl = params?.get("initialUrl") as? String ?: "https://archive.org/details/audio"
        return CadenceWebView(context, viewId, messenger, initialUrl)
    }
}

@SuppressLint("SetJavaScriptEnabled")
class CadenceWebView(
    context: Context,
    viewId: Int,
    messenger: BinaryMessenger,
    initialUrl: String
) : PlatformView, MethodChannel.MethodCallHandler {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "com.cadence.music/webview_$viewId")
    private val webView: WebView = WebView(context)

    init {
        channel.setMethodCallHandler(this)

        val settings = webView.settings
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.databaseEnabled = true
        settings.mediaPlaybackRequiresUserGesture = false
        settings.allowFileAccess = false
        settings.allowContentAccess = false
        settings.mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
        settings.useWideViewPort = true
        settings.loadWithOverviewMode = true
        settings.setSupportZoom(true)
        settings.builtInZoomControls = true
        settings.displayZoomControls = false

        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(webView, true)

        webView.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(view: WebView?, newProgress: Int) {
                mainHandler.post {
                    channel.invokeMethod("onProgress", mapOf("progress" to newProgress))
                }
            }

            override fun onReceivedTitle(view: WebView?, title: String?) {
                mainHandler.post {
                    channel.invokeMethod(
                        "onTitleChanged",
                        mapOf("title" to (title ?: ""), "url" to (view?.url ?: ""))
                    )
                }
            }
        }

        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                view: WebView?,
                request: WebResourceRequest?
            ): Boolean {
                val url = request?.url?.toString() ?: return false
                val lower = url.lowercase()
                if (!lower.startsWith("http://") && !lower.startsWith("https://")) {
                    // Block non-web schemes (intent://, file://, javascript:, etc.) safely
                    return true
                }
                if (looksLikeDirectAudio(lower)) {
                    mainHandler.post {
                        channel.invokeMethod(
                            "onDownloadDetected",
                            mapOf("url" to url, "mimeType" to "")
                        )
                    }
                    return true
                }
                return false
            }

            override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                super.onPageStarted(view, url, favicon)
                notifyNavState(event = "onPageStarted", url = url)
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                super.onPageFinished(view, url)
                notifyNavState(event = "onPageFinished", url = url)
            }
        }

        webView.setDownloadListener { url, _, contentDisposition, mimeType, _ ->
            if (!url.isNullOrBlank() && (url.startsWith("http://") || url.startsWith("https://"))) {
                mainHandler.post {
                    channel.invokeMethod(
                        "onDownloadDetected",
                        mapOf(
                            "url" to url,
                            "mimeType" to (mimeType ?: ""),
                            "contentDisposition" to (contentDisposition ?: "")
                        )
                    )
                }
            }
        }

        val safeInitial = if (initialUrl.startsWith("http://") || initialUrl.startsWith("https://")) {
            initialUrl
        } else {
            "https://archive.org/details/audio"
        }
        webView.loadUrl(safeInitial)
    }

    private fun looksLikeDirectAudio(lowerUrl: String): Boolean {
        val clean = lowerUrl.substringBefore('?').substringBefore('#')
        return clean.endsWith(".mp3") ||
            clean.endsWith(".m4a") ||
            clean.endsWith(".wav") ||
            clean.endsWith(".ogg") ||
            clean.endsWith(".flac") ||
            clean.endsWith(".opus") ||
            clean.endsWith(".aac")
    }

    private fun notifyNavState(event: String, url: String?) {
        mainHandler.post {
            channel.invokeMethod(
                event,
                mapOf(
                    "url" to (url ?: webView.url ?: ""),
                    "title" to (webView.title ?: ""),
                    "canGoBack" to webView.canGoBack(),
                    "canGoForward" to webView.canGoForward()
                )
            )
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "loadUrl" -> {
                val url = call.argument<String>("url")?.trim()
                if (!url.isNullOrEmpty() && (url.startsWith("http://") || url.startsWith("https://"))) {
                    webView.loadUrl(url)
                    result.success(true)
                } else {
                    result.success(false)
                }
            }
            "goBack" -> {
                if (webView.canGoBack()) {
                    webView.goBack()
                    result.success(true)
                } else {
                    result.success(false)
                }
            }
            "goForward" -> {
                if (webView.canGoForward()) {
                    webView.goForward()
                    result.success(true)
                } else {
                    result.success(false)
                }
            }
            "reload" -> {
                webView.reload()
                result.success(true)
            }
            "getState" -> {
                result.success(
                    mapOf(
                        "url" to (webView.url ?: ""),
                        "title" to (webView.title ?: ""),
                        "canGoBack" to webView.canGoBack(),
                        "canGoForward" to webView.canGoForward()
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    override fun getView(): View = webView

    override fun dispose() {
        channel.setMethodCallHandler(null)
        webView.stopLoading()
        webView.destroy()
    }
}
