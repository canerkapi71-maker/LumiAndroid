package com.apm.lumi

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import java.util.Locale
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : Activity(), TextToSpeech.OnInitListener {
    private lateinit var webView: WebView
    private var tts: TextToSpeech? = null
    @Volatile private var ttsReady = false
    @Volatile private var lastChunkId = ""
    private val utteranceCounter = AtomicInteger(0)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = android.graphics.Color.rgb(36, 27, 79)
        window.navigationBarColor = android.graphics.Color.rgb(36, 27, 79)
        tts = TextToSpeech(this, this)

        webView = WebView(this)
        webView.setBackgroundColor(android.graphics.Color.rgb(244, 240, 255))
        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.settings.allowFileAccess = true
        webView.settings.allowContentAccess = false
        webView.settings.mediaPlaybackRequiresUserGesture = false
        webView.webChromeClient = WebChromeClient()
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView?, url: String?): Boolean {
                // Keep the app self-contained; external links open in the browser.
                if (url != null && (url.startsWith("https://") || url.startsWith("http://"))) {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                    return true
                }
                return false
            }
        }
        webView.addJavascriptInterface(LumiBridge(), "LumiNative")
        setContentView(webView)
        webView.loadUrl("file:///android_asset/index.html")
    }

    override fun onInit(status: Int) {
        val engine = tts
        if (status == TextToSpeech.SUCCESS && engine != null) {
            val languageStatus = engine.setLanguage(Locale.US)
            engine.setSpeechRate(0.88f)
            engine.setPitch(1.0f)
            ttsReady = languageStatus != TextToSpeech.LANG_MISSING_DATA &&
                    languageStatus != TextToSpeech.LANG_NOT_SUPPORTED
            engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) {
                    if (utteranceId == lastChunkId) notifyJavascriptFinished()
                }
                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    if (utteranceId == lastChunkId) notifyJavascriptFinished()
                }
                override fun onError(utteranceId: String?, errorCode: Int) {
                    if (utteranceId == lastChunkId) notifyJavascriptFinished()
                }
            })
        } else {
            ttsReady = false
        }
        val ready = ttsReady
        runOnUiThread {
            if (::webView.isInitialized) {
                val message = if (ready) "English voice ready" else "English voice data is not installed"
                webView.evaluateJavascript(
                    "window.onNativeTtsReady && window.onNativeTtsReady($ready, ${jsString(message)});",
                    null
                )
            }
        }
    }

    private fun jsString(value: String): String =
        "\"" + value.replace("\\", "\\\\").replace("\"", "\\\"") + "\""

    private fun notifyJavascriptFinished() {
        runOnUiThread {
            if (::webView.isInitialized) webView.evaluateJavascript(
                "window.lumiNativeFinished && window.lumiNativeFinished();", null
            )
        }
    }

    inner class LumiBridge {
        @JavascriptInterface
        fun speak(text: String?): Boolean {
            val engine = tts
            if (!ttsReady || engine == null || text.isNullOrBlank()) return false
            val chunks = splitForTts(text, TextToSpeech.getMaxSpeechInputLength())
            if (chunks.isEmpty()) return false
            engine.stop()
            val ids = chunks.map { "lumi_${utteranceCounter.incrementAndGet()}" }
            lastChunkId = ids.last()
            chunks.forEachIndexed { index, chunk ->
                val queueMode = if (index == 0) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    engine.speak(chunk, queueMode, Bundle(), ids[index])
                } else {
                    @Suppress("DEPRECATION")
                    engine.speak(chunk, queueMode, null)
                }
            }
            return true
        }

        @JavascriptInterface
        fun stop() {
            tts?.stop()
        }

        @JavascriptInterface
        fun isReady(): Boolean = ttsReady

        @JavascriptInterface
        fun installEnglishVoice() {
            runOnUiThread {
                try {
                    startActivity(Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA))
                } catch (_: Exception) {
                    Toast.makeText(this@MainActivity,
                        "Ayarlar > Metin okuma çıkışı bölümünden İngilizce ses verisini yükleyin.",
                        Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    private fun splitForTts(input: String, maxLength: Int): List<String> {
        val limit = (maxLength - 20).coerceAtLeast(500)
        val words = input.replace(Regex("\\s+"), " ").trim().split(' ')
        val result = mutableListOf<String>()
        var current = StringBuilder()
        for (word in words) {
            if (current.isNotEmpty() && current.length + word.length + 1 > limit) {
                result.add(current.toString())
                current = StringBuilder()
            }
            if (current.isNotEmpty()) current.append(' ')
            current.append(word)
        }
        if (current.isNotEmpty()) result.add(current.toString())
        return result
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (::webView.isInitialized && webView.canGoBack()) webView.goBack() else super.onBackPressed()
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        if (::webView.isInitialized) {
            webView.removeJavascriptInterface("LumiNative")
            webView.destroy()
        }
        super.onDestroy()
    }
}
