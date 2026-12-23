package com.mycomane.iptv

import android.app.ActivityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "iptv/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "availableMemory" -> {
                        val info = ActivityManager.MemoryInfo()
                        getSystemService(ActivityManager::class.java).getMemoryInfo(info)
                        result.success(info.availMem)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
