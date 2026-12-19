package app.petaljournal.petal

import android.app.Activity
import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.DocumentsContract
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private data class Export(val contents: ByteArray, val result: MethodChannel.Result)
    private var pendingExport: Export? = null
    private var pendingPermission: MethodChannel.Result? = null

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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "petal/reminders")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "permission" -> {
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                                    PackageManager.PERMISSION_GRANTED
                            ) {
                                if (pendingPermission != null) {
                                    result.error("reminders", "Permission request in progress", null)
                                } else {
                                    pendingPermission = result
                                    requestPermissions(
                                        arrayOf(Manifest.permission.POST_NOTIFICATIONS), 702
                                    )
                                }
                            } else {
                                result.success(LocalReminders.allowed(this))
                            }
                        }
                        "schedule" -> {
                            val days = call.argument<List<String>>("days")
                                ?: throw IllegalArgumentException("Missing reminder dates")
                            result.success(LocalReminders.schedule(this, days))
                        }
                        "openSettings" -> {
                            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            })
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    pendingPermission = null
                    result.error("reminders", "Cannot update reminders", null)
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 702) return
        val result = pendingPermission
        pendingPermission = null
        result?.success(LocalReminders.allowed(this))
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
