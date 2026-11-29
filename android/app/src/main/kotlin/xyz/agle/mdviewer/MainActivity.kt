package xyz.agle.mdviewer

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Hosts the Flutter UI and hands it the documents other apps ask this app to
 * open, through "Open with" (ACTION_VIEW) or the share sheet (ACTION_SEND).
 *
 * Dart cannot read a content:// URI, so the document is copied into the app's
 * cache here, with the size limit enforced during the copy, and Dart receives
 * the path of that copy. See `incoming_files.dart` for the Dart side.
 */
class MainActivity : FlutterActivity() {
    private val io: ExecutorService = Executors.newSingleThreadExecutor()
    private val pdf = PdfChannel()
    private var eventSink: EventChannel.EventSink? = null

    /** Documents that arrived while Dart was not listening yet. */
    private val pending = ArrayDeque<Map<String, Any?>>()
    /**
     * The intent the activity was launched with, captured before a later
     * hand-over can replace [getIntent]. Handed to Dart once.
     */
    private var launchIntent: Intent? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        launchIntent = intent
        // Copies from earlier runs were imported into app storage long ago.
        io.execute { incomingDir().deleteRecursively() }

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        pdf.register(messenger)
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getInitialFile") {
                val launch = launchIntent
                launchIntent = null
                receive(launch) { result.success(it) }
            } else {
                result.notImplemented()
            }
        }
        EventChannel(messenger, "$CHANNEL/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    eventSink = events
                    while (pending.isNotEmpty()) events.success(pending.removeFirst())
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            },
        )
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent) { payload ->
            if (payload != null) eventSink?.success(payload) ?: pending.addLast(payload)
        }
    }

    override fun onDestroy() {
        pdf.dispose()
        io.shutdown()
        super.onDestroy()
    }

    /**
     * Copies the document [intent] carries, if any, off the main thread and
     * calls [deliver] on the main thread with the result, or with null when
     * the intent carries no document.
     */
    private fun receive(intent: Intent?, deliver: (Map<String, Any?>?) -> Unit) {
        // Another app controls the extras. Reading them can throw (for
        // example BadParcelableException for a class this app does not know);
        // that must not crash the viewer.
        val copy = intent?.let { runCatching { documentRequest(it) }.getOrNull() }
        if (copy == null) {
            deliver(null)
            return
        }
        io.execute {
            val payload = copy()
            runOnUiThread { deliver(payload) }
        }
    }

    /** Returns the work that fetches the document in [intent], or null. */
    private fun documentRequest(intent: Intent): (() -> Map<String, Any?>)? {
        // An intent replayed from the recent-apps screen is not a new request.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return when (intent.action) {
            Intent.ACTION_VIEW -> intent.data?.let { uri -> { copyDocument(uri, intent.type) } }
            Intent.ACTION_SEND -> {
                val stream = sharedStream(intent)
                // Often a styled CharSequence, for which getStringExtra
                // returns null.
                val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
                when {
                    stream != null -> { -> copyDocument(stream, intent.type) }
                    text != null -> {
                        val subject = intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT)?.toString()
                        ({ saveSharedText(text, subject) })
                    }
                    else -> null
                }
            }
            else -> null
        }
    }

    private fun sharedStream(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }

    private fun copyDocument(uri: Uri, intentType: String?): Map<String, Any?> {
        var name = "document"
        try {
            // Only content:// URIs served by other apps are accepted. A
            // file:// URI, or a URI of one of this app's own providers, would
            // let the sender make this app read its own private files.
            if (uri.scheme != ContentResolver.SCHEME_CONTENT || isOwnProvider(uri)) {
                return unreadable(name)
            }

            var size: Long? = null
            val columns = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
            contentResolver.query(uri, columns, null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameColumn = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameColumn >= 0 && !cursor.isNull(nameColumn)) name = cursor.getString(nameColumn)
                    val sizeColumn = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeColumn >= 0 && !cursor.isNull(sizeColumn)) size = cursor.getLong(sizeColumn)
                }
            }
            // The intent's type is the one that matched this app's filter; a
            // provider often reports something generic such as octet-stream.
            name = displayName(name, intentType ?: contentResolver.getType(uri))
            size?.let { if (it > MAX_BYTES) return tooLarge(name, it) }

            val input = contentResolver.openInputStream(uri) ?: return unreadable(name)
            val target = newIncomingFile()
            var total = 0L
            input.use { source ->
                target.outputStream().use { sink ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = source.read(buffer)
                        if (read < 0) break
                        total += read
                        // The provider may report no size, or a wrong one.
                        if (total > MAX_BYTES) break
                        sink.write(buffer, 0, read)
                    }
                }
            }
            if (total > MAX_BYTES) {
                target.delete()
                // Cut off at the limit: the real size is unknown.
                return tooLarge(name, null)
            }
            return mapOf("path" to target.absolutePath, "name" to name)
        } catch (e: Exception) {
            // SecurityException for a missing or expired grant, IOException,
            // or a misbehaving provider. None of them may crash the app.
            return unreadable(name)
        }
    }

    private fun isOwnProvider(uri: Uri): Boolean {
        // "user@authority" names the same provider for a given user, and
        // ContentResolver strips the user part before looking it up. Compare
        // the way it resolves, or "0@<own authority>" would slip through.
        val authority = uri.authority?.substringAfterLast('@')
        if (authority.isNullOrEmpty() || authority.contains(';')) return true
        return packageManager.resolveContentProvider(authority, 0)?.packageName == packageName
    }

    /** Text shared without a file, for example a selection from a browser. */
    private fun saveSharedText(text: String, subject: String?): Map<String, Any?> {
        val base = sanitize(subject ?: "Shared text")
        val name = if (SUPPORTED_EXTENSIONS.any { base.endsWith(".$it", ignoreCase = true) }) base else "$base.md"
        val bytes = text.toByteArray(Charsets.UTF_8)
        if (bytes.size > MAX_BYTES) return tooLarge(name, bytes.size.toLong())
        return try {
            val target = newIncomingFile()
            target.writeBytes(bytes)
            mapOf("path" to target.absolutePath, "name" to name)
        } catch (e: Exception) {
            unreadable(name)
        }
    }

    /**
     * The name shown to the user and checked for its extension. It is never
     * used as a path: copies get generated names.
     */
    private fun displayName(raw: String, mimeType: String?): String {
        val clean = sanitize(raw)
        if (SUPPORTED_EXTENSIONS.any { clean.endsWith(".$it", ignoreCase = true) }) return clean
        // The intent filter only lets Markdown, plain text, HTML and PDF
        // through, so a name like "notes", "server.log" or "release v1.2" is
        // still such a document; give it the extension that matches its type.
        return when (mimeType) {
            "text/markdown", "text/x-markdown" -> "$clean.md"
            "text/plain" -> "$clean.txt"
            "text/html" -> "$clean.html"
            "application/pdf" -> "$clean.pdf"
            else -> clean
        }
    }

    private fun sanitize(name: String): String =
        name.replace(Regex("[\\u0000-\\u001f/\\\\]"), "_").trim().take(255).ifEmpty { "document" }

    private fun incomingDir() = File(cacheDir, "incoming")

    private fun newIncomingFile(): File {
        val dir = incomingDir()
        dir.mkdirs()
        return File(dir, UUID.randomUUID().toString())
    }

    private fun tooLarge(name: String, size: Long?) = mapOf("name" to name, "tooLargeBytes" to size)

    private fun unreadable(name: String) = mapOf("name" to name, "unreadable" to true)

    private companion object {
        const val CHANNEL = "xyz.agle.mdviewer/incoming_files"

        /** Keep in sync with `maxDocumentBytes` in document_loader.dart. */
        const val MAX_BYTES = 10L * 1024 * 1024

        val SUPPORTED_EXTENSIONS = listOf("md", "markdown", "txt", "html", "htm", "pdf")
    }
}
