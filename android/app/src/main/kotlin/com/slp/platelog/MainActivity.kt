package com.slp.platelog

import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Free space before a restore: lib/services/device_storage.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.slp.platelog/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "freeBytes") {
                    try {
                        val path = requireNotNull(call.argument<String>("path"))
                        result.success(StatFs(path).availableBytes)
                    } catch (e: IllegalArgumentException) {
                        result.error("unavailable", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
