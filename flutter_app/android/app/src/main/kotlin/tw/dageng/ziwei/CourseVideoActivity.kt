package tw.dageng.ziwei

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.net.Uri
import android.widget.VideoView
import android.widget.MediaController
import android.widget.LinearLayout
import android.widget.Button
import android.widget.TextView
import android.widget.Toast

class CourseVideoActivity: Activity() {
    private lateinit var video: VideoView
    private var position = 0
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val seconds = intent.getIntExtra("seconds", 0).coerceAtLeast(0)
        position = savedInstanceState?.getInt("position") ?: seconds * 1000
        val layout = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setBackgroundColor(0xff111111.toInt()) }
        val bar = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        bar.addView(Button(this).apply { text = "返回課程"; setOnClickListener { closeWithResult(false) } })
        bar.addView(Button(this).apply { text = "⏱ 記一筆"; setOnClickListener { closeWithResult(true) } })
        layout.addView(bar)
        layout.addView(TextView(this).apply {
            text = "影片 ${intent.getIntExtra("episode", 0)} · ${seconds / 60}:${(seconds % 60).toString().padStart(2, '0')}"
            setTextColor(0xffffffff.toInt()); setPadding(16, 8, 16, 8)
        })
        video = VideoView(this)
        layout.addView(video, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(layout)
        val controller = MediaController(this); controller.setAnchorView(video)
        video.setMediaController(controller)
        video.setOnPreparedListener { media ->
            video.seekTo(position.coerceAtMost((media.duration - 1).coerceAtLeast(0)))
            video.start(); controller.show(3000)
        }
        video.setOnErrorListener { _, _, _ -> Toast.makeText(this, "無法播放這部影片，請確認檔案格式與讀取權限", Toast.LENGTH_LONG).show(); closeWithResult(false); true }
        video.setVideoURI(Uri.parse(intent.getStringExtra("uri")))
    }
    private fun closeWithResult(wantNote: Boolean) {
        val ms = if (::video.isInitialized && video.currentPosition > 0) video.currentPosition else position
        setResult(Activity.RESULT_OK, Intent().apply {
            putExtra("positionSeconds", (ms / 1000).coerceAtLeast(0))
            putExtra("wantNote", wantNote)
        })
        finish()
    }
    override fun onBackPressed() { closeWithResult(false) }
    override fun onPause() { position = video.currentPosition; video.pause(); super.onPause() }
    override fun onResume() { super.onResume(); if (::video.isInitialized && position > 0) { video.seekTo(position); video.start() } }
    override fun onSaveInstanceState(outState: Bundle) { outState.putInt("position", video.currentPosition); super.onSaveInstanceState(outState) }
    override fun onDestroy() { if (::video.isInitialized) video.stopPlayback(); super.onDestroy() }
}
