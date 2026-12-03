package br.eng.nicacio.app.remediosemdia

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Com o celular bloqueado, só a tela do alarme pode aparecer.
 *
 * Em segundo plano, showWhenLocked fica ligado para que o alarme consiga abrir
 * a tela. Em uso normal fica desligado: se o celular for bloqueado com o app
 * aberto, a lista de remédios não aparece por cima do bloqueio.
 */
class MainActivity : FlutterActivity() {
    private var alarmActive = false

    private val locked: Boolean
        get() = getSystemService(KeyguardManager::class.java).isKeyguardLocked

    override fun onCreate(savedInstanceState: Bundle?) {
        readAlarm(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        readAlarm(intent)
        super.onNewIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        if (alarmActive && locked) return
        alarmActive = false
        showOverLock(false)
    }

    override fun onStop() {
        super.onStop()
        val screenOn = getSystemService(PowerManager::class.java).isInteractive
        if (!alarmActive && screenOn && !locked) showOverLock(true)
    }

    private fun readAlarm(intent: Intent?) {
        val payload = intent?.getStringExtra("payload") ?: ""
        if (intent?.action != "SELECT_NOTIFICATION" || !locked) return
        if (payload.contains("\"k\":\"dose\"") || payload.contains("\"k\":\"test\"")) {
            alarmActive = true
            showOverLock(true)
        }
    }

    private fun showOverLock(show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(show)
            setTurnScreenOn(show)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "remedios/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canUseFullScreen" -> result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE ||
                            getSystemService(NotificationManager::class.java)
                                .canUseFullScreenIntent()
                    )
                    // Devolve true se o app voltou para trás do bloqueio.
                    "alarmFinished" -> {
                        val wasLocked = locked
                        alarmActive = false
                        if (wasLocked) {
                            showOverLock(false)
                            moveTaskToBack(true)
                        }
                        result.success(wasLocked)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
