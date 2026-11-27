package com.apm.lumi

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import android.Manifest
import java.util.Locale
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : Activity(), TextToSpeech.OnInitListener {
    private lateinit var webView: WebView
    private var tts: TextToSpeech? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var pendingListening = false
    private val audioPermissionRequest = 4102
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

    private fun ensureSpeechRecognizer() {
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            notifySpeechError("Bu cihazda konuşma tanıma hizmeti bulunamadı.")
            return
        }
        if (speechRecognizer != null) return
        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this).also { recognizer ->
            recognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    runOnUiThread { webView.evaluateJavascript("window.onLumiSpeechReady && window.onLumiSpeechReady();", null) }
                }
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onError(error: Int) {
                    val message = when (error) {
                        SpeechRecognizer.ERROR_AUDIO -> "Mikrofon hatası. Tekrar deneyebilirsin."
                        SpeechRecognizer.ERROR_CLIENT -> "Konuşma oturumu sonlandı. Tekrar dene."
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Mikrofon izni gerekli."
                        SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Ses tanıma için internet bağlantısı gerekli."
                        SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "Konuşmanı anlayamadım. Biraz daha net söyleyip tekrar dene."
                        else -> "Ses algılanamadı. Lütfen tekrar dene."
                    }
                    notifySpeechError(message)
                }
                override fun onResults(results: Bundle?) {
                    val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()
                    if (text.isBlank()) notifySpeechError("Konuşmanı anlayamadım. Tekrar deneyebilirsin.")
                    else runOnUiThread { webView.evaluateJavascript("window.onLumiSpeechResult && window.onLumiSpeechResult(${jsString(text)});", null) }
                }
                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }
    }

    private fun notifySpeechError(message: String) {
        runOnUiThread {
            if (::webView.isInitialized) webView.evaluateJavascript("window.onLumiSpeechError && window.onLumiSpeechError(${jsString(message)});", null)
        }
    }

    private fun beginSpeechRecognition() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            pendingListening = true
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), audioPermissionRequest)
            return
        }
        ensureSpeechRecognizer()
        val recognizer = speechRecognizer ?: return
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "en-US")
            putExtra(RecognizerIntent.EXTRA_ONLY_RETURN_LANGUAGE_PREFERENCE, false)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak English")
        }
        try { recognizer.startListening(intent) }
        catch (_: Exception) { notifySpeechError("Mikrofon başlatılamadı. Tekrar deneyebilirsin.") }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == audioPermissionRequest) {
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED && pendingListening) {
                pendingListening = false
                beginSpeechRecognition()
            } else {
                pendingListening = false
                notifySpeechError("Sesli konuşma için mikrofon iznine izin vermelisin.")
            }
        }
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
        fun startListening() {
            runOnUiThread { beginSpeechRecognition() }
        }

        @JavascriptInterface
        fun stopListening() {
            runOnUiThread { try { speechRecognizer?.stopListening() } catch (_: Exception) {} }
        }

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
        speechRecognizer?.cancel()
        speechRecognizer?.destroy()
        speechRecognizer = null
        if (::webView.isInitialized) {
            webView.removeJavascriptInterface("LumiNative")
            webView.destroy()
        }
        super.onDestroy()
    }
}
