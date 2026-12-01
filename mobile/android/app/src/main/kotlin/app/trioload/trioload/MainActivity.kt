package app.trioload.trioload

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.Collections

class MainActivity : FlutterActivity() {
    private val urlPattern = Regex("""https?://[^\s<>"']+""")

    /** The link that cold-started the app. Read once by the share MethodChannel. */
    private var initialLink: Map<String, Any?>? = null

    /** Links received before the Dart event listener is attached. */
    private val pendingLinks = Collections.synchronizedList(mutableListOf<Map<String, Any?>>())
    private var eventSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, SHARE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedLink" -> result.success(initialLink)
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, SHARE_EVENTS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    val queued = synchronized(pendingLinks) {
                        val copy = pendingLinks.toList()
                        pendingLinks.clear()
                        copy
                    }
                    queued.forEach { events?.success(it) }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            },
        )

        MethodChannel(messenger, STORAGE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "publishToDownloads" -> publishToDownloads(call, result)
                "openFile" -> openFile(call, result)
                "deleteFile" -> deleteFile(call, result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, NOTIFICATION_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    val granted = hasNotificationPermission()
                    if (!granted) requestNotificationPermission()
                    // Report success when the permission is already held or the
                    // system dialog has been launched. The user answers there.
                    result.success(true)
                }
                "notifyDownloadFinished" -> {
                    val title = call.argument<String>("title") ?: "Trioload"
                    val message = call.argument<String>("message") ?: ""
                    val success = call.argument<Boolean>("success") ?: true
                    val shown = showNotification(title, message, success)
                    result.success(shown)
                }
                else -> result.notImplemented()
            }
        }
    }

    // ---------------------------------------------------------------------
    // Share intents
    // ---------------------------------------------------------------------

    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        val candidates = mutableListOf<String>()

        when (intent.action) {
            Intent.ACTION_SEND -> {
                intent.getStringExtra(Intent.EXTRA_TEXT)?.let { candidates.add(it) }
                val stream = intent.extras?.get(Intent.EXTRA_STREAM)
                if (stream is Uri && "content".equals(stream.scheme, ignoreCase = true)) {
                    readTextFromUri(stream)?.let { candidates.add(it) }
                }
            }
            Intent.ACTION_VIEW -> {
                val data = intent.data
                if (data != null &&
                    ("http".equals(data.scheme, ignoreCase = true) ||
                        "https".equals(data.scheme, ignoreCase = true))
                ) {
                    candidates.add(data.toString())
                }
            }
        }

        val urls = candidates.mapNotNull { firstUrl(it) }
        if (urls.isEmpty()) return

        val payload = mapOf<String, Any?>(
            "url" to urls.first(),
            "receivedAt" to System.currentTimeMillis(),
            "multiple" to (urls.size > 1),
        )
        if (initialLink == null) initialLink = payload
        val sink = eventSink
        if (sink != null) sink.success(payload) else pendingLinks.add(payload)
    }

    private fun firstUrl(text: String): String? {
        var value = urlPattern.find(text)?.value ?: return null
        val trailing = ".,;:!?)]}>\"'"
        while (value.isNotEmpty() && trailing.contains(value.last())) {
            value = value.dropLast(1)
        }
        return value.ifEmpty { null }
    }

    private fun readTextFromUri(uri: Uri): String? {
        return try {
            contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }
        } catch (error: Exception) {
            Log.w(TAG, "Could not read shared text: ${error.message}")
            null
        }
    }

    // ---------------------------------------------------------------------
    // Storage: MediaStore on modern Android, public file on legacy devices.
    // ---------------------------------------------------------------------

    private fun publishToDownloads(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path")
        val displayName = call.argument<String>("displayName")?.ifBlank { null } ?: "trioload_file"
        val mimeType = call.argument<String>("mimeType")?.ifBlank { null }
            ?: "application/octet-stream"

        if (path.isNullOrBlank()) {
            result.error("invalid_path", "The file path is missing.", null)
            return
        }
        val source = File(path)
        if (!source.exists()) {
            result.error("not_found", "The file no longer exists.", null)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, displayName)
                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                put(
                    MediaStore.Downloads.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/Trioload",
                )
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = try {
                contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            } catch (error: Exception) {
                result.error(
                    "media_store_failed",
                    error.message ?: "Android could not create a Downloads entry.",
                    null,
                )
                return
            }
            if (uri == null) {
                result.error("media_store_failed", "Android could not create a Downloads entry.", null)
                return
            }

            try {
                val output = contentResolver.openOutputStream(uri)
                    ?: throw IllegalStateException("The Downloads entry could not be opened.")
                FileInputStream(source).use { input ->
                    output.use { input.copyTo(it, 64 * 1024) }
                }
                val finished = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
                contentResolver.update(uri, finished, null, null)
                result.success(mapOf("location" to uri.toString(), "isContentUri" to true))
            } catch (error: Exception) {
                contentResolver.delete(uri, null, null)
                result.error("copy_failed", error.message ?: "The file could not be saved.", null)
            }
            return
        }

        @Suppress("DEPRECATION")
        val directory = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            "Trioload",
        )
        if (!directory.exists() && !directory.mkdirs()) {
            result.error("directory_failed", "The Downloads directory could not be created.", null)
            return
        }
        val target = uniqueFile(directory, displayName)
        return try {
            FileInputStream(source).use { input ->
                FileOutputStream(target).use { output -> input.copyTo(output, 64 * 1024) }
            }
            result.success(mapOf("location" to target.absolutePath, "isContentUri" to false))
        } catch (error: Exception) {
            result.error("copy_failed", error.message ?: "The file could not be saved.", null)
        }
    }

    private fun openFile(call: MethodCall, result: MethodChannel.Result) {
        val location = call.argument<String>("location")
        val mimeType = call.argument<String>("mimeType")?.ifBlank { null }
            ?: "application/octet-stream"
        if (location.isNullOrBlank()) {
            result.error("invalid_location", "The file location is missing.", null)
            return
        }

        val uri = try {
            if (location.startsWith("content://") || location.startsWith("file://")) {
                Uri.parse(location)
            } else {
                FileProvider.getUriForFile(this, "$packageName.fileprovider", File(location))
            }
        } catch (error: Exception) {
            result.error("invalid_uri", error.message ?: "The file cannot be shared.", null)
            return
        }

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mimeType)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            startActivity(intent)
            result.success(true)
        } catch (error: Exception) {
            result.error("open_failed", error.message ?: "No app can open this file.", null)
        }
    }

    private fun deleteFile(call: MethodCall, result: MethodChannel.Result) {
        val location = call.argument<String>("location")
        if (location.isNullOrBlank()) {
            result.success(true)
            return
        }
        try {
            val deleted: Boolean = if (location.startsWith("content://")) {
                contentResolver.delete(Uri.parse(location), null, null) > 0
            } else {
                val file = File(location)
                !file.exists() || file.delete()
            }
            result.success(deleted)
        } catch (error: Exception) {
            result.error("delete_failed", error.message ?: "The file could not be removed.", null)
        }
    }

    private fun uniqueFile(directory: File, displayName: String): File {
        val safeName = displayName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
        var candidate = File(directory, safeName)
        val base = candidate.nameWithoutExtension
        val extension = candidate.extension
        var index = 1
        while (candidate.exists()) {
            val suffix = if (extension.isEmpty()) " ($index)" else " ($index).$extension"
            candidate = File(directory, "$base$suffix")
            index++
        }
        return candidate
    }

    // ---------------------------------------------------------------------
    // Notifications
    // ---------------------------------------------------------------------

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission()) {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST,
            )
        }
    }

    private fun showNotification(title: String, message: String, success: Boolean): Boolean {
        if (!hasNotificationPermission()) return false
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val existing = manager.getNotificationChannel(NOTIFICATION_CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    NOTIFICATION_CHANNEL_ID,
                    "Downloads",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply { description = "Trioload download results" }
                manager.createNotificationChannel(channel)
            }
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, NOTIFICATION_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val icon = if (success) android.R.drawable.stat_sys_download_done
        else android.R.drawable.stat_notify_error
        val notification = builder
            .setSmallIcon(icon)
            .setContentTitle(title)
            .setContentText(message)
            .setAutoCancel(true)
            .build()
        manager.notify(System.currentTimeMillis().toInt(), notification)
        return true
    }

    companion object {
        private const val TAG = "TrioloadShare"
        private const val SHARE_CHANNEL = "trioload/share"
        private const val SHARE_EVENTS_CHANNEL = "trioload/share_events"
        private const val STORAGE_CHANNEL = "trioload/storage"
        private const val NOTIFICATION_CHANNEL = "trioload/notifications"
        private const val NOTIFICATION_CHANNEL_ID = "trioload_downloads"
        private const val NOTIFICATION_PERMISSION_REQUEST = 2001
    }
}
