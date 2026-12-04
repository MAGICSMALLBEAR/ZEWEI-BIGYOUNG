package tw.dageng.ziwei

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class AudioRecorderChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var recorder: MediaRecorder? = null
    private var player: MediaPlayer? = null
    private var recordingPath: String? = null
    private var recordingStartMs: Long = 0L
    private var pendingPermResult: MethodChannel.Result? = null
    private var pendingPermArgs: Map<String, Any?>? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var maxDurationRunnable: Runnable? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "startRecording" -> {
                    val path = call.argument<String>("path") ?: ""
                    val maxMs = (call.argument<Number>("maxDurationMs")?.toLong() ?: 3600000L).coerceIn(1000L, 3600000L)
                    if (path.isBlank()) {
                        result.error("audio", "缺少錄音輸出路徑", null)
                        return
                    }
                    if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                        if (pendingPermResult != null) {
                            result.error("busy", "正在等待麥克風權限確認", null)
                            return
                        }
                        pendingPermResult = result
                        pendingPermArgs = mapOf("path" to path, "maxDurationMs" to maxMs)
                        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 2202)
                        return
                    }
                    beginRecording(path, maxMs, result)
                }
                "stopRecording" -> {
                    result.success(endRecording())
                }
                "startPlayback" -> {
                    val path = call.argument<String>("path") ?: ""
                    if (path.isBlank() || !File(path).exists()) {
                        result.success(mapOf("ok" to false, "reason" to "找不到音訊檔案"))
                        return
                    }
                    stopPlaybackInternal()
                    val mp = MediaPlayer().apply {
                        setDataSource(path)
                        prepare()
                        start()
                    }
                    player = mp
                    result.success(mapOf("ok" to true, "durationMs" to mp.duration))
                }
                "pausePlayback" -> {
                    player?.let { if (it.isPlaying) it.pause() }
                    result.success(null)
                }
                "resumePlayback" -> {
                    player?.let { if (!it.isPlaying) it.start() }
                    result.success(null)
                }
                "seekPlayback" -> {
                    val pos = call.argument<Number>("positionMs")?.toInt() ?: 0
                    player?.let { it.seekTo(pos.coerceIn(0, it.duration.coerceAtLeast(0))) }
                    result.success(null)
                }
                "stopPlayback" -> {
                    stopPlaybackInternal()
                    result.success(null)
                }
                "getPlaybackPosition" -> {
                    val mp = player
                    if (mp == null) {
                        result.success(mapOf("positionMs" to 0, "durationMs" to 0, "playing" to false))
                    } else {
                        result.success(
                            mapOf(
                                "positionMs" to mp.currentPosition,
                                "durationMs" to mp.duration,
                                "playing" to mp.isPlaying
                            )
                        )
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("audio", e.message ?: "錄音或播放發生錯誤", null)
        }
    }

    fun onPermissionResult(granted: Boolean) {
        val r = pendingPermResult ?: return
        val args = pendingPermArgs
        pendingPermResult = null
        pendingPermArgs = null
        if (!granted || args == null) {
            r.success(mapOf("ok" to false, "reason" to "未授予麥克風權限，請到系統設定開啟"))
            return
        }
        beginRecording(args["path"] as String, (args["maxDurationMs"] as Number).toLong(), r)
    }

    private fun beginRecording(path: String, maxMs: Long, result: MethodChannel.Result) {
        endRecording()
        val f = File(path)
        f.parentFile?.mkdirs()
        val mr = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(activity) else @Suppress("DEPRECATION") MediaRecorder()
        mr.setAudioSource(MediaRecorder.AudioSource.MIC)
        mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
        mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
        mr.setAudioSamplingRate(44100)
        mr.setAudioEncodingBitRate(64000)
        mr.setMaxDuration(maxMs.toInt())
        mr.setOutputFile(f.absolutePath)
        mr.prepare()
        mr.start()
        recorder = mr
        recordingPath = f.absolutePath
        recordingStartMs = System.currentTimeMillis()
        maxDurationRunnable = Runnable { endRecording() }.also { mainHandler.postDelayed(it, maxMs) }
        result.success(mapOf("ok" to true, "mimeType" to "audio/mp4", "ext" to "m4a"))
    }

    private fun endRecording(): Map<String, Any> {
        maxDurationRunnable?.let { mainHandler.removeCallbacks(it) }
        maxDurationRunnable = null
        val mr = recorder
        recorder = null
        val path = recordingPath ?: ""
        recordingPath = null
        val dur = if (recordingStartMs > 0L) (System.currentTimeMillis() - recordingStartMs).coerceAtLeast(0L) else 0L
        recordingStartMs = 0L
        if (mr != null) {
            try { mr.stop() } catch (_: Exception) {}
            try { mr.release() } catch (_: Exception) {}
        }
        return mapOf("path" to path, "durationMs" to dur.toInt())
    }

    private fun stopPlaybackInternal() {
        val mp = player
        player = null
        if (mp != null) {
            try { if (mp.isPlaying) mp.stop() } catch (_: Exception) {}
            try { mp.release() } catch (_: Exception) {}
        }
    }

    fun dispose() {
        endRecording()
        stopPlaybackInternal()
    }
}
