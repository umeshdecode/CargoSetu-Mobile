package com.example.cargo_setu

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "high_importance_channel",
                "Important notifications",
                NotificationManager.IMPORTANCE_HIGH,
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    /**
     * "cargosetu/files" openFile(path, mime): opens a file the app saved (Download, temp)
     * with another app. Android 7+ refuses file:// URIs, so it goes through FileProvider.
     * Answers "done", "no_app" (nothing installed opens this type) or an error.
     *
     * saveToDownloads(bytes, name, mime): saves a file in the public Downloads folder
     * through MediaStore (Android 10+, no permission), or the app's own Download folder on
     * older phones. Answers where it went, e.g. "Downloads/Quotation_ACV-001.pdf".
     */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cargosetu/files").setMethodCallHandler { call, result ->
            if (call.method == "saveToDownloads") {
                try {
                    result.success(saveToDownloads(
                        call.argument<ByteArray>("bytes") ?: ByteArray(0),
                        call.argument<String>("name") ?: "document.pdf",
                        call.argument<String>("mime") ?: "application/pdf",
                    ))
                } catch (e: Exception) {
                    result.error("save_failed", e.message, null)
                }
                return@setMethodCallHandler
            }
            if (call.method != "openFile") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val path = call.argument<String>("path")
            val mime = call.argument<String>("mime") ?: "application/pdf"
            if (path == null || !File(path).exists()) {
                result.error("not_found", "File not found", null)
                return@setMethodCallHandler
            }
            try {
                // A copy in cacheDir/documents, which file_paths.xml shares (the Dart temp
                // folder is code_cache, and Download is not ours to share).
                val dir = File(cacheDir, "documents").apply { mkdirs() }
                val source = File(path)
                val shared = if (source.parentFile?.canonicalPath == dir.canonicalPath) source
                    else source.copyTo(File(dir, source.name), overwrite = true)
                val uri = FileProvider.getUriForFile(this, "$packageName.files", shared)
                val view = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, mime)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                if (view.resolveActivity(packageManager) == null) {
                    result.success("no_app")
                    return@setMethodCallHandler
                }
                startActivity(Intent.createChooser(view, "Open with").apply {
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                })
                result.success("done")
            } catch (e: ActivityNotFoundException) {
                result.success("no_app")
            } catch (e: Exception) {
                result.error("open_failed", e.message, null)
            }
        }
    }

    private fun saveToDownloads(bytes: ByteArray, name: String, mime: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Downloads folder not available")
            try {
                resolver.openOutputStream(uri)?.use { it.write(bytes) }
                    ?: throw IllegalStateException("Could not write the file")
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
            // MediaStore renames duplicates ("name (1).pdf"), so report the name it used.
            var saved = name
            resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) saved = it.getString(0) ?: name
            }
            return "Downloads/$saved"
        }
        val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: File(filesDir, "Download")
        dir.mkdirs()
        val file = File(dir, name)
        file.writeBytes(bytes)
        return file.absolutePath
    }
}
