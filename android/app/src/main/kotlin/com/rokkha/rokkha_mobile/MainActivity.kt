package com.rokkha.rokkha_mobile

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.rokkha.rokkha_mobile/sos_bg"
    private var methodChannel: MethodChannel? = null

    private val sosReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                RokkhaShakeService.BROADCAST_SOS_TRIGGERED -> {
                    val source = intent.getStringExtra("trigger_source") ?: "android_bg_shake"
                    val clientId = intent.getStringExtra("client_id")
                    methodChannel?.invokeMethod(
                        "onBackgroundSosTriggered",
                        mapOf("trigger_source" to source, "client_id" to clientId)
                    )
                }
                RokkhaShakeService.BROADCAST_SERVICE_STOPPED -> {
                    methodChannel?.invokeMethod("onBackgroundServiceStopped", null)
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences(RokkhaShakeService.PREFS_NAME, Context.MODE_PRIVATE)
            when (call.method) {
                "startBackgroundShakeService" -> {
                    val threshold = (call.argument<Double>("threshold") ?: 15.0).toFloat()
                    val countdown = call.argument<Int>("countdownSeconds") ?: 5
                    val apiBaseUrl = call.argument<String>("apiBaseUrl")
                    val authToken = call.argument<String>("authToken")
                    prefs.edit().apply {
                        putBoolean(RokkhaShakeService.KEY_ENABLED, true)
                        putFloat(RokkhaShakeService.KEY_THRESHOLD, threshold)
                        putInt(RokkhaShakeService.KEY_COUNTDOWN_SEC, countdown)
                        if (apiBaseUrl != null) putString(RokkhaShakeService.KEY_API_BASE_URL, apiBaseUrl)
                        if (authToken != null) putString(RokkhaShakeService.KEY_AUTH_TOKEN, authToken)
                        apply()
                    }
                    val intent = Intent(this, RokkhaShakeService::class.java).apply {
                        action = RokkhaShakeService.ACTION_START
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }
                "stopBackgroundShakeService" -> {
                    prefs.edit().putBoolean(RokkhaShakeService.KEY_ENABLED, false).apply()
                    stopService(Intent(this, RokkhaShakeService::class.java))
                    result.success(true)
                }
                "updateShakeConfig" -> {
                    val threshold = (call.argument<Double>("threshold") ?: 15.0).toFloat()
                    val countdown = call.argument<Int>("countdownSeconds") ?: 5
                    val apiBaseUrl = call.argument<String>("apiBaseUrl")
                    val authToken = call.argument<String>("authToken")
                    prefs.edit().apply {
                        putFloat(RokkhaShakeService.KEY_THRESHOLD, threshold)
                        putInt(RokkhaShakeService.KEY_COUNTDOWN_SEC, countdown)
                        if (apiBaseUrl != null) putString(RokkhaShakeService.KEY_API_BASE_URL, apiBaseUrl)
                        if (authToken != null) putString(RokkhaShakeService.KEY_AUTH_TOKEN, authToken)
                        apply()
                    }
                    if (RokkhaShakeService.isRunning) {
                        startService(Intent(this, RokkhaShakeService::class.java).apply {
                            action = RokkhaShakeService.ACTION_UPDATE_CONFIG
                        })
                    }
                    result.success(true)
                }
                "isBackgroundServiceRunning" -> {
                    result.success(RokkhaShakeService.isRunning)
                }
                "hasNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    } else {
                        result.success(true)
                    }
                }
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            901
                        )
                    }
                    result.success(true)
                }
                "isIgnoringBatteryOptimizations" -> {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isIgnoringBatteryOptimizations(packageName))
                }
                "openBatteryOptimizationSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(intent)
                    } catch (_: Exception) {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        val filter = IntentFilter().apply {
            addAction(RokkhaShakeService.BROADCAST_SOS_TRIGGERED)
            addAction(RokkhaShakeService.BROADCAST_SERVICE_STOPPED)
        }
        ContextCompat.registerReceiver(
            this,
            sosReceiver,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(sosReceiver)
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
