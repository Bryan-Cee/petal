package app.petaljournal.petal

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "petal/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "journalDirectory") {
                    result.success(noBackupFilesDir.absolutePath)
                } else {
                    result.notImplemented()
                }
            }
    }
}
