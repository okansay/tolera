package com.turkpediatri.tolera

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Kilit ekranı davranışı yalnızca ilaç alarmı için etkinleşir. Manifest'te
 * kalıcı showWhenLocked kullanılmaz (uygulama açıkken telefon kilitlenince
 * sağlık verileri kilit ekranında görünmesin).
 *
 * Tam ekran alarm bildirimi uygulamayı açtığında izin burada, Flutter
 * yüklenmeden ÖNCE verilir. Eskiden Dart tarafındaki alarm ekranı açılınca
 * veriliyordu; o an geç kaldığı için ekran kararmış/kilitli kalıyor, alarm
 * görünmüyordu.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        applyAlarmIntent(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        applyAlarmIntent(intent)
        super.onNewIntent(intent)
    }

    /** flutter_local_notifications: action SELECT_NOTIFICATION, extra "payload". */
    private fun applyAlarmIntent(i: Intent?) {
        val payload = i?.getStringExtra("payload") ?: return
        if (i.action == "SELECT_NOTIFICATION" && payload.startsWith("med|") && payload.endsWith("|A")) {
            setOverLock(true)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nefesal/lockscreen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enable" -> { setOverLock(true); result.success(null) }
                    "disable" -> { setOverLock(false); result.success(null) }
                    // Android 14+: "Tam ekran bildirimler" özel izni
                    "canFullScreen" -> result.success(canFullScreen())
                    "openFullScreenSettings" -> { openFullScreenSettings(); result.success(null) }
                    // Pil optimizasyonu: açıkken bazı telefonlar (Samsung "uyku
                    // modundaki uygulamalar", Xiaomi vb.) alarmı engelleyebilir.
                    "isIgnoringBattery" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBattery" -> { requestIgnoreBattery(); result.success(null) }
                    // Yalnızca ekrandaki bildirimi kaldır; zamanlanmış tekrar eden
                    // alarmı silme (eklentinin cancel'ı ikisini birden siler).
                    "dismiss" -> {
                        val id = call.argument<Int>("id")
                        if (id != null) {
                            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun canFullScreen(): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.canUseFullScreenIntent()
    }

    private fun openFullScreenSettings() {
        try {
            val i = if (Build.VERSION.SDK_INT >= 34) {
                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$packageName"))
            } else {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
            startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    private fun requestIgnoreBattery() {
        try {
            startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (_: Exception) {}
        }
    }

    private fun setOverLock(on: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
        // Ekran açık kalsın (alarm ekranı görünürken kararmasın)
        if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
}
