package com.zadaldhaker.app

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * Lightweight, zero-dependency Android PDF renderer strictly for Section 3
 * ("مكتبة الكتب والمتون العلمية"). Renders crisp page bitmaps on a worker thread
 * using Android's built-in PdfRenderer (API 21+).
 */
class NahhasPdfBridge : MethodChannel.MethodCallHandler {
    private val lock = Any()
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var activePath: String? = null
    private var fileDescriptor: ParcelFileDescriptor? = null
    private var renderer: PdfRenderer? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> {
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_PATH", "PDF path is empty", null)
                    return
                }
                executor.execute {
                    try {
                        val info = openInternal(path)
                        mainHandler.post { result.success(info) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("OPEN_FAILED", e.message, null) }
                    }
                }
            }
            "renderPage" -> {
                val path = call.argument<String>("path")
                val pageIndex = call.argument<Int>("pageIndex") ?: 0
                val widthPx = (call.argument<Int>("widthPx") ?: 1240).coerceIn(320, 2600)
                if (path.isNullOrBlank()) {
                    result.error("INVALID_PATH", "PDF path is empty", null)
                    return
                }
                executor.execute {
                    try {
                        val bytes = renderPageInternal(path, pageIndex, widthPx)
                        mainHandler.post { result.success(bytes) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("RENDER_FAILED", e.message, null) }
                    }
                }
            }
            "close" -> {
                executor.execute {
                    closeInternal()
                    mainHandler.post { result.success(true) }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun openInternal(path: String): Map<String, Any> {
        synchronized(lock) {
            val file = File(path)
            if (!file.exists()) {
                throw IllegalArgumentException("PDF file does not exist")
            }
            if (activePath != path || renderer == null) {
                closeLocked()
                val fd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
                val pdf = PdfRenderer(fd)
                fileDescriptor = fd
                renderer = pdf
                activePath = path
            }
            val pdf = renderer!!
            val pageCount = pdf.pageCount
            var firstRatio = 0.707
            if (pageCount > 0) {
                val page = pdf.openPage(0)
                try {
                    if (page.height > 0) {
                        firstRatio = page.width.toDouble() / page.height.toDouble()
                    }
                } finally {
                    page.close()
                }
            }
            return mapOf(
                "pageCount" to pageCount,
                "aspectRatio" to firstRatio,
            )
        }
    }

    private fun renderPageInternal(path: String, pageIndex: Int, targetWidth: Int): ByteArray {
        synchronized(lock) {
            if (activePath != path || renderer == null) {
                openInternal(path)
            }
            val pdf = renderer ?: throw IllegalStateException("Renderer not initialized")
            if (pageIndex < 0 || pageIndex >= pdf.pageCount) {
                throw IndexOutOfBoundsException("Page index $pageIndex out of bounds")
            }
            val page = pdf.openPage(pageIndex)
            try {
                val srcW = page.width.coerceAtLeast(1)
                val srcH = page.height.coerceAtLeast(1)
                val targetHeight = (targetWidth.toLong() * srcH / srcW).toInt().coerceIn(320, 3800)
                val bitmap = Bitmap.createBitmap(targetWidth, targetHeight, Bitmap.Config.ARGB_8888)
                try {
                    val canvas = Canvas(bitmap)
                    canvas.drawColor(Color.WHITE)
                    page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    val out = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.PNG, 95, out)
                    return out.toByteArray()
                } finally {
                    bitmap.recycle()
                }
            } finally {
                page.close()
            }
        }
    }

    fun close() {
        executor.execute {
            closeInternal()
            executor.shutdown()
        }
    }

    private fun closeInternal() {
        synchronized(lock) {
            closeLocked()
        }
    }

    private fun closeLocked() {
        try {
            renderer?.close()
        } catch (_: Exception) {
        }
        try {
            fileDescriptor?.close()
        } catch (_: Exception) {
        }
        renderer = null
        fileDescriptor = null
        activePath = null
    }
}
