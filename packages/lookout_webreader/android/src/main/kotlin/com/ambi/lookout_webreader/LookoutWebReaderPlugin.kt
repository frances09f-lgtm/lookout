package com.ambi.lookout_webreader

import android.content.Context
import android.net.Uri
import android.net.http.SslError
import android.os.Handler
import android.os.Looper
import android.webkit.CookieManager
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener

/**
 * Loads a page in a real WebView and returns the price the injected extractor
 * finds.
 *
 * Why a WebView: many store pages (Flipkart, BookMyShow, and most large
 * retailers) refuse a plain HTTP client or serve a JavaScript-only shell, so a
 * fetch-based reader sees no price at all. A WebView runs the page's own
 * scripts, keeps its cookies and follows its redirects exactly as the phone's
 * browser does, which is what Droplert's analysis showed works.
 *
 * Background use: this plugin is registered in every Flutter engine the app
 * creates (foreground, WorkManager worker, exact-alarm engine), so a check can
 * read a page while the app is closed. No foreground service and no extra
 * alarm is added: the WebView is created on the main thread and the engine
 * that asked for the read keeps the process alive.
 *
 * Honesty rules: a captcha / bot wall is reported as blocked, never as a
 * price. The reader waits for a page's own verification script once, but it
 * never solves, submits or answers a captcha.
 */
class LookoutWebReaderPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var appContext: Context? = null
    private val main = Handler(Looper.getMainLooper())
    private var running = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        appContext = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "read" -> {
                val url = call.argument<String>("url") ?: ""
                val script = call.argument<String>("js") ?: ""
                val timeoutMs = (call.argument<Number>("timeoutMs") ?: DEFAULT_TIMEOUT_MS).toLong()
                read(url, script, timeoutMs, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun read(url: String, script: String, timeoutMs: Long, result: MethodChannel.Result) {
        val context = appContext
        if (context == null) {
            result.error("no_context", "The page reader is not attached", null)
            return
        }
        val scheme = Uri.parse(url).scheme?.lowercase()
        if (scheme != "https" && scheme != "http") {
            result.error("invalid_url", "Only http and https pages can be read", null)
            return
        }
        if (script.isBlank()) {
            result.error("no_extractor", "No price extractor was supplied", null)
            return
        }
        if (running) {
            result.error("busy", "Another page read is already running", null)
            return
        }
        running = true
        main.post { startRead(context, url, script, timeoutMs, result) }
    }

    private fun startRead(
        context: Context,
        url: String,
        script: String,
        timeoutMs: Long,
        result: MethodChannel.Result,
    ) {
        var web: WebView? = null
        var done = false
        var pageFinishes = 0
        var extractions = 0
        var httpStatus = 0
        val startedAt = System.currentTimeMillis()
        var timeout: Runnable? = null

        fun finish(payload: Map<String, Any?>, view: WebView?) {
            if (done) return
            done = true
            running = false
            timeout?.let { main.removeCallbacks(it) }
            val victim = view ?: web
            web = null
            try {
                victim?.stopLoading()
            } catch (_: Throwable) {
            }
            try {
                victim?.destroy()
            } catch (_: Throwable) {
            }
            try {
                result.success(payload)
            } catch (_: Throwable) {
                // The engine went away while the read was running.
            }
        }

        fun fail(code: String, message: String, view: WebView?) {
            finish(mapOf("status" to "error", "code" to code, "message" to message), view)
        }

        fun extractOnce(view: WebView) {
            if (done || extractions >= MAX_EXTRACTIONS) return
            extractions++
            try {
                view.evaluateJavascript(script) { raw ->
                    if (done) return@evaluateJavascript
                    val parsed = parseResult(raw)
                    if (parsed == null) {
                        fail("bad_result", "The page reader returned no usable result", view)
                        return@evaluateJavascript
                    }
                    parsed["finalUrl"] = view.url ?: url
                    if (httpStatus > 0) parsed["httpStatus"] = httpStatus
                    val blocked = parsed["blocked"] == true
                    val elapsed = System.currentTimeMillis() - startedAt
                    // A verification wall often clears itself once the page's
                    // own challenge script has run. Wait once, then read
                    // again. Never answer, solve or submit the captcha.
                    if (blocked && extractions < 2 && elapsed + CHALLENGE_WAIT_MS < timeoutMs) {
                        main.postDelayed({ if (!done) extractOnce(view) }, CHALLENGE_WAIT_MS)
                        return@evaluateJavascript
                    }
                    finish(parsed, view)
                }
            } catch (t: Throwable) {
                fail("extract_failed", t.message ?: t.javaClass.simpleName, view)
            }
        }

        val timeoutRunnable = Runnable {
            fail("timeout", "The page did not settle in time", null)
        }
        timeout = timeoutRunnable
        main.postDelayed(timeoutRunnable, timeoutMs)

        try {
            val view = WebView(context)
            web = view
            val settings: WebSettings = view.settings
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.databaseEnabled = true
            settings.javaScriptCanOpenWindowsAutomatically = false
            settings.setSupportMultipleWindows(false)
            settings.cacheMode = WebSettings.LOAD_DEFAULT
            // The user agent is deliberately the WebView's own: impersonating a
            // desktop browser is what gets a checker's requests refused.
            // Images and media are not needed for a price and would cost the
            // user's data on every background check.
            settings.loadsImagesAutomatically = false
            @Suppress("DEPRECATION")
            settings.blockNetworkImage = true
            view.setBackgroundColor(0)
            try {
                CookieManager.getInstance().setAcceptCookie(true)
                CookieManager.getInstance().setAcceptThirdPartyCookies(view, true)
            } catch (_: Throwable) {
            }

            view.webViewClient = object : WebViewClient() {
                override fun onPageFinished(view: WebView, pageUrl: String) {
                    if (done) return
                    pageFinishes++
                    if (pageFinishes > MAX_PAGE_FINISHES) return
                    // Let the page's own scripts settle before reading.
                    main.postDelayed({ if (!done) extractOnce(view) }, SETTLE_MS)
                }

                override fun onReceivedHttpError(
                    view: WebView,
                    request: WebResourceRequest,
                    errorResponse: WebResourceResponse,
                ) {
                    // Recorded, not fatal: a 403 with a captcha body is a
                    // block to report, and the extractor decides which.
                    if (request.isForMainFrame) httpStatus = errorResponse.statusCode
                }

                override fun onReceivedError(
                    view: WebView,
                    request: WebResourceRequest,
                    error: WebResourceError,
                ) {
                    if (request.isForMainFrame && !done) {
                        val description = error.description?.toString() ?: "the page could not be loaded"
                        fail("load_failed", description, view)
                    }
                }

                @Deprecated("Kept for WebView builds before API 23")
                override fun onReceivedError(
                    view: WebView,
                    errorCode: Int,
                    description: String,
                    failingUrl: String,
                ) {
                    if (!done) fail("load_failed", description, view)
                }

                override fun onReceivedSslError(
                    view: WebView,
                    handler: SslErrorHandler,
                    error: SslError,
                ) {
                    handler.cancel()
                    fail("ssl", "The page's certificate could not be verified", view)
                }

                override fun onRenderProcessGone(
                    view: WebView,
                    detail: RenderProcessGoneDetail,
                ): Boolean {
                    fail("renderer_gone", "The page renderer stopped", view)
                    return true
                }
            }
            view.loadUrl(url)
        } catch (t: Throwable) {
            fail(
                "webview_unavailable",
                t.message ?: t.javaClass.simpleName,
                web,
            )
        }
    }

    /** The extractor answers with a JSON string; tolerate a bare object too. */
    private fun parseResult(raw: String?): MutableMap<String, Any?>? {
        if (raw == null || raw.isEmpty() || raw == "null") return null
        val inner = try {
            JSONTokener(raw).nextValue()
        } catch (t: Throwable) {
            return null
        }
        val json: JSONObject = when (inner) {
            is JSONObject -> inner
            is String -> try {
                JSONObject(inner)
            } catch (t: Throwable) {
                return null
            }
            else -> return null
        }
        val map = mutableMapOf<String, Any?>()
        val keys = json.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            map[key] = plain(json.opt(key))
        }
        return map
    }

    /** Flutter's message codec only understands plain maps, lists and scalars. */
    private fun plain(value: Any?): Any? = when (value) {
        null, JSONObject.NULL -> null
        is JSONObject -> {
            val out = mutableMapOf<String, Any?>()
            val keys = value.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                out[key] = plain(value.opt(key))
            }
            out
        }
        is JSONArray -> {
            val list = mutableListOf<Any?>()
            for (i in 0 until value.length()) list.add(plain(value.opt(i)))
            list
        }
        is Int, is Long, is Double, is Float, is Boolean, is String -> value
        is Number -> value.toDouble()
        else -> value.toString()
    }

    companion object {
        private const val CHANNEL = "lookout/webreader"
        private const val DEFAULT_TIMEOUT_MS = 18_000L
        private const val SETTLE_MS = 1_200L
        private const val CHALLENGE_WAIT_MS = 3_500L
        private const val MAX_EXTRACTIONS = 3
        private const val MAX_PAGE_FINISHES = 4
    }
}
