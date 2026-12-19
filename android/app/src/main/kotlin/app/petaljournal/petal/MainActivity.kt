package app.petaljournal.petal

import android.app.Activity
import android.content.Intent
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private data class Export(val contents: ByteArray, val result: MethodChannel.Result)
    private var pendingExport: Export? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "petal/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "journalDirectory") {
                    result.success(noBackupFilesDir.absolutePath)
                } else if (call.method == "exportJournal") {
                    val fileName = call.argument<String>("fileName")
                    val mimeType = call.argument<String>("mimeType")
                    val contents = call.argument<ByteArray>("bytes")
                    if (fileName == null || mimeType == null || contents == null) {
                        result.error("export", "Invalid export", null)
                    } else if (pendingExport != null) {
                        result.error("export", "Export already in progress", null)
                    } else {
                        pendingExport = Export(contents, result)
                        try {
                            startActivityForResult(
                                Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = mimeType
                                    putExtra(Intent.EXTRA_TITLE, fileName)
                                },
                                701
                            )
                        } catch (_: Exception) {
                            pendingExport = null
                            result.error("export", "Cannot open file picker", null)
                        }
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 701) return
        val export = pendingExport ?: return
        if (resultCode != Activity.RESULT_OK) {
            pendingExport = null
            export.result.success(false)
            return
        }
        val uri = data?.data
        if (uri == null) {
            pendingExport = null
            export.result.error("export", "No export location", null)
            return
        }
        Thread {
            try {
                val stream = contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("Cannot open export location")
                stream.use { it.write(export.contents) }
                runOnUiThread {
                    pendingExport = null
                    export.result.success(true)
                }
            } catch (_: Exception) {
                try {
                    DocumentsContract.deleteDocument(contentResolver, uri)
                } catch (_: Exception) {
                    // Some providers do not allow removal of an incomplete export.
                }
                runOnUiThread {
                    pendingExport = null
                    export.result.error("export", "Cannot write export", null)
                }
            }
        }.start()
    }
}
