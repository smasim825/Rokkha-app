package com.rokkha.rokkha_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.sqrt

class RokkhaShakeService : Service(), SensorEventListener {

    companion object {
        const val PREFS_NAME = "rokkha_bg_sos_prefs"
        const val KEY_ENABLED = "bg_shake_enabled"
        const val KEY_THRESHOLD = "shake_threshold"
        const val KEY_COUNTDOWN_SEC = "countdown_seconds"
        const val KEY_API_BASE_URL = "api_base_url"
        const val KEY_AUTH_TOKEN = "auth_token"

        const val CHANNEL_PROTECTION_ID = "rokkha_bg_protection"
        const val CHANNEL_SOS_COUNTDOWN_ID = "rokkha_sos_countdown"
        const val NOTIF_PROTECTION_ID = 4101
        const val NOTIF_COUNTDOWN_ID = 4102

        const val ACTION_START = "com.rokkha.rokkha_mobile.ACTION_START_BG"
        const val ACTION_STOP = "com.rokkha.rokkha_mobile.ACTION_STOP_BG"
        const val ACTION_UPDATE_CONFIG = "com.rokkha.rokkha_mobile.ACTION_UPDATE_CONFIG"
        const val ACTION_TRIGGER_SOS_NOW = "com.rokkha.rokkha_mobile.ACTION_TRIGGER_SOS"
        const val ACTION_CANCEL_COUNTDOWN = "com.rokkha.rokkha_mobile.ACTION_CANCEL_COUNTDOWN"
        const val ACTION_DISABLE = "com.rokkha.rokkha_mobile.ACTION_DISABLE"

        const val BROADCAST_SOS_TRIGGERED = "com.rokkha.rokkha_mobile.BROADCAST_SOS_TRIGGERED"
        const val BROADCAST_SERVICE_STOPPED = "com.rokkha.rokkha_mobile.BROADCAST_SERVICE_STOPPED"

        @Volatile
        var isRunning: Boolean = false
            private set
    }

    private lateinit var sensorManager: SensorManager
    private var accelerometer: Sensor? = null
    private val handler = Handler(Looper.getMainLooper())
    private val networkExecutor = Executors.newSingleThreadExecutor()

    private var threshold: Double = 15.0
    private var countdownSeconds: Int = 5
    private val debounceMs: Long = 300L
    private val windowMs: Long = 3000L
    private val shakesNeeded: Int = 3

    private var lastMagnitude: Double = 0.0
    private var lastShakeTimeMs: Long = 0L
    private val shakeTimestamps = mutableListOf<Long>()

    private var countdownActive: Boolean = false
    private var remainingSeconds: Int = 5
    private var pendingTriggerSource: String = "android_bg_shake"
    private var lastTriggerSentMs: Long = 0L

    private val countdownTick = object : Runnable {
        override fun run() {
            if (!countdownActive) return
            if (remainingSeconds > 1) {
                remainingSeconds -= 1
                showCountdownNotification(remainingSeconds)
                vibratePulse(200)
                handler.postDelayed(this, 1000L)
            } else {
                countdownActive = false
                cancelCountdownNotification()
                dispatchSos(pendingTriggerSource)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannels()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        accelerometer = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        loadConfig()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        loadConfig()
        when (intent?.action) {
            ACTION_STOP, ACTION_DISABLE -> {
                getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
                    .putBoolean(KEY_ENABLED, false)
                    .apply()
                sendBroadcast(Intent(BROADCAST_SERVICE_STOPPED).setPackage(packageName))
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE_CONFIG -> {
                return START_STICKY
            }
            ACTION_TRIGGER_SOS_NOW -> {
                startCountdown("android_notification")
                return START_STICKY
            }
            ACTION_CANCEL_COUNTDOWN -> {
                cancelCountdown()
                return START_STICKY
            }
        }

        val notif = buildProtectionNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIF_PROTECTION_ID,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
        } else {
            startForeground(NOTIF_PROTECTION_ID, notif)
        }

        isRunning = true
        accelerometer?.let {
            sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacks(countdownTick)
        sensorManager.unregisterListener(this)
        cancelCountdownNotification()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun loadConfig() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        threshold = prefs.getFloat(KEY_THRESHOLD, 15.0f).toDouble()
        countdownSeconds = prefs.getInt(KEY_COUNTDOWN_SEC, 5).coerceIn(3, 15)
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event?.sensor?.type != Sensor.TYPE_ACCELEROMETER) return
        if (countdownActive) return

        val now = System.currentTimeMillis()
        // Prevent repeated triggers within 15 seconds of a dispatched SOS.
        if (now - lastTriggerSentMs < 15_000L) return

        val x = event.values[0].toDouble()
        val y = event.values[1].toDouble()
        val z = event.values[2].toDouble()

        val mag = sqrt(x * x + y * y + z * z)
        val delta = abs(mag - lastMagnitude)
        lastMagnitude = mag

        if (delta < threshold) return
        if (now - lastShakeTimeMs < debounceMs) return
        lastShakeTimeMs = now

        shakeTimestamps.removeAll { now - it >= windowMs }
        shakeTimestamps.add(now)

        if (shakeTimestamps.size >= shakesNeeded) {
            shakeTimestamps.clear()
            startCountdown("android_bg_shake")
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun startCountdown(source: String) {
        if (countdownActive) return
        loadConfig()
        countdownActive = true
        pendingTriggerSource = source
        remainingSeconds = countdownSeconds
        showCountdownNotification(remainingSeconds)
        vibratePulse(500)
        handler.removeCallbacks(countdownTick)
        handler.postDelayed(countdownTick, 1000L)
    }

    private fun cancelCountdown() {
        countdownActive = false
        handler.removeCallbacks(countdownTick)
        shakeTimestamps.clear()
        cancelCountdownNotification()
    }

    private fun dispatchSos(source: String) {
        lastTriggerSentMs = System.currentTimeMillis()
        val clientId = "rokkha-${UUID.randomUUID().toString().replace("-", "")}"

        // Notify Flutter foreground isolate if alive.
        val broadcast = Intent(BROADCAST_SOS_TRIGGERED).apply {
            setPackage(packageName)
            putExtra("trigger_source", source)
            putExtra("client_id", clientId)
        }
        sendBroadcast(broadcast)

        // Also send directly to backend so SOS works even when Flutter UI is closed.
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val apiBase = prefs.getString(KEY_API_BASE_URL, null) ?: return
        val token = prefs.getString(KEY_AUTH_TOKEN, null)
        val loc = getRecentLocationOrNull()

        networkExecutor.execute {
            try {
                val body = JSONObject().apply {
                    put("client_id", clientId)
                    put("needs", JSONArray(listOf("evacuation")))
                    put("people", 1)
                    put("serious_injury", false)
                    put("trigger_source", source)
                    if (loc != null) {
                        val point = JSONObject().apply {
                            put("type", "Point")
                            put("coordinates", JSONArray(listOf(loc.longitude, loc.latitude)))
                        }
                        put("location", point)
                        put("location_source", "gps")
                        put("accuracy_m", loc.accuracy.toDouble())
                    }
                }
                val url = URL("${apiBase.trimEnd('/')}/sos")
                val conn = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 10_000
                    readTimeout = 10_000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                    if (!token.isNullOrBlank()) {
                        setRequestProperty("Authorization", "Bearer $token")
                    }
                }
                OutputStreamWriter(conn.outputStream).use { it.write(body.toString()) }
                val code = conn.responseCode
                conn.disconnect()
                showResultNotification(code in 200..299)
            } catch (_: Exception) {
                showResultNotification(false)
            }
        }
    }

    private fun getRecentLocationOrNull(): Location? {
        return try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
            var best: Location? = null
            val cutoff = System.currentTimeMillis() - 5 * 60_000L
            for (p in providers) {
                val loc = lm.getLastKnownLocation(p) ?: continue
                if (loc.time >= cutoff && (best == null || loc.time > best.time)) {
                    best = loc
                }
            }
            best
        } catch (_: SecurityException) {
            null
        } catch (_: Exception) {
            null
        }
    }

    private fun vibratePulse(ms: Long) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator.vibrate(
                    VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE)
                )
            } else {
                @Suppress("DEPRECATION")
                val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    v.vibrate(ms)
                }
            }
        } catch (_: Exception) {}
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_PROTECTION_ID,
                "Rokkha Emergency Protection",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows while background shake-to-SOS detection is active."
            }
        )
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_SOS_COUNTDOWN_ID,
                "Rokkha SOS Countdown",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Urgent SOS countdown and cancellation alerts."
            }
        )
    }

    private fun buildProtectionNotification(): Notification {
        val openSettingsIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("route", "safety_settings")
        }
        val settingsPi = PendingIntent.getActivity(
            this, 101, openSettingsIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val triggerPi = PendingIntent.getService(
            this, 102,
            Intent(this, RokkhaShakeService::class.java).apply { action = ACTION_TRIGGER_SOS_NOW },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val disablePi = PendingIntent.getService(
            this, 103,
            Intent(this, RokkhaShakeService::class.java).apply { action = ACTION_DISABLE },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_PROTECTION_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Rokkha Emergency Protection")
            .setContentText("Background shake detection is active.")
            .setOngoing(true)
            .setContentIntent(settingsPi)
            .addAction(0, "Trigger SOS", triggerPi)
            .addAction(0, "Settings", settingsPi)
            .addAction(0, "Disable", disablePi)
            .build()
    }

    private fun showCountdownNotification(secondsLeft: Int) {
        val cancelPi = PendingIntent.getService(
            this, 201,
            Intent(this, RokkhaShakeService::class.java).apply { action = ACTION_CANCEL_COUNTDOWN },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notif = NotificationCompat.Builder(this, CHANNEL_SOS_COUNTDOWN_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Emergency SOS in ${secondsLeft}s")
            .setContentText("Shake detected. Tap Cancel if this was accidental.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setOngoing(true)
            .addAction(0, "Cancel SOS", cancelPi)
            .build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_COUNTDOWN_ID, notif)
    }

    private fun cancelCountdownNotification() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(NOTIF_COUNTDOWN_ID)
    }

    private fun showResultNotification(confirmed: Boolean) {
        val notif = NotificationCompat.Builder(this, CHANNEL_SOS_COUNTDOWN_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(
                if (confirmed) "Rokkha SOS Sent" else "SOS Pending Network"
            )
            .setContentText(
                if (confirmed) "Emergency alert sent to your family and Rokkha rescue system."
                else "No internet connection. Open Rokkha when online to confirm."
            )
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_COUNTDOWN_ID, notif)
    }
}
