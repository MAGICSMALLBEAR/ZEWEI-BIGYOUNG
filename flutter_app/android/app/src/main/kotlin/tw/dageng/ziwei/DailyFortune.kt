package tw.dageng.ziwei

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

/**
 * 每日流日提醒與桌面小工具。
 *
 * 流日內容由 Dart（lib/daily_brief.dart）一次算好未來 60 天，經 MethodChannel 存進
 * SharedPreferences；這裡只負責「每天定時取出今天那一則」：
 *   - AlarmManager 每天在使用者設定的時間喚醒 [DailyFortuneReceiver]，發通知並排下一次
 *   - 開機、App 更新後重新排程
 *   - 桌面小工具 [DailyFortuneWidget] 顯示今天那一則，每小時與每次推送資料時更新
 * 超過 60 天沒開 App 時資料用完，通知與小工具會提示打開 App 更新。
 */
object DailyFortune {
    const val PREFS = "daily-fortune"
    const val CHANNEL_ID = "daily-fortune"
    const val ACTION_FIRE = "tw.dageng.ziwei.DAILY_FORTUNE"
    private const val NOTIFY_ID = 4201

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun dateKey(cal: Calendar = Calendar.getInstance()): String =
        String.format(Locale.US, "%04d-%02d-%02d",
            cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))

    /** Dart 推送：通知開關、時間、對象名稱與未來數十天的內容 */
    fun save(c: Context, notify: Boolean, hour: Int, minute: Int, name: String, entries: List<Map<String, Any?>>) {
        val arr = JSONArray()
        for (e in entries) arr.put(JSONObject(e))
        prefs(c).edit()
            .putBoolean("notify", notify)
            .putInt("hour", hour.coerceIn(0, 23))
            .putInt("minute", minute.coerceIn(0, 59))
            .putString("name", name)
            .putString("entries", arr.toString())
            .apply()
        schedule(c)
        refreshWidgets(c)
    }

    fun clear(c: Context) {
        prefs(c).edit().clear().apply()
        cancel(c)
        refreshWidgets(c)
    }

    fun status(c: Context): Map<String, Any?> {
        val p = prefs(c)
        val entries = try { JSONArray(p.getString("entries", "[]")) } catch (_: Exception) { JSONArray() }
        val last = if (entries.length() > 0) entries.getJSONObject(entries.length() - 1).optString("date") else ""
        return mapOf(
            "notify" to p.getBoolean("notify", false),
            "hour" to p.getInt("hour", 7),
            "minute" to p.getInt("minute", 30),
            "name" to p.getString("name", ""),
            "days" to entries.length(),
            "lastDate" to last,
            "permission" to hasPermission(c),
        )
    }

    /** 今天那一則：標題、內文；沒有資料時回 null */
    fun today(c: Context): Pair<String, String>? {
        val key = dateKey()
        val arr = try { JSONArray(prefs(c).getString("entries", "[]")) } catch (_: Exception) { return null }
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            if (o.optString("date") == key) return o.optString("title") to o.optString("body")
        }
        return null
    }

    fun hasData(c: Context): Boolean = (prefs(c).getString("entries", null) ?: "[]") != "[]"

    fun hasPermission(c: Context): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        return c.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    }

    private fun nm(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun fireIntent(c: Context): PendingIntent =
        PendingIntent.getBroadcast(c, 0, Intent(c, DailyFortuneReceiver::class.java).setAction(ACTION_FIRE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun openAppIntent(c: Context): PendingIntent =
        PendingIntent.getActivity(c, 1, Intent(c, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("openDaily", true)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun cancel(c: Context) {
        (c.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(fireIntent(c))
    }

    /** 排下一次提醒（不需要精確鬧鐘權限；系統省電時可能晚幾分鐘） */
    fun schedule(c: Context) {
        val p = prefs(c)
        cancel(c)
        if (!p.getBoolean("notify", false)) return
        val next = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, p.getInt("hour", 7))
            set(Calendar.MINUTE, p.getInt("minute", 30))
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis() + 1000) add(Calendar.DAY_OF_MONTH, 1)
        }
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= 23) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, fireIntent(c))
        else am.set(AlarmManager.RTC_WAKEUP, next.timeInMillis, fireIntent(c))
    }

    fun ensureChannel(c: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val m = nm(c)
        if (m.getNotificationChannel(CHANNEL_ID) == null) {
            m.createNotificationChannel(NotificationChannel(CHANNEL_ID, "每日流日運勢", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "每天早上提醒今日流日四化與宜忌"
            })
        }
    }

    fun notifyToday(c: Context) {
        if (!hasPermission(c)) return
        ensureChannel(c)
        val (title, body) = today(c) ?: ("今日流日運勢" to "已超過預先算好的天數，打開 App 即可更新。")
        val name = prefs(c).getString("name", "") ?: ""
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(c, CHANNEL_ID)
        else android.app.Notification.Builder(c)
        val n = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body.lineSequence().drop(1).firstOrNull() ?: body)
            .setStyle(android.app.Notification.BigTextStyle().bigText(body))
            .setSubText(if (name.isEmpty()) null else name)
            .setContentIntent(openAppIntent(c))
            .setAutoCancel(true)
            .build()
        nm(c).notify(NOTIFY_ID, n)
    }

    fun refreshWidgets(c: Context) {
        val mgr = AppWidgetManager.getInstance(c)
        val ids = mgr.getAppWidgetIds(ComponentName(c, DailyFortuneWidget::class.java))
        if (ids.isNotEmpty()) DailyFortuneWidget.render(c, mgr, ids)
    }
}

class DailyFortuneReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            DailyFortune.ACTION_FIRE -> {
                DailyFortune.notifyToday(context)
                DailyFortune.schedule(context)
                DailyFortune.refreshWidgets(context)
            }
            FollowupReminders.ACTION_FIRE -> {
                FollowupReminders.notifyDue(context)
                FollowupReminders.schedule(context)
            }
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> {
                DailyFortune.schedule(context)
                DailyFortune.refreshWidgets(context)
                FollowupReminders.schedule(context)
            }
        }
    }
}

/**
 * 待回驗清單的背景推播通知（與每日流日提醒獨立通道，僅使用不含個資的通用標題）。
 * Dart 傳入排序好的到期日與筆數清單；這裡排定最近一筆鬧鐘，觸發後自動排下一筆。
 */
object FollowupReminders {
    const val PREFS = "followup-reminders"
    const val CHANNEL_ID = "followup-reminders"
    const val ACTION_FIRE = "tw.dageng.ziwei.FOLLOWUP_REMINDER"
    private const val NOTIFY_ID = 4202

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun nm(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun save(c: Context, enabled: Boolean, hour: Int, minute: Int, dates: List<Map<String, Any?>>) {
        val arr = JSONArray()
        for (d in dates) arr.put(JSONObject(d))
        prefs(c).edit()
            .putBoolean("enabled", enabled)
            .putInt("hour", hour.coerceIn(0, 23))
            .putInt("minute", minute.coerceIn(0, 59))
            .putString("dates", arr.toString())
            .apply()
        schedule(c)
    }

    fun status(c: Context): Map<String, Any?> {
        val p = prefs(c)
        val arr = try { JSONArray(p.getString("dates", "[]")) } catch (_: Exception) { JSONArray() }
        val next = findNext(c)?.first ?: ""
        return mapOf(
            "enabled" to p.getBoolean("enabled", false),
            "hour" to p.getInt("hour", 9),
            "minute" to p.getInt("minute", 0),
            "scheduled" to arr.length(),
            "nextDate" to next,
            "permission" to DailyFortune.hasPermission(c),
        )
    }

    private fun fireIntent(c: Context): PendingIntent =
        PendingIntent.getBroadcast(
            c, 2, Intent(c, DailyFortuneReceiver::class.java).setAction(ACTION_FIRE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    private fun openFollowupsIntent(c: Context): PendingIntent =
        PendingIntent.getActivity(
            c, 3, Intent(c, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("openFollowups", true)
            }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    fun cancel(c: Context) {
        (c.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(fireIntent(c))
    }

    private fun parseFireTime(date: String, hour: Int, minute: Int): Long? {
        val parts = date.split("-").mapNotNull { it.toIntOrNull() }
        if (parts.size != 3) return null
        return Calendar.getInstance().apply {
            set(parts[0], parts[1] - 1, parts[2], hour, minute, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private fun findNext(c: Context): Pair<String, Long>? {
        val p = prefs(c)
        val hour = p.getInt("hour", 9)
        val minute = p.getInt("minute", 0)
        val arr = try { JSONArray(p.getString("dates", "[]")) } catch (_: Exception) { return null }
        val now = System.currentTimeMillis() + 1000
        var best: Pair<String, Long>? = null
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val date = o.optString("date")
            val ms = parseFireTime(date, hour, minute) ?: continue
            if (ms > now && (best == null || ms < best.second)) {
                best = date to ms
            }
        }
        return best
    }

    fun schedule(c: Context) {
        cancel(c)
        if (!prefs(c).getBoolean("enabled", false)) return
        val next = findNext(c) ?: return
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= 23) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.second, fireIntent(c))
        } else {
            am.set(AlarmManager.RTC_WAKEUP, next.second, fireIntent(c))
        }
    }

    private fun ensureChannel(c: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val m = nm(c)
        if (m.getNotificationChannel(CHANNEL_ID) == null) {
            m.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "待回驗提醒", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "事件與 AI 快照回驗日期到期時發送通用標題提醒（不含命盤個資）"
                }
            )
        }
    }

    fun notifyDue(c: Context, test: Boolean = false) {
        if (!DailyFortune.hasPermission(c)) return
        ensureChannel(c)
        val today = DailyFortune.dateKey()
        val arr = try { JSONArray(prefs(c).getString("dates", "[]")) } catch (_: Exception) { JSONArray() }
        var title = "紫微斗數回驗提醒"
        var body = if (test) "這是回驗待辦測試通知（使用通用標題，不含命盤姓名或筆記）。" else "今天有待回驗項目到期，開啟 App 查看並記錄應驗結果。"
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            if (o.optString("date") == today) {
                title = o.optString("title", title)
                body = o.optString("body", body)
                break
            }
        }
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(c, CHANNEL_ID)
        else android.app.Notification.Builder(c)
        val n = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(android.app.Notification.BigTextStyle().bigText(body))
            .setContentIntent(openFollowupsIntent(c))
            .setAutoCancel(true)
            .build()
        nm(c).notify(NOTIFY_ID, n)
    }
}

class DailyFortuneWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context, manager, ids)

    companion object {
        fun render(c: Context, manager: AppWidgetManager, ids: IntArray) {
            val today = DailyFortune.today(c)
            val (title, body) = today ?: if (DailyFortune.hasData(c))
                ("今日流日運勢" to "預先算好的天數已用完，打開 App 即可更新。")
            else ("今日流日運勢" to "在 App「我的 → 每日運勢提醒」選一張命盤後就會顯示。")
            val name = c.getSharedPreferences(DailyFortune.PREFS, Context.MODE_PRIVATE).getString("name", "") ?: ""
            for (id in ids) {
                val v = RemoteViews(c.packageName, R.layout.widget_daily)
                v.setTextViewText(R.id.daily_title, title)
                v.setTextViewText(R.id.daily_body, body)
                v.setTextViewText(R.id.daily_name, name)
                v.setOnClickPendingIntent(R.id.daily_root, DailyFortune.openAppIntent(c))
                manager.updateAppWidget(id, v)
            }
        }
    }
}
