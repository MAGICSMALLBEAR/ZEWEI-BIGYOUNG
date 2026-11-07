package tw.dageng.ziwei

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.Activity
import android.content.Intent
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

class MainActivity: FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var pendingText: String? = null
    private var pendingEpisode: Int = 0
    private val videos by lazy { getSharedPreferences("course-videos", MODE_PRIVATE) }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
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
                                    if (uri == null) result.success(false)
                                    else {
                                        startActivity(Intent(this, CourseVideoActivity::class.java).apply {
                                            putExtra("uri", uri.toString()); putExtra("episode", episode); putExtra("seconds", seconds)
                                        })
                                        result.success(true)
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
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain", "application/octet-stream"))
                        }, 1102)
                    }
                    "recognizeSpeech" -> {
                        pending = result
                        val lang = call.argument<String>("language") ?: "zh-TW"
                        val prompt = call.argument<String>("prompt") ?: "請說出出生生辰（西元/民國、月日時分、性別）"
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
                            putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
                        }
                        try {
                            startActivityForResult(intent, 1106)
                        } catch (e: Exception) {
                            pending = null
                            result.error("no_speech_service", "裝置未支援語音識別服務: ${e.message}", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { pending = null; pendingText = null; result.error("device", e.message, null) }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode !in 1101..1106) return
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
            callback.success(if (requestCode == 1102) null else false); return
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
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 12f; typeface = Typeface.create("sans-serif", Typeface.NORMAL) }
        var pageNumber = 1
        var page = doc.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber).create())
        var y = 48f
        fun finishPage() {
            val footer = Paint(paint).apply { textSize = 9f }
            page.canvas.drawText("紫微斗數主題報告 · 第 $pageNumber 頁", 40f, 816f, footer)
            doc.finishPage(page)
        }
        try {
            for (paragraph in text.split('\n')) {
                var line = paragraph
                do {
                    if (y > 782f) {
                        finishPage(); pageNumber++
                        require(pageNumber <= 1000) { "報告頁數過多" }
                        page = doc.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber).create()); y = 48f
                    }
                    var count = if (line.isEmpty()) 0 else paint.breakText(line, true, 515f, null).coerceAtLeast(1)
                    if (count < line.length && count > 1 && Character.isHighSurrogate(line[count - 1])) count--
                    page.canvas.drawText(line.substring(0, count), 40f, y, paint)
                    y += 18f
                    line = line.substring(count)
                } while (line.isNotEmpty())
            }
            finishPage(); doc.writeTo(stream)
        } finally { doc.close() }
    }
}
