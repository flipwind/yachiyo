package ink.zako.pancake

import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var keepAliveChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        keepAliveChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ink.zako.pancake/keep_alive",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        try {
                            KeepAliveService.start(this)
                            result.success(null)
                        } catch (error: IllegalStateException) {
                            result.error("start_not_allowed", error.message, null)
                        }
                    }
                    "stop" -> {
                        KeepAliveService.stop()
                        result.success(null)
                    }
                    "openBatterySettings" -> {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        keepAliveChannel?.setMethodCallHandler(null)
        keepAliveChannel = null
        KeepAliveService.stop()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
