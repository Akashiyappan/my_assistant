package com.example.my_assistant

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "my_assistant/share_intent"
        private const val EVENT_CHANNEL = "my_assistant/share_intent_events"
    }

    private var pendingSharedFile: Map<String, String>? = null
    private var eventSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent, emitEvent = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, emitEvent = true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialSharedMedia" -> {
                        result.success(pendingSharedFile)
                        pendingSharedFile = null
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    private fun handleIncomingIntent(intent: Intent?, emitEvent: Boolean) {
        if (intent?.action != Intent.ACTION_SEND && intent?.action != Intent.ACTION_VIEW) return
        val uri: Uri? = if (intent.action == Intent.ACTION_VIEW) {
            intent.data
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        if (uri == null) return
        val name = resolveDisplayName(uri).orEmpty()
        val declaredType = intent.type ?: contentResolver.getType(uri)
        val type = if (declaredType.isNullOrBlank() || declaredType == "application/octet-stream") {
            mimeTypeForName(name)
        } else {
            declaredType
        }
        val isSupported = type.startsWith("video/") || type.startsWith("audio/") ||
            type == "application/pdf" || type == "application/msword" ||
            type == "application/vnd.openxmlformats-officedocument.wordprocessingml.document" ||
            type == "application/vnd.ms-powerpoint" ||
            type == "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        if (!isSupported) return

        val copied = copyUriToCache(uri, type) ?: return
        if (emitEvent && eventSink != null) {
            eventSink?.success(copied)
        } else {
            pendingSharedFile = copied
        }
    }

    private fun mimeTypeForName(name: String): String = when (name.substringAfterLast('.', "").lowercase()) {
        "pdf" -> "application/pdf"
        "doc" -> "application/msword"
        "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        "ppt" -> "application/vnd.ms-powerpoint"
        "pptx" -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        "mp3" -> "audio/mpeg"
        "m4a" -> "audio/mp4"
        "wav" -> "audio/wav"
        "mp4" -> "video/mp4"
        "mov" -> "video/quicktime"
        "mkv" -> "video/x-matroska"
        else -> ""
    }

    private fun copyUriToCache(uri: Uri, mimeType: String): Map<String, String>? {
        return try {
            val fallbackExtension = when (mimeType) {
                "application/pdf" -> "pdf"
                "application/msword" -> "doc"
                "application/vnd.openxmlformats-officedocument.wordprocessingml.document" -> "docx"
                "application/vnd.ms-powerpoint" -> "ppt"
                "application/vnd.openxmlformats-officedocument.presentationml.presentation" -> "pptx"
                "audio/mpeg" -> "mp3"
                else -> "mp4"
            }
            val fileName = resolveDisplayName(uri) ?: "shared_${System.currentTimeMillis()}.$fallbackExtension"
            val sharedDir = File(cacheDir, "shared_media")
            if (!sharedDir.exists()) sharedDir.mkdirs()
            val outFile = File(sharedDir, "${System.currentTimeMillis()}_$fileName")

            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            mapOf(
                "path" to outFile.absolutePath,
                "name" to fileName,
                "mimeType" to mimeType,
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) return cursor.getString(idx)
                }
            }
        return uri.lastPathSegment?.substringAfterLast('/')
    }
}
