package com.kkeujeok_ida.app

import android.app.LocaleManager
import android.content.Intent
import android.graphics.Rect
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.os.Build
import android.os.LocaleList
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.WindowInsets
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    // A PDF another app opened or shared with us; Dart takes it once it is ready
    // (after sign-in), so it is kept here until then.
    private var pendingPdf: Uri? = null

    // The pen input diagnostic screen: raw events, before Flutter converts them.
    private var penDiag: MethodChannel? = null
    private var penDiagOn = false
    private var penDiagLast = ""

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        diagMotion("touch", event)
        val fixed = withStylusButtons(event) ?: return super.dispatchTouchEvent(event)
        return try {
            super.dispatchTouchEvent(fixed)
        } finally {
            fixed.recycle()
        }
    }

    override fun dispatchGenericMotionEvent(event: MotionEvent): Boolean {
        diagMotion("generic", event)
        return super.dispatchGenericMotionEvent(event)
    }

    private var penKey: MethodChannel? = null

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        // The Lenovo pen button is a key of its own device; Dart picks it out.
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
            penKey?.invokeMethod("key", mapOf("code" to event.keyCode, "device" to event.device?.name))
        }
        if (penDiagOn) {
            diag("key action=${event.action} code=${KeyEvent.keyCodeToString(event.keyCode)} " +
                "scan=${event.scanCode} device=${event.device?.name}")
        }
        return super.dispatchKeyEvent(event)
    }

    private fun diagMotion(from: String, event: MotionEvent) {
        if (!penDiagOn || event.getToolType(0) == MotionEvent.TOOL_TYPE_FINGER) return
        diag("$from action=${event.actionMasked} tool=${event.getToolType(0)} " +
            "buttonState=0x${Integer.toHexString(event.buttonState)} device=${event.device?.name}")
    }

    // Repeats (a move or hover stream) are sent once.
    private fun diag(line: String) {
        if (line == penDiagLast) return
        penDiagLast = line
        penDiag?.invokeMethod("event", line)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity gets its old intent again: not a new share.
        if (savedInstanceState == null) takePdfIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        takePdfIntent(intent)
    }

    private fun takePdfIntent(intent: Intent?) {
        if (intent == null) return
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND ->
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                else @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
            else -> null
        }
        if (uri != null) pendingPdf = uri
    }

    private fun displayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0)?.let { n -> return n }
        }
        return uri.lastPathSegment?.substringAfterLast('/') ?: "document.pdf"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Mirrors the in-app language choice into the system per-app language
        // setting (API 33+). A null tag clears it, i.e. "follow system".
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kkeujeok_ida.app/locale")
            .setMethodCallHandler { call, result ->
                if (call.method != "setApplicationLocales") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    try {
                        val tag = call.arguments as String?
                        getSystemService(LocaleManager::class.java).applicationLocales =
                            if (tag == null) LocaleList.getEmptyLocaleList()
                            else LocaleList.forLanguageTags(tag)
                    } catch (e: Exception) {
                        result.error("locale", e.message, null)
                        return@setMethodCallHandler
                    }
                }
                result.success(null)
            }

        penKey = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kkeujeok_ida.app/penKey")

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kkeujeok_ida.app/window")
            .setMethodCallHandler { call, result ->
                if (call.method != "captionTop") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val top = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !isInMultiWindowMode)
                    window.decorView.rootWindowInsets
                        ?.getInsets(WindowInsets.Type.captionBar())?.top ?: 0
                else 0
                result.success(top)
            }

        penDiag = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kkeujeok_ida.app/penDiag")
        penDiag?.setMethodCallHandler { call, result ->
            if (call.method != "setEnabled") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            penDiagOn = call.arguments == true
            penDiagLast = ""
            result.success(null)
        }

        // Keeps the system back gesture off the given screen-pixel rects
        // (an empty list lifts it).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kkeujeok_ida.app/gesture")
            .setMethodCallHandler { call, result ->
                if (call.method != "setExclusionRects") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val rects = (call.arguments as List<*>).map { r ->
                        val v = (r as List<*>).map { (it as Number).toInt() }
                        Rect(v[0], v[1], v[2], v[3])
                    }
                    window.decorView.systemGestureExclusionRects = rects
                    result.success(null)
                } catch (e: Exception) {
                    result.error("gesture", e.message, null)
                }
            }

        // The PDF another app opened or shared: copied to the cache folder (a
        // stream copy, off the main thread) and handed over once.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kkeujeok_ida.app/pdf")
            .setMethodCallHandler { call, result ->
                if (call.method != "takePending") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val uri = pendingPdf
                pendingPdf = null
                if (uri == null) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                Thread {
                    try {
                        val name = displayName(uri)
                        val dir = File(cacheDir, "shared_pdf").apply { mkdirs() }
                        // One file per share: a second share cannot overwrite it
                        // while the first is imported; Dart deletes it after.
                        val out = File.createTempFile("share", ".pdf", dir)
                        try {
                            contentResolver.openInputStream(uri)!!.use { i ->
                                out.outputStream().use { o -> i.copyTo(o) }
                            }
                        } catch (e: Exception) {
                            out.delete()
                            throw e
                        }
                        runOnUiThread { result.success(mapOf("path" to out.path, "name" to name)) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("pdf", e.message, null) }
                    }
                }.start()
            }
    }
}
