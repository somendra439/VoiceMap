package dev.voicemap.voicemap

import android.Manifest
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.media.MediaRecorder
import android.os.Build
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var speech: SpeechBridge? = null
    private var recorder: MediaRecorder? = null
    private var permission: MethodChannel.Result? = null
    private var grantedOnResume = false
    private var foreground = false
    private var started = 0L
    private var finishedMs = 0L
    private val directory get() = File(noBackupFilesDir, "voices")
    private val temporary get() = File(directory, "pending.m4a")

    override fun configureFlutterEngine(engine: FlutterEngine) {
        if (BuildConfig.LIVE_MAPS) {
            super.configureFlutterEngine(engine)
        } else {
            // Mapbox's generated registration initializes native code before
            // Dart starts. Keep standalone registration limited to local tools.
            // The audio asset cache uses path_provider's Android JNI bridge.
            engine.plugins.add(com.github.dart_lang.jni.JniPlugin())
            engine.plugins.add(com.github.dart_lang.jni_flutter.JniFlutterPlugin())
            engine.plugins.add(xyz.luan.audioplayers.AudioplayersPlugin())
            engine.plugins.add(com.baseflow.geolocator.GeolocatorPlugin())
        }
        speech = SpeechBridge(this, engine.dartExecutor.binaryMessenger) {
            foreground && recorder == null && permission == null
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "voicemap/mic")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "directory" -> result.success(directory.absolutePath)
                        "permission" -> {
                            check(foreground && permission == null)
                            if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
                                PackageManager.PERMISSION_GRANTED) {
                                result.success(true)
                            } else {
                                permission = result
                                requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 314)
                            }
                        }
                        "start" -> {
                            startCapture()
                            result.success(null)
                        }
                        "sample" -> {
                            val active = recorder
                            result.success(listOf(
                                if (active == null) finishedMs else SystemClock.elapsedRealtime() - started,
                                active?.maxAmplitude ?: -1
                            ))
                        }
                        "stop" -> {
                            finishCapture()
                            result.success(finishedMs)
                        }
                        "cancel" -> {
                            finishCapture(discard = true)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    if (call.method == "permission") permission = null
                    if (call.method == "start" || call.method == "sample") finishCapture(true)
                    result.error("capture", "Microphone unavailable", null)
                }
            }
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, names, grants)
        if (code == 314) {
            val granted = grants.firstOrNull() == PackageManager.PERMISSION_GRANTED
            // Android may deliver the grant before the permission UI has resumed us.
            if (granted && !foreground) {
                grantedOnResume = true
            } else {
                permission?.success(granted)
                permission = null
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun startCapture() {
        check(foreground && recorder == null)
        speech?.stop()
        directory.mkdirs()
        finishedMs = 0
        val mic = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(this) else MediaRecorder()
        recorder = mic
        mic.apply {
            setAudioSource(MediaRecorder.AudioSource.MIC)
            setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            setAudioChannels(1)
            setAudioSamplingRate(44100)
            setAudioEncodingBitRate(64000)
            // Leave room for AAC frame boundaries when the MPEG-4 muxer closes.
            setMaxDuration(59940)
            setOutputFile(temporary.absolutePath)
            setOnInfoListener { source, what, _ ->
                if (source === recorder && what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED) {
                    finishCapture()
                }
            }
            setOnErrorListener { source, _, _ -> if (source === recorder) finishCapture(true) }
            prepare()
            start()
        }
        started = SystemClock.elapsedRealtime()
    }

    // Keep the media clock and stop boundary independent of Dart frame delivery.
    private fun finishCapture(discard: Boolean = false) {
        val mic = recorder
        recorder = null
        if (mic != null) {
            runCatching { mic.stop() }
            runCatching { mic.release() }
            finishedMs = if (discard) 0 else runCatching {
                val reader = MediaMetadataRetriever()
                try {
                    reader.setDataSource(temporary.absolutePath)
                    reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLong() ?: 0L
                } finally {
                    reader.release()
                }
            }.getOrDefault(0L)
        }
        if (discard || finishedMs <= 0) {
            finishedMs = 0
            temporary.delete()
        }
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        if (grantedOnResume) {
            grantedOnResume = false
            permission?.success(true)
            permission = null
        }
    }

    override fun onPause() {
        foreground = false
        speech?.stop()
        if (recorder != null) finishCapture()
        super.onPause()
    }

    override fun onDestroy() {
        speech?.dispose()
        speech = null
        permission?.success(false)
        permission = null
        if (recorder != null) finishCapture(true)
        super.onDestroy()
    }
}
