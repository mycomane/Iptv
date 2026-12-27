package com.mycomane.iptv

import android.app.ActivityManager
import android.content.Intent
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
                    "abi" -> result.success(Build.SUPPORTED_ABIS.first())
                    "install" -> {
                        try {
                            install(File(call.arguments as String))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("install", null, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun install(apk: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.files", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
    }
}
