package com.rohanenergy.portal

import android.app.DownloadManager
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** "portal/downloads": saves a file into the phone's Downloads folder (lib/core/util/downloads.dart). Android 10 and newer need no permission. */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "portal/downloads").setMethodCallHandler { call, result ->
            when (call.method) {
                "save" -> {
                    val name = call.argument<String>("name")
                    val mime = call.argument<String>("mime")
                    val bytes = call.argument<ByteArray>("bytes")
                    if (name == null || mime == null || bytes == null) result.error("args", "name, mime and bytes are needed", null)
                    else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) result.success(null)   // older phones: the app asks where to save
                    else Thread {
                        try {
                            val uri = save(name, mime, bytes)
                            runOnUiThread { result.success(uri) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("save", e.message, null) }
                        }
                    }.start()
                }
                "open" -> {
                    val view = Intent(Intent.ACTION_VIEW)
                        .setDataAndType(Uri.parse(call.argument<String>("uri")), call.argument<String>("mime"))
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    try {
                        startActivity(view)
                    } catch (e: ActivityNotFoundException) {
                        try {
                            startActivity(Intent(DownloadManager.ACTION_VIEW_DOWNLOADS))
                        } catch (_: ActivityNotFoundException) {}
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun save(name: String, mime: String, bytes: ByteArray): String {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, mime)
            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: throw IllegalStateException("The Downloads folder could not be written to.")
        try {
            contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
        values.clear()
        values.put(MediaStore.Downloads.IS_PENDING, 0)
        contentResolver.update(uri, values, null, null)
        return uri.toString()
    }
}
