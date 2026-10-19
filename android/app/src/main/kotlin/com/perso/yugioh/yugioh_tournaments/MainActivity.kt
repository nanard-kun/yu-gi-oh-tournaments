package com.perso.yugioh.yugioh_tournaments

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    private val channelName = "yugioh_tournaments/export"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveJsonToDownloads" -> handleSaveJsonToDownloads(call, result)
                    "contentUriForFile" -> handleContentUriForFile(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun handleSaveJsonToDownloads(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val fileName = call.argument<String>("fileName")
        val content = call.argument<String>("content")
        if (fileName.isNullOrBlank() || content == null) {
            result.error("invalid_args", "fileName/content manquant", null)
            return
        }

        try {
            val uri = saveJsonToPublicDownloads(fileName, content)
            if (uri == null) {
                result.error("save_failed", "Impossible d'écrire dans Téléchargements", null)
            } else {
                result.success(uri.toString())
            }
        } catch (e: IOException) {
            result.error("io_error", e.message, null)
        } catch (e: Exception) {
            result.error("save_error", e.message, null)
        }
    }

    /// Convertit un chemin de fichier interne (ex: audio TTS pré-généré pour le timer)
    /// en URI content:// via FileProvider, seul moyen fiable de l'utiliser comme son de
    /// notification programmée (Android interdit les URI file:// exposées à d'autres process).
    private fun handleContentUriForFile(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        if (path.isNullOrBlank()) {
            result.error("invalid_args", "path manquant", null)
            return
        }
        try {
            val file = File(path)
            val uri = FileProvider.getUriForFile(this, "$packageName.timerAudioProvider", file)
            grantUriPermission("android", uri, android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
            result.success(uri.toString())
        } catch (e: Exception) {
            result.error("content_uri_error", e.message, null)
        }
    }

    private fun saveJsonToPublicDownloads(fileName: String, content: String) =
        contentResolver.insert(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/json")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                    put(MediaStore.Downloads.IS_PENDING, 1)
                }
            }
        )?.also { uri ->
            contentResolver.openOutputStream(uri)?.use { output ->
                output.write(content.toByteArray(Charsets.UTF_8))
            } ?: throw IOException("Flux d'écriture indisponible")

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val doneValues = ContentValues().apply {
                    put(MediaStore.Downloads.IS_PENDING, 0)
                }
                contentResolver.update(uri, doneValues, null, null)
            }
        }
}

