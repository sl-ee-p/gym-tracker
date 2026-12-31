package com.slp.platelog

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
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
        // Android's share sheet for one exported file: lib/services/file_share.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.slp.platelog/share")
            .setMethodCallHandler { call, result ->
                val uri = call.argument<String>("uri")
                val mimeType = call.argument<String>("mimeType")
                if (call.method != "share") {
                    result.notImplemented()
                } else if (uri == null || mimeType == null) {
                    result.error("arguments", "uri and mimeType are needed", null)
                } else {
                    result.success(share(Uri.parse(uri), mimeType))
                }
            }
    }

    private fun share(file: Uri, mimeType: String): Boolean {
        val send = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, file)
            // The leave to read goes by the clip data, also through the sheet.
            clipData = ClipData.newRawUri(null, file)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return try {
            startActivity(Intent.createChooser(send, null))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
