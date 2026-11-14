package com.example.mdviewer

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Renders PDF pages for Dart with the renderer Android ships. See
 * `pdf_document.dart` for the Dart side and the payload shapes.
 *
 * Every open, render and close runs on one single-thread executor:
 * [PdfRenderer] is not thread safe and allows only one open page, and the
 * serialization also means a close can never race a render. Results are
 * posted back on the main thread, as the channel requires.
 */
class PdfChannel : MethodChannel.MethodCallHandler {
    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** Open documents by the id Dart holds. Touched only on [executor]. */
    private val documents = mutableMapOf<Int, Document>()
    private var nextId = 1

    private class Document(val descriptor: ParcelFileDescriptor, val renderer: PdfRenderer) {
        fun close() {
            runCatching { renderer.close() }
            runCatching { descriptor.close() }
        }
    }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    fun dispose() {
        executor.execute {
            documents.values.forEach { it.close() }
            documents.clear()
        }
        executor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> {
                val path = call.argument<String>("path")
                if (path == null) {
                    result.success(UNREADABLE)
                    return
                }
                run(result) { open(path) }
            }
            "render" -> {
                val id = call.argument<Int>("id")
                val page = call.argument<Int>("page")
                val width = call.argument<Int>("width")
                if (id == null || page == null || width == null) {
                    result.error("render", "bad arguments", null)
                    return
                }
                run(result) { render(id, page, width) }
            }
            "close" -> {
                val id = call.argument<Int>("id")
                executor.execute { if (id != null) documents.remove(id)?.close() }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Runs [work] on the executor and answers [result] on the main thread. */
    private fun run(result: MethodChannel.Result, work: () -> Any?) {
        executor.execute {
            val payload = runCatching(work).getOrNull()
            main.post {
                if (payload != null) result.success(payload) else result.error("pdf", "failed", null)
            }
        }
    }

    private fun open(path: String): Map<String, Any?> {
        val descriptor = try {
            ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (e: Exception) {
            return UNREADABLE
        }
        val renderer = try {
            PdfRenderer(descriptor)
        } catch (e: SecurityException) {
            // How PdfRenderer reports a password-protected document.
            descriptor.close()
            return mapOf("error" to "protected")
        } catch (e: Exception) {
            descriptor.close()
            return UNREADABLE
        }
        val count = renderer.pageCount
        if (count == 0) {
            renderer.close()
            descriptor.close()
            return UNREADABLE
        }
        // All sizes up front, in points: cheap (no rasterizing), and the list
        // can lay every page out before any page is rendered.
        val sizes = DoubleArray(count * 2)
        try {
            for (index in 0 until count) {
                renderer.openPage(index).use { page ->
                    sizes[2 * index] = page.width.toDouble()
                    sizes[2 * index + 1] = page.height.toDouble()
                }
            }
        } catch (e: Exception) {
            renderer.close()
            descriptor.close()
            return UNREADABLE
        }
        val id = nextId++
        documents[id] = Document(descriptor, renderer)
        return mapOf("id" to id, "pageSizes" to sizes)
    }

    /** PNG bytes of one page, [width] pixels wide, or null when it fails. */
    private fun render(id: Int, pageIndex: Int, width: Int): ByteArray? {
        val document = documents[id] ?: return null
        if (pageIndex < 0 || pageIndex >= document.renderer.pageCount) return null
        document.renderer.openPage(pageIndex).use { page ->
            if (page.width <= 0 || page.height <= 0) return null
            var w = width.coerceIn(1, MAX_RENDER_WIDTH)
            var h = (w.toLong() * page.height / page.width).toInt().coerceAtLeast(1)
            // A hostile page can be absurdly tall for its width; capping only
            // the width would still allow an enormous bitmap. Scale down to
            // keep the pixel count bounded.
            if (h > MAX_RENDER_HEIGHT) {
                w = (w.toLong() * MAX_RENDER_HEIGHT / h).toInt().coerceAtLeast(1)
                h = MAX_RENDER_HEIGHT
            }
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            try {
                // PdfRenderer leaves uncovered areas transparent.
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                val out = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                return out.toByteArray()
            } finally {
                bitmap.recycle()
            }
        }
    }

    private companion object {
        const val CHANNEL = "com.example.mdviewer/pdf"

        /** Keep in sync with `maxRenderWidth` in pdf_viewer_screen.dart. */
        const val MAX_RENDER_WIDTH = 2048

        /**
         * Tallest bitmap one page may produce, whatever its aspect ratio.
         * Caps a render at 2048x4096 ARGB_8888 = 32 MB. Keep in sync with
         * `maxRenderHeight` in `PdfPlugin` (AppDelegate.swift).
         */
        const val MAX_RENDER_HEIGHT = 4096

        val UNREADABLE = mapOf<String, Any?>("error" to "unreadable")
    }
}
