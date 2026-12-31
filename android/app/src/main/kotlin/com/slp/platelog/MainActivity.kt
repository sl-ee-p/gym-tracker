package com.slp.platelog

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Bundle
import android.os.StatFs
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity: FlutterActivity() {
    /** The last link nobody has asked for yet: lib/services/app_links.dart. */
    private var link: String? = null
    private var links: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android starts an activity again with its old intent: put back after
        // the process was closed, or opened from the recent apps. The lifter
        // has been to that page already.
        val fromBefore = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!fromBefore) link = linkOf(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        link = linkOf(intent) ?: return
        links?.invokeMethod("arrived", null)
    }

    private fun linkOf(intent: Intent): String? =
        if (intent.action == HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION) {
            intent.data?.toString()
        } else {
            null
        }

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
        // The key of encrypted backups: lib/services/backup_encryption.dart. The
        // Keystore can take its time, so not on the screen's thread.
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(
            messenger,
            "com.slp.platelog/vault",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "wrap" -> result.success(KeyVault.wrap(requireNotNull(call.arguments())))
                    "unwrap" -> result.success(KeyVault.unwrap(requireNotNull(call.arguments())))
                    "forget" -> {
                        KeyVault.forget()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                // No key here, another phone's, or a Keystore out of order.
                result.error("vault", e.javaClass.simpleName, null)
            }
        }
        // Links from shortcuts and widgets: lib/services/app_links.dart.
        links = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.slp.platelog/links")
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "take" -> {
                            result.success(link)
                            link = null
                        }
                        "shortcuts" -> try {
                            setShortcuts(requireNotNull(call.arguments()))
                            result.success(null)
                        } catch (e: RuntimeException) {
                            // A launcher without them, or too many calls.
                            result.error("unavailable", e.message, null)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
    }

    /** The shortcuts on the app's icon, each with the same intent as a widget. */
    private fun setShortcuts(wanted: List<Map<String, String>>) {
        val manager = getSystemService(ShortcutManager::class.java) ?: return
        manager.dynamicShortcuts = wanted.mapIndexed { rank, shortcut ->
            val name = shortcut.getValue("link")
            val label = shortcut.getValue("label")
            ShortcutInfo.Builder(this, name)
                .setShortLabel(label)
                .setRank(rank)
                .setIcon(Icon.createWithResource(this, shortcutIcon(name)))
                .setIntent(
                    Intent(this, MainActivity::class.java)
                        .setAction(HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION)
                        .setData(Uri.parse("gymtracker://$name")),
                )
                .build()
        }
    }

    private fun shortcutIcon(name: String): Int = when (name) {
        "weight" -> R.drawable.sc_weight
        "food" -> R.drawable.sc_food
        "body" -> R.drawable.sc_body
        else -> R.drawable.sc_workout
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
