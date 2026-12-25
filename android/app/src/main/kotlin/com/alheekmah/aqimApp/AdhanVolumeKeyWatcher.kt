package com.alheekmah.aqimApp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.Looper

/**
 * يلتقط ضغط زري الصوت أثناء الأذان خارج واجهة التطبيق (شاشة القفل،
 * الشاشة المطفأة، تطبيق آخر)، حيث لا يصل onKeyDown إلى MainActivity.
 *
 * - جلسة وسائط بمزوّد صوت بعيد: يوجّه إليها النظام الضغطة نفسها، فتعمل
 *   حتى عند أقصى الصوت أو أدناه ودون تغيير مستواه.
 * - بث تغيّر الصوت احتياط: إذا كان التطبيق الظاهر يخصص الأزرار لقناة
 *   نشطة تجاوز النظام الجلسة وعدّل القناة مباشرة.
 */
class AdhanVolumeKeyWatcher(
    private val context: Context,
    private val onPressed: () -> Unit
) {

    private companion object {
        const val VOLUME_CHANGED = "android.media.VOLUME_CHANGED_ACTION"
        const val EXTRA_STREAM = "android.media.EXTRA_VOLUME_STREAM_TYPE"
        const val EXTRA_VALUE = "android.media.EXTRA_VOLUME_STREAM_VALUE"
        const val EXTRA_PREVIOUS = "android.media.EXTRA_PREV_VOLUME_STREAM_VALUE"
    }

    private var session: MediaSession? = null
    private var receiver: BroadcastReceiver? = null

    /** [stream]: القناة التي يُسمع عليها الأذان. لا أثر له والميزة معطلة. */
    fun arm(stream: Int) {
        disarm()
        if (!AdhanStopGestures.volumeEnabled(context)) return
        armSession()
        armReceiver(stream)
    }

    fun disarm() {
        session?.release()
        session = null
        receiver?.let { context.unregisterReceiver(it) }
        receiver = null
    }

    private fun armSession() {
        val provider = object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 100, 50) {
            override fun onAdjustVolume(direction: Int) {
                // الصفر إفلات الزر لا ضغطه.
                if (direction != 0) firePressed()
            }
        }
        session = MediaSession(context, "AqimAdhan").apply {
            // لا يسلّم النظام أحداث مزوّد الصوت لجلسة بلا Callback.
            setCallback(object : MediaSession.Callback() {}, Handler(Looper.getMainLooper()))
            setPlaybackToRemote(provider)
            setPlaybackState(
                PlaybackState.Builder()
                    .setState(PlaybackState.STATE_PLAYING, 0L, 1f)
                    .build()
            )
            isActive = true
        }
    }

    private fun armReceiver(stream: Int) {
        val volumeReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.getIntExtra(EXTRA_STREAM, -1) != stream) return
                val value = intent.getIntExtra(EXTRA_VALUE, -1)
                if (value != intent.getIntExtra(EXTRA_PREVIOUS, value)) firePressed()
            }
        }
        val filter = IntentFilter(VOLUME_CHANGED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(volumeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(volumeReceiver, filter)
        }
        receiver = volumeReceiver
    }

    private fun firePressed() {
        // قد يصل المساران معًا؛ الأول وحده يُنفَّذ.
        if (session == null) return
        disarm()
        onPressed()
    }
}
