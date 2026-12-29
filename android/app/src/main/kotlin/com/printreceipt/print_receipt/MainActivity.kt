package com.printreceipt.print_receipt

import android.bluetooth.BluetoothAdapter
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.drawable.ColorDrawable
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val browserChannelName = "com.printreceipt/browser"
    private val bluetoothChannelName = "com.printreceipt/bluetooth"
    private val themeChannelName = "com.printreceipt/theme"
    private val themePrefsName = "printreceipt_theme_prefs"
    private val themeDarkKey = "is_dark_theme"
    private val launchBgColorKey = "launch_bg_color"

    private var bluetoothChannel: MethodChannel? = null

    private val bluetoothStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != BluetoothAdapter.ACTION_STATE_CHANGED) return
            val state = intent.getIntExtra(
                BluetoothAdapter.EXTRA_STATE,
                BluetoothAdapter.ERROR,
            )
            when (state) {
                BluetoothAdapter.STATE_OFF,
                BluetoothAdapter.STATE_TURNING_OFF -> {
                    bluetoothChannel?.invokeMethod("onBluetoothStateChanged", false)
                }
                BluetoothAdapter.STATE_ON -> {
                    bluetoothChannel?.invokeMethod("onBluetoothStateChanged", true)
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val prefs = getSharedPreferences(themePrefsName, Context.MODE_PRIVATE)
        if (prefs.contains(launchBgColorKey)) {
            window.setBackgroundDrawable(
                ColorDrawable(prefs.getInt(launchBgColorKey, 0xFFE7E7E1.toInt())),
            )
        } else if (prefs.contains(themeDarkKey)) {
            val isDark = prefs.getBoolean(themeDarkKey, false)
            window.setBackgroundDrawable(
                ColorDrawable(if (isDark) 0xFF1E201E.toInt() else 0xFFE7E7E1.toInt()),
            )
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, browserChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "openUrl") {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }

        bluetoothChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            bluetoothChannelName,
        )
        registerReceiver(
            bluetoothStateReceiver,
            IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED),
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, themeChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setDarkTheme" -> {
                        try {
                            val isDark = call.argument<Boolean>("isDark") ?: false
                            val color = (call.argument<Any>("launchBgColor") as? Number)?.toInt()
                                ?: if (isDark) 0xFF1E201E.toInt() else 0xFFE7E7E1.toInt()
                            getSharedPreferences(themePrefsName, Context.MODE_PRIVATE)
                                .edit()
                                .putBoolean(themeDarkKey, isDark)
                                .putInt(launchBgColorKey, color)
                                .apply()
                            window.setBackgroundDrawable(ColorDrawable(color))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "minimizeApp" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(bluetoothStateReceiver)
        } catch (_: Exception) {
            // Receiver already unregistered.
        }
        super.onDestroy()
    }
}
