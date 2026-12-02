package com.rokkha.rokkha_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class RokkhaBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_BOOT_COMPLETED) return
        val prefs = context.getSharedPreferences(
            RokkhaShakeService.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val wasEnabled = prefs.getBoolean(RokkhaShakeService.KEY_ENABLED, false)
        if (!wasEnabled) return

        val svcIntent = Intent(context, RokkhaShakeService::class.java).apply {
            action = RokkhaShakeService.ACTION_START
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(svcIntent)
        } else {
            context.startService(svcIntent)
        }
    }
}
