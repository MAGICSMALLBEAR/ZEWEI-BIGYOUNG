package tw.dageng.ziwei

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import java.io.ByteArrayOutputStream
import android.net.Uri
import android.provider.DocumentsContract
import android.graphics.pdf.PdfDocument
import android.graphics.Paint
import android.graphics.Typeface
import java.io.OutputStream
import java.io.File
import java.util.TimeZone
import java.util.Calendar
import java.util.Locale
import android.location.Geocoder
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener

class MainActivity: FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var pendingText: String? = null
    private var pendingEpisode: Int = 0
    private var authPending: MethodChannel.Result? = null
    private val videos by lazy { getSharedPreferences("course-videos", MODE_PRIVATE) }

    // 每日流日提醒：通知權限請求的回呼、從通知／小工具點進來的旗標
    private var permissionResult: MethodChannel.Result? = null
    private var dailyChannel: MethodChannel? = null
    private var audioChannelHandler: AudioRecorderChannel? = null
    private var launchedFromDaily = false
    private var launchedFromFollowups = false
    private var pendingLink: String? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        readLaunch(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readLaunch(intent)
        if (launchedFromDaily) { launchedFromDaily = false; dailyChannel?.invokeMethod("openDaily", null) }
        if (launchedFromFollowups) { launchedFromFollowups = false; dailyChannel?.invokeMethod("openFollowups", null) }
        pendingLink?.let { link -> pendingLink = null; dailyChannel?.invokeMethod("openLink", link) }
    }

    private fun readLaunch(i: Intent?) {
        if (i == null) return
        if (i.getBooleanExtra("openDaily", false)) launchedFromDaily = true
        if (i.getBooleanExtra("openFollowups", false)) launchedFromFollowups = true
        if (i.action == Intent.ACTION_VIEW) i.dataString?.let { pendingLink = it }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 2202) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED
            audioChannelHandler?.onPermissionResult(granted)
            return
        }
        if (requestCode != 2201) return
        val r = permissionResult ?: return
        permissionResult = null
        DailyFortune.schedule(this)
        FollowupReminders.schedule(this)
        r.success(DailyFortune.hasPermission(this))
    }

    // 語音朗讀：獨立通道，不受檔案選擇的 pending 鎖影響
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsChannel: MethodChannel? = null
    private val ttsWaiting = mutableListOf<Pair<(TextToSpeech) -> Unit, MethodChannel.Result>>()

    private fun withTts(result: MethodChannel.Result, action: (TextToSpeech) -> Unit) {
        val engine = tts
        if (engine != null && ttsReady) { action(engine); return }
        ttsWaiting.add(action to result)
        if (engine != null) return
        tts = TextToSpeech(this) { status ->
            val waiting = ttsWaiting.toList(); ttsWaiting.clear()
            if (status == TextToSpeech.SUCCESS) {
                ttsReady = true
                tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(id: String?) {}
                    override fun onDone(id: String?) { if (id == "ziwei-last") runOnUiThread { ttsChannel?.invokeMethod("onDone", null) } }
                    @Deprecated("Deprecated in Java")
                    override fun onError(id: String?) { runOnUiThread { ttsChannel?.invokeMethod("onDone", null) } }
                    override fun onStop(id: String?, interrupted: Boolean) { runOnUiThread { ttsChannel?.invokeMethod("onDone", null) } }
                })
                waiting.forEach { (a, r) -> try { a(tts!!) } catch (e: Exception) { r.error("tts", e.message, null) } }
            } else {
                tts?.shutdown(); tts = null
                waiting.forEach { (_, r) -> r.error("tts", "此裝置沒有可用的文字轉語音引擎", null) }
            }
        }
    }

    /// 依句讀切段，每段不超過引擎上限
    private fun ttsChunks(text: String, max: Int): List<String> {
        val out = mutableListOf<String>(); val sb = StringBuilder()
        for (ch in text) {
            sb.append(ch)
            if ((ch in "。！？；\n" && sb.length > 80) || sb.length >= max) { out.add(sb.toString()); sb.clear() }
        }
        if (sb.isNotBlank()) out.add(sb.toString())
        return out.filter { it.isNotBlank() }
    }

    override fun onDestroy() {
        audioChannelHandler?.dispose()
        audioChannelHandler = null
        tts?.shutdown(); tts = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        SecureCredentials.register(this, engine.dartExecutor.binaryMessenger)
        audioChannelHandler = AudioRecorderChannel(this).also { h ->
            MethodChannel(engine.dartExecutor.binaryMessenger, "tw.dageng.ziwei/audio").setMethodCallHandler(h)
        }
        ttsChannel = MethodChannel(engine.dartExecutor.binaryMessenger, "tw.dageng.ziwei/tts").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val lang = call.argument<String>("language") ?: "zh-TW"
                        val rate = (call.argument<Double>("rate") ?: 1.0).toFloat()
                        val pitch = (call.argument<Double>("pitch") ?: 1.0).toFloat()
                        withTts(result) { engine ->
                            val ok = listOf(lang, "zh-TW", "zh-CN", "zh").any { tag ->
                                engine.setLanguage(Locale.forLanguageTag(tag)) >= TextToSpeech.LANG_AVAILABLE
                            }
                            if (!ok) { result.error("tts_lang", "裝置未安裝中文語音資料，請到系統設定 → 文字轉語音下載", null); return@withTts }
                            engine.setSpeechRate(rate)
                            engine.setPitch(pitch)
                            val chunks = ttsChunks(text, minOf(TextToSpeech.getMaxSpeechInputLength(), 3000))
                            chunks.forEachIndexed { i, c ->
                                engine.speak(c, if (i == 0) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD, null,
                                    if (i == chunks.lastIndex) "ziwei-last" else "ziwei-$i")
                            }
                            result.success(chunks.isNotEmpty())
                        }
                    }
                    "stop" -> { tts?.stop(); result.success(true) }
                    else -> result.notImplemented()
                }
            }
        }
        dailyChannel = MethodChannel(engine.dartExecutor.binaryMessenger, "tw.dageng.ziwei/daily").also { ch ->
            ch.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "save" -> {
                            @Suppress("UNCHECKED_CAST")
                            val entries = (call.argument<List<Map<String, Any?>>>("entries") ?: emptyList())
                            DailyFortune.save(this, call.argument<Boolean>("notify") ?: false,
                                call.argument<Int>("hour") ?: 7, call.argument<Int>("minute") ?: 30,
                                call.argument<String>("name") ?: "", entries)
                            result.success(DailyFortune.status(this))
                        }
                        "clear" -> { DailyFortune.clear(this); result.success(true) }
                        "status" -> result.success(DailyFortune.status(this))
                        "notifyNow" -> { DailyFortune.notifyToday(this); result.success(DailyFortune.hasPermission(this)) }
                        "saveFollowups" -> {
                            @Suppress("UNCHECKED_CAST")
                            val dates = (call.argument<List<Map<String, Any?>>>("dates") ?: emptyList())
                            FollowupReminders.save(
                                this,
                                call.argument<Boolean>("enabled") ?: false,
                                call.argument<Int>("hour") ?: 9,
                                call.argument<Int>("minute") ?: 0,
                                dates
                            )
                            result.success(FollowupReminders.status(this))
                        }
                        "followupStatus" -> result.success(FollowupReminders.status(this))
                        "notifyFollowupNow" -> {
                            FollowupReminders.notifyDue(this, test = true)
                            result.success(DailyFortune.hasPermission(this))
                        }
                        "requestPermission" -> {
                            if (DailyFortune.hasPermission(this)) { result.success(true) }
                            else if (android.os.Build.VERSION.SDK_INT >= 33) {
                                if (permissionResult != null) { result.error("busy", "正在詢問通知權限", null) }
                                else {
                                    permissionResult = result
                                    requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 2201)
                                }
                            } else result.success(true)
                        }
                        // App 啟動後問一次：是不是從通知、小工具或命盤連結點進來的
                        "launchAction" -> {
                            val out = mapOf(
                                "daily" to launchedFromDaily,
                                "followups" to launchedFromFollowups,
                                "link" to pendingLink
                            )
                            launchedFromDaily = false; launchedFromFollowups = false; pendingLink = null
                            result.success(out)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) { result.error("daily", e.message, null) }
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "tw.dageng.ziwei/device").setMethodCallHandler { call, result ->
            if (pending != null) { result.error("busy", "請先完成目前的檔案選擇", null); return@setMethodCallHandler }
            try {
                when (call.method) {
                    "timeZones" -> result.success(TimeZone.getAvailableIDs().sorted())
                    "timeZoneOffset" -> {
                        val id = call.argument<String>("zone") ?: ""
                        require(TimeZone.getAvailableIDs().contains(id)) { "不認識的 IANA 時區" }
                        val zone = TimeZone.getTimeZone(id)
                        val calendar = Calendar.getInstance(zone).apply {
                            clear(); isLenient = false
                            set(call.argument<Int>("year")!!, call.argument<Int>("month")!! - 1,
                                call.argument<Int>("day")!!, call.argument<Int>("hour")!!, call.argument<Int>("minute")!!)
                        }
                        result.success(zone.getOffset(calendar.timeInMillis) / 60000)
                    }
                    "searchCities" -> {
                        val query = call.argument<String>("query")?.trim() ?: ""
                        require(query.length in 1..200) { "請輸入城市名稱" }
                        Thread {
                            try {
                                check(Geocoder.isPresent()) { "此裝置未提供城市搜尋服務" }
                                @Suppress("DEPRECATION")
                                val addresses = Geocoder(this, Locale.TRADITIONAL_CHINESE).getFromLocationName(query, 8) ?: emptyList()
                                val rows = addresses.map { address -> mapOf(
                                    "name" to listOfNotNull(address.locality, address.adminArea, address.countryName).distinct().joinToString(" · ").ifBlank { query },
                                    "longitude" to address.longitude, "latitude" to address.latitude,
                                    "country" to (address.countryCode ?: "")) }
                                runOnUiThread { result.success(rows) }
                            } catch (e: Exception) { runOnUiThread { result.error("geocoder", e.message, null) } }
                        }.start()
                    }
                    "savePdf" -> {
                        pending = result; pendingText = call.argument<String>("text") ?: ""
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE); type = "application/pdf"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "ziwei-report.pdf")
                        }, 1105)
                    }
                    "createPdf" -> {
                        val report = call.argument<String>("text") ?: ""
                        Thread {
                            try {
                                val file = File(cacheDir, "ziwei-report-${System.currentTimeMillis()}.pdf")
                                file.outputStream().use { writePdf(report, it) }
                                runOnUiThread { result.success(file.absolutePath) }
                            } catch (e: Exception) { runOnUiThread { result.error("pdf", e.message, null) } }
                        }.start()
                    }
                    "chooseVideoFolder" -> {
                        pending = result
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                        }, 1103)
                    }
                    "chooseVideo" -> {
                        pending = result
                        pendingEpisode = call.argument<Int>("episode") ?: 0
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE); type = "video/*"
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                        }, 1104)
                    }
                    "playVideo" -> {
                        val episode = call.argument<Int>("episode") ?: 0
                        val seconds = call.argument<Int>("seconds") ?: 0
                        Thread {
                            try {
                                val uri = findVideo(episode)
                                runOnUiThread {
                                    if (uri == null) result.success(mapOf("played" to false))
                                    else {
                                        pending = result
                                        pendingText = null
                                        startActivityForResult(Intent(this, CourseVideoActivity::class.java).apply {
                                            putExtra("uri", uri.toString()); putExtra("episode", episode); putExtra("seconds", seconds)
                                        }, 1109)
                                    }
                                }
                            } catch (e: Exception) { runOnUiThread { result.error("video", e.message, null) } }
                        }.start()
                    }
                    "saveText" -> {
                        pending = result
                        pendingText = call.argument<String>("text") ?: ""
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = call.argument<String>("mime") ?: "application/json"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "ziwei-backup.json")
                        }, 1101)
                    }
                    "readBackup" -> {
                        pending = result
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            val types = if (call.argument<Boolean>("csv") == true)
                                arrayOf("text/csv", "text/plain", "text/comma-separated-values", "application/vnd.ms-excel", "application/octet-stream")
                            else arrayOf("application/json", "text/plain", "application/octet-stream")
                            putExtra(Intent.EXTRA_MIME_TYPES, types)
                        }, 1102)
                    }
                    "readXlsx" -> {
                        pending = result
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(
                                "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                                "application/octet-stream"
                            ))
                        }, 1107)
                    }
                    "readImage" -> {
                        // 他家命盤截圖：系統圖片選擇器（相簿、檔案）
                        pending = result
                        startActivityForResult(Intent.createChooser(Intent(Intent.ACTION_GET_CONTENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                        }, "選擇命盤截圖"), 1110)
                    }
                    "recognizeSpeech" -> {
                        pending = result
                        val lang = call.argument<String>("language") ?: "zh-TW"
                        val prompt = call.argument<String>("prompt") ?: "請說出出生生辰（西元/民國、月日時分、性別）"
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            val targetLang = when {
                                lang.startsWith("nan", ignoreCase = true) || lang.startsWith("zh-min", ignoreCase = true) -> "zh-TW"
                                lang.startsWith("en", ignoreCase = true) -> "en-US"
                                else -> lang
                            }
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, targetLang)
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, targetLang)
                            if (lang.startsWith("nan", ignoreCase = true) || lang.startsWith("zh-min", ignoreCase = true)) {
                                putExtra("android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES", arrayOf("nan-TW", "zh-TW", "cmn-Hant-TW"))
                            }
                            putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
                            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
                        }
                        try {
                            startActivityForResult(intent, 1106)
                        } catch (e: Exception) {
                            pending = null
                            result.error("no_speech_service", "裝置未支援語音識別服務: ${e.message}", null)
                        }
                    }
                    "biometricAvailable" -> {
                        result.success(isBiometricOrCredentialAvailable())
                    }
                    "biometricAuth" -> {
                        val reason = call.argument<String>("reason") ?: "驗證身分以解鎖紫微斗數"
                        authenticateBiometric(reason, result)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { pending = null; pendingText = null; result.error("device", e.message, null) }
        }
    }

    private fun isBiometricOrCredentialAvailable(): Boolean {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bm = getSystemService(BiometricManager::class.java)
            if (bm != null) {
                val ok = bm.canAuthenticate(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                        BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
                if (ok == BiometricManager.BIOMETRIC_SUCCESS) return true
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val bm = getSystemService(BiometricManager::class.java)
            if (bm != null && bm.canAuthenticate() == BiometricManager.BIOMETRIC_SUCCESS) return true
        }
        return km?.isDeviceSecure == true
    }

    private fun authenticateBiometric(reason: String, result: MethodChannel.Result) {
        if (authPending != null) { result.success(false); return }
        if (!isBiometricOrCredentialAvailable()) { result.success(false); return }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            var replied = false
            fun finish(ok: Boolean) {
                if (replied) return
                replied = true
                runOnUiThread { result.success(ok) }
            }
            try {
                val builder = BiometricPrompt.Builder(this)
                    .setTitle("解鎖紫微斗數")
                    .setSubtitle(reason)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    builder.setAllowedAuthenticators(
                        BiometricManager.Authenticators.BIOMETRIC_WEAK or
                            BiometricManager.Authenticators.DEVICE_CREDENTIAL
                    )
                } else {
                    @Suppress("DEPRECATION")
                    builder.setDeviceCredentialAllowed(true)
                }
                val prompt = builder.build()
                val signal = CancellationSignal()
                prompt.authenticate(signal, mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) { finish(true) }
                    override fun onAuthenticationError(code: Int, err: CharSequence?) { finish(false) }
                    override fun onAuthenticationFailed() { /* 系統允許重試，待成功或取消 */ }
                })
                return
            } catch (_: Exception) {
                finish(false)
                return
            }
        }
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        @Suppress("DEPRECATION")
        val intent = km?.createConfirmDeviceCredentialIntent("解鎖紫微斗數", reason)
        if (intent == null) { result.success(false); return }
        authPending = result
        @Suppress("DEPRECATION")
        startActivityForResult(intent, 1108)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 1108) {
            val cb = authPending ?: return
            authPending = null
            cb.success(resultCode == Activity.RESULT_OK)
            return
        }
        if (requestCode == 1109) {
            val cb = pending ?: return
            pending = null; pendingText = null
            val sec = data?.getIntExtra("positionSeconds", 0) ?: 0
            val wantNote = data?.getBooleanExtra("wantNote", false) ?: false
            cb.success(mapOf("played" to true, "seconds" to sec, "wantNote" to wantNote))
            return
        }
        if (requestCode !in 1101..1107 && requestCode != 1110) return
        val callback = pending ?: return
        val text = pendingText
        pending = null; pendingText = null
        if (requestCode == 1106) {
            if (resultCode == Activity.RESULT_OK && data != null) {
                val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                val speechText = matches?.firstOrNull() ?: ""
                callback.success(speechText)
            } else {
                callback.success("")
            }
            return
        }
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            callback.success(if (requestCode == 1102 || requestCode == 1107 || requestCode == 1110) null else false); return
        }
        try {
            val uri = data.data!!
            if (requestCode == 1105) {
                Thread {
                    try {
                        val stream = contentResolver.openOutputStream(uri, "wt") ?: error("無法建立 PDF")
                        stream.use { writePdf(text ?: "", it) }
                        runOnUiThread { callback.success(true) }
                    } catch (e: Exception) { runOnUiThread { callback.error("pdf", e.message, null) } }
                }.start()
                return
            }
            if (requestCode == 1103 || requestCode == 1104) {
                contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                videos.edit().putString(if (requestCode == 1103) "folder" else "video-$pendingEpisode", uri.toString()).apply()
                callback.success(true)
                return
            }
            Thread {
                try {
                    if (requestCode == 1101) {
                        val stream = contentResolver.openOutputStream(uri, "wt") ?: error("無法開啟目的檔案")
                        stream.use { it.write((text ?: "").toByteArray(Charsets.UTF_8)) }
                        runOnUiThread { callback.success(true) }
                    } else if (requestCode == 1110) {
                        val stream = contentResolver.openInputStream(uri) ?: error("無法讀取圖片")
                        val bytes = ByteArrayOutputStream()
                        stream.use { input ->
                            val buffer = ByteArray(8192)
                            while (true) {
                                val n = input.read(buffer); if (n < 0) break
                                if (bytes.size() + n > 25 * 1024 * 1024) error("圖片超過 25 MB")
                                bytes.write(buffer, 0, n)
                            }
                        }
                        val raw = bytes.toByteArray()
                        runOnUiThread { callback.success(raw) }
                    } else if (requestCode == 1107) {
                        val stream = contentResolver.openInputStream(uri) ?: error("無法讀取 Excel 檔")
                        val bytes = ByteArrayOutputStream()
                        stream.use { input ->
                            val buffer = ByteArray(8192)
                            while (true) {
                                val n = input.read(buffer); if (n < 0) break
                                if (bytes.size() + n > 10 * 1024 * 1024) error(".xlsx 檔案超過 10 MB")
                                bytes.write(buffer, 0, n)
                            }
                        }
                        val raw = bytes.toByteArray()
                        runOnUiThread { callback.success(raw) }
                    } else {
                        val stream = contentResolver.openInputStream(uri) ?: error("無法讀取備份")
                        val bytes = ByteArrayOutputStream()
                        stream.use { input ->
                            val buffer = ByteArray(8192)
                            while (true) {
                                val n = input.read(buffer); if (n < 0) break
                                if (bytes.size() + n > 20 * 1024 * 1024) error("備份超過 20 MB")
                                bytes.write(buffer, 0, n)
                            }
                        }
                        val restored = bytes.toString("UTF-8")
                        runOnUiThread { callback.success(restored) }
                    }
                } catch (e: Exception) { runOnUiThread { callback.error("file", e.message, null) } }
            }.start()
        } catch (e: Exception) { callback.error("file", e.message, null) }
    }

    private fun findVideo(episode: Int): Uri? {
        val single = videos.getString("video-$episode", null)
        if (single != null) {
            val uri = Uri.parse(single)
            try {
                contentResolver.openAssetFileDescriptor(uri, "r")?.use { return uri }
            } catch (_: Exception) {
                videos.edit().remove("video-$episode").apply()
            }
        }
        val root = videos.getString("folder", null)?.let(Uri::parse) ?: return null
        val parent = DocumentsContract.getTreeDocumentId(root)
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(root, parent)
        contentResolver.query(children, arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)?.use { cursor ->
            val pattern = Regex("^0?${episode}[_\\s-].*\\.(mp4|m4v|mov|mkv|webm)$", RegexOption.IGNORE_CASE)
            while (cursor.moveToNext()) {
                if (pattern.matches(cursor.getString(1))) return DocumentsContract.buildDocumentUriUsingTree(root, cursor.getString(0))
            }
        }
        return null
    }

    private fun writePdf(text: String, stream: OutputStream) {
        require(text.length <= 2_000_000) { "報告過長" }
        val doc = PdfDocument()
        val bodyPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = 11.5f
            color = android.graphics.Color.rgb(31, 26, 23)
            typeface = Typeface.create("sans-serif", Typeface.NORMAL)
        }
        val titlePaint = Paint(bodyPaint).apply {
            textSize = 16f
            typeface = Typeface.create("sans-serif", Typeface.BOLD)
        }
        val headingPaint = Paint(bodyPaint).apply {
            textSize = 13f
            color = android.graphics.Color.rgb(107, 78, 46)
            typeface = Typeface.create("sans-serif", Typeface.BOLD)
        }
        val rulePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = android.graphics.Color.rgb(212, 198, 178)
            strokeWidth = 0.8f
        }
        val footerPaint = Paint(bodyPaint).apply {
            textSize = 9f
            color = android.graphics.Color.rgb(110, 104, 96)
        }
        val paragraphs = text.replace("\r\n", "\n").split('\n')
        val docTitle = paragraphs.firstOrNull { it.trim().isNotEmpty() }?.trim()?.take(28) ?: "紫微斗數報告"
        val noStartPunct = "，。、；：！？）》」』】.,;:!?)]}"
        var pageNumber = 1
        var page = doc.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber).create())
        var y = 48f
        fun finishPage() {
            page.canvas.drawLine(40f, 796f, 555f, 796f, rulePaint)
            page.canvas.drawText("$docTitle · 第 $pageNumber 頁", 40f, 814f, footerPaint)
            doc.finishPage(page)
        }
        fun nextPage() {
            finishPage(); pageNumber++
            require(pageNumber <= 1000) { "報告頁數過多" }
            page = doc.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber).create())
            y = 48f
        }
        fun drawWrapped(raw: String, paint: Paint, lineHeight: Float) {
            var line = raw
            do {
                if (y > 780f) nextPage()
                var count = if (line.isEmpty()) 0 else paint.breakText(line, true, 515f, null).coerceAtLeast(1)
                if (count < line.length && count > 1 && Character.isHighSurrogate(line[count - 1])) count--
                if (count < line.length && count > 2 && noStartPunct.indexOf(line[count]) >= 0) count--
                page.canvas.drawText(line.substring(0, count), 40f, y, paint)
                y += lineHeight
                line = line.substring(count)
            } while (line.isNotEmpty())
        }
        try {
            var seenTitle = false
            for (paragraph in paragraphs) {
                val trimmed = paragraph.trim()
                if (trimmed.isEmpty()) {
                    if (y > 54f) y += 8f
                    continue
                }
                if (!seenTitle) {
                    seenTitle = true
                    drawWrapped(trimmed, titlePaint, 22f)
                    page.canvas.drawLine(40f, y - 4f, 555f, y - 4f, rulePaint)
                    y += 8f
                    continue
                }
                if (Regex("^[─━\\-=]{4,}$").matches(trimmed)) {
                    if (y > 775f) nextPage()
                    page.canvas.drawLine(40f, y - 4f, 555f, y - 4f, rulePaint)
                    y += 10f
                    continue
                }
                val isHeading = trimmed.startsWith("【") && trimmed.contains("】") || trimmed.startsWith("===")
                if (isHeading) {
                    // 章節標題防孤行：距頁底空間不足時先換頁
                    if (y > 710f) nextPage()
                    else if (y > 56f) y += 10f
                    drawWrapped(trimmed, headingPaint, 20f)
                    page.canvas.drawLine(40f, y - 5f, 555f, y - 5f, rulePaint)
                    y += 4f
                    continue
                }
                drawWrapped(paragraph, bodyPaint, 17.5f)
            }
            finishPage(); doc.writeTo(stream)
        } finally { doc.close() }
    }
}
