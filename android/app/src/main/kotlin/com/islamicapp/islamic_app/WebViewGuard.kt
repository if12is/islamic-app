package com.islamicapp.islamic_app

import android.graphics.Bitmap
import android.net.http.SslError
import android.os.Build
import android.os.Message
import android.view.KeyEvent
import android.webkit.ClientCertRequest
import android.webkit.HttpAuthHandler
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.annotation.RequiresApi
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

/**
 * Keeps a crash inside a web page from closing the whole app.
 *
 * A WebView draws its page in another process. When that process dies, which
 * on a phone short of memory is ordinary, Android ends the app too unless
 * the WebView's client says it dealt with it, and `webview_flutter` offers no
 * way to say so. Dart hands over the WebView's identifier; from then on its
 * death is reported back as `gone`, and the page can offer to start again.
 */
object WebViewGuard {
    private const val CHANNEL = "islamic_app/webview_guard"

    fun register(engine: FlutterEngine) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            if (call.method != "guard") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val id = (call.arguments as Number).toLong()
            @Suppress("DEPRECATION")
            val view = WebViewFlutterAndroidExternalApi.getWebView(engine, id)
            if (view == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                // Before Android 8 the page shared the app's own process, so
                // there is nothing separate to outlive.
                result.success(false)
                return@setMethodCallHandler
            }
            view.webViewClient = GuardedClient(view.webViewClient) { crashed ->
                channel.invokeMethod("gone", mapOf("id" to id, "crashed" to crashed))
            }
            result.success(true)
        }
    }
}

/** Everything [inner] did, and an answer when the page's process dies. */
@RequiresApi(Build.VERSION_CODES.O)
private class GuardedClient(
    private val inner: WebViewClient,
    private val onGone: (crashed: Boolean) -> Unit,
) : WebViewClient() {

    override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
        onGone(detail.didCrash())
        return true
    }

    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) =
        inner.shouldOverrideUrlLoading(view, request)

    override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) =
        inner.onPageStarted(view, url, favicon)

    override fun onPageFinished(view: WebView, url: String?) = inner.onPageFinished(view, url)

    override fun onPageCommitVisible(view: WebView, url: String?) =
        inner.onPageCommitVisible(view, url)

    override fun onLoadResource(view: WebView, url: String?) = inner.onLoadResource(view, url)

    override fun shouldInterceptRequest(
        view: WebView,
        request: WebResourceRequest,
    ): WebResourceResponse? = inner.shouldInterceptRequest(view, request)

    override fun onReceivedError(
        view: WebView,
        request: WebResourceRequest,
        error: WebResourceError,
    ) = inner.onReceivedError(view, request, error)

    override fun onReceivedHttpError(
        view: WebView,
        request: WebResourceRequest,
        errorResponse: WebResourceResponse,
    ) = inner.onReceivedHttpError(view, request, errorResponse)

    override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) =
        inner.onReceivedSslError(view, handler, error)

    override fun onReceivedClientCertRequest(view: WebView, request: ClientCertRequest) =
        inner.onReceivedClientCertRequest(view, request)

    override fun onReceivedHttpAuthRequest(
        view: WebView,
        handler: HttpAuthHandler,
        host: String?,
        realm: String?,
    ) = inner.onReceivedHttpAuthRequest(view, handler, host, realm)

    override fun onReceivedLoginRequest(
        view: WebView,
        realm: String?,
        account: String?,
        args: String?,
    ) = inner.onReceivedLoginRequest(view, realm, account, args)

    override fun onFormResubmission(view: WebView, dontResend: Message, resend: Message) =
        inner.onFormResubmission(view, dontResend, resend)

    override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) =
        inner.doUpdateVisitedHistory(view, url, isReload)

    override fun shouldOverrideKeyEvent(view: WebView, event: KeyEvent) =
        inner.shouldOverrideKeyEvent(view, event)

    override fun onUnhandledKeyEvent(view: WebView, event: KeyEvent) =
        inner.onUnhandledKeyEvent(view, event)

    override fun onScaleChanged(view: WebView, oldScale: Float, newScale: Float) =
        inner.onScaleChanged(view, oldScale, newScale)
}
