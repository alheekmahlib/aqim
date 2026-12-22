package com.alheekmah.aqimApp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** يعيد تسليح منبّهات الأذان بعد الإقلاع أو منح إذن المنبّهات الدقيقة. */
class AdhanRearmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AdhanAlarms.rearm(context)
    }
}
