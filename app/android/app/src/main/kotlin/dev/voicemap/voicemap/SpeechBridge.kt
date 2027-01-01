package dev.voicemap.voicemap

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class SpeechBridge(
    private val context: Context,
    messenger: BinaryMessenger,
    private val allowed: () -> Boolean
) {
    private val channel = MethodChannel(messenger, "voicemap/speech")
    private val main = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(AudioManager::class.java)
    private val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
    private var engine: TextToSpeech? = null
    private var initializing: MethodChannel.Result? = null
    private var generation = 0
    private var active: String? = null
    private var startedAt = 0L
    private var focusRequest: AudioFocusRequest? = null
    private var receiverRegistered = false
    private val focus = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) stop()
    }
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) stop()
        }
    }

    private fun notify(id: String, event: String) {
        main.post {
            if (active != id) return@post
            val elapsed = SystemClock.elapsedRealtime() - startedAt
            if (BuildConfig.DEBUG) android.util.Log.d("VoiceMapSpeech", "$event ms=$elapsed")
            if (event != "started") {
                active = null
                releaseFocus()
            }
            channel.invokeMethod(event, mapOf("id" to id, "elapsedMs" to elapsed))
        }
    }

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(id: String) = notify(id, "started")
        override fun onDone(id: String) = notify(id, "completed")
        @Deprecated("Required on older engines")
        override fun onError(id: String) = notify(id, "error")
        override fun onError(id: String, code: Int) = notify(id, "error")
        override fun onStop(id: String, interrupted: Boolean) = notify(id, "stopped")
    }

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "initialize" -> initialize(result)
                    "speak" -> {
                        val id = requireNotNull(call.argument<String>("id"))
                        val text = requireNotNull(call.argument<String>("text"))
                        val name = requireNotNull(call.argument<String>("voice"))
                        val language = requireNotNull(call.argument<String>("language"))
                        val speed = requireNotNull(call.argument<Double>("speed"))
                        check(allowed() && active == null && initializing == null)
                        require(text.isNotBlank() && text.length <= minOf(500, TextToSpeech.getMaxSpeechInputLength()))
                        require(speed in listOf(0.75, 1.0, 1.25) && language in listOf("en", "hi"))
                        val tts = checkNotNull(engine)
                        val voice = installed().firstOrNull { it.name == name && it.locale.language == language }
                        if (voice == null || tts.setVoice(voice) != TextToSpeech.SUCCESS ||
                            tts.voice?.let { it.name == name && offline(it) } != true
                        ) {
                            result.error("voice", "Offline voice unavailable", null)
                            return@setMethodCallHandler
                        }
                        check(tts.setSpeechRate(speed.toFloat()) == TextToSpeech.SUCCESS)
                        check(tts.setAudioAttributes(attributes) == TextToSpeech.SUCCESS)
                        requestFocus()
                        active = id
                        startedAt = SystemClock.elapsedRealtime()
                        check(tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) == TextToSpeech.SUCCESS)
                        result.success(null)
                    }
                    "stop" -> { stop(); result.success(null) }
                    "release" -> { release(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                if (call.method == "initialize") {
                    initializing = null
                    release()
                } else stop()
                result.error("speech", "Speech unavailable", null)
            }
        }
    }

    private fun offline(v: Voice) = !v.isNetworkConnectionRequired &&
        v.features != null && !v.features.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)

    private fun installed() = engine?.voices.orEmpty().filter {
        it.locale.language in listOf("en", "hi") && offline(it)
    }

    private fun inventory(): List<Map<String, Any>> {
        val voices = installed()
        if (BuildConfig.DEBUG) {
            val en = voices.count { it.locale.language == "en" }
            val hi = voices.count { it.locale.language == "hi" }
            android.util.Log.d("VoiceMapSpeech", "offline en=$en hi=$hi")
        }
        return voices.map {
            mapOf("name" to it.name, "language" to it.locale.language, "country" to it.locale.country,
                "quality" to it.quality, "offline" to !it.isNetworkConnectionRequired,
                "installed" to !it.features.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED))
        }
    }

    private fun initialize(result: MethodChannel.Result) {
        check(allowed() && initializing == null)
        if (engine != null) {
            result.success(inventory())
            return
        }
        initializing = result
        val ticket = ++generation
        engine = TextToSpeech(context.applicationContext) { status ->
            main.post {
                if (generation != ticket || initializing == null) return@post
                val voices = runCatching {
                    check(status == TextToSpeech.SUCCESS)
                    check(engine?.setOnUtteranceProgressListener(listener) == TextToSpeech.SUCCESS)
                    inventory()
                }.getOrNull()
                initializing = null
                if (voices == null) {
                    release()
                    result.error("engine", "No speech engine", null)
                } else result.success(voices)
            }
        }
        main.postDelayed({ if (ticket == generation && initializing != null) release() }, 10000)
    }

    @Suppress("DEPRECATION")
    private fun requestFocus() {
        val granted = if (Build.VERSION.SDK_INT >= 26) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attributes).setWillPauseWhenDucked(true)
                .setOnAudioFocusChangeListener(focus, main).build()
            focusRequest = request
            audio.requestAudioFocus(request)
        } else audio.requestAudioFocus(focus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        check(granted == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) context.registerReceiver(noisy, filter, Context.RECEIVER_NOT_EXPORTED)
        else context.registerReceiver(noisy, filter)
        receiverRegistered = true
    }

    @Suppress("DEPRECATION")
    private fun releaseFocus() {
        if (receiverRegistered) context.unregisterReceiver(noisy)
        receiverRegistered = false
        if (Build.VERSION.SDK_INT >= 26) focusRequest?.let { audio.abandonAudioFocusRequest(it) }
        else audio.abandonAudioFocus(focus)
        focusRequest = null
    }

    fun stop() {
        val id = active
        active = null
        if (id != null) {
            runCatching { engine?.stop() }
            channel.invokeMethod("stopped", mapOf("id" to id))
        }
        releaseFocus()
    }

    private fun release() {
        generation++
        initializing?.error("engine", "Speech unavailable", null)
        initializing = null
        stop()
        runCatching { engine?.shutdown() }
        engine = null
    }

    fun dispose() {
        release()
        channel.setMethodCallHandler(null)
        main.removeCallbacksAndMessages(null)
    }
}
