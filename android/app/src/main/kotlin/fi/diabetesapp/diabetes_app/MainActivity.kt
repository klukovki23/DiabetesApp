package fi.diabetesapp.diabetes_app

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.health.connect.HealthConnectManager
import android.health.connect.HealthPermissions
import android.os.Build
import android.util.AtomicFile
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.InputStream
import java.time.LocalDate
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private var pendingPick: MethodChannel.Result? = null
    private var pendingSamsungDay: Pair<String, MethodChannel.Result>? = null
    private val journal get() = AtomicFile(File(noBackupFilesDir, "journal.json"))

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fi.diabetesapp/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "load" -> fileWork(result) {
                        try {
                            journal.openRead().use(::readText)
                        } catch (error: FileNotFoundException) {
                            if (journal.baseFile.exists()) throw error
                            null
                        }
                    }
                    "save" -> {
                        val contents = call.arguments as String
                        fileWork(result) { save(contents) }
                    }
                    "pick" -> pick(call.arguments as Boolean, result)
                    "share" -> share(call.arguments as String, result)
                    "readSamsungDay" -> readSamsungDay(call.arguments as String, result, requestAccess = true)
                    else -> result.notImplemented()
                }
            }
    }

    private fun readSamsungDay(date: String, result: MethodChannel.Result, requestAccess: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            result.error("unsupported", null, null)
            return
        }
        val manager = getSystemService(HealthConnectManager::class.java)
        if (manager == null) {
            result.error("unsupported", null, null)
            return
        }
        val samsung = SamsungHealth(this, manager)
        val hasAccess = samsung.permissions.any(samsung::granted)
        val needed = when {
            !hasAccess -> samsung.permissions
            !samsung.granted(HealthPermissions.READ_STEPS) -> arrayOf(HealthPermissions.READ_STEPS)
            else -> emptyArray()
        }
        if (requestAccess && needed.isNotEmpty()) {
            if (pendingSamsungDay != null) {
                result.error("busy", null, null)
                return
            }
            pendingSamsungDay = date to result
            try {
                requestPermissions(needed, HEALTH_PERMISSIONS)
            } catch (error: Exception) {
                pendingSamsungDay = null
                result.error("unsupported", null, null)
            }
            return
        }
        if (!hasAccess) {
            result.error("permission_denied", null, null)
            return
        }
        fileWork(result) { samsung.readDay(LocalDate.parse(date)) }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != HEALTH_PERMISSIONS) return
        val (date, result) = pendingSamsungDay ?: return
        pendingSamsungDay = null
        window.decorView.post { readSamsungDay(date, result, requestAccess = false) }
    }

    private fun save(contents: String): Any? {
        val bytes = contents.toByteArray(Charsets.UTF_8)
        require(bytes.size <= MAX_BYTES)
        val file = journal
        val stream = file.startWrite()
        try {
            stream.write(bytes)
            file.finishWrite(stream)
        } catch (error: Exception) {
            file.failWrite(stream)
            throw error
        }
        return null
    }

    @Suppress("DEPRECATION")
    private fun pick(csv: Boolean, result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", null, null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = if (csv) "*/*" else "application/json"
        }
        pendingPick = result
        try {
            startActivityForResult(intent, PICK_FILE)
        } catch (error: Exception) {
            pendingPick = null
            result.error("file_error", null, null)
        }
    }

    @Deprecated("Uses FlutterActivity's activity result callback for the document picker")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_FILE) return
        val result = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        fileWork(result) {
            val input = contentResolver.openInputStream(uri) ?: throw FileNotFoundException()
            input.use(::readText)
        }
    }

    private fun share(contents: String, result: MethodChannel.Result) {
        worker.execute {
            try {
                val root = File(cacheDir, "exports")
                val expiry = System.currentTimeMillis() - 24 * 60 * 60 * 1000
                root.listFiles()?.filter { it.lastModified() < expiry }?.forEach { it.deleteRecursively() }
                val directory = File(root, UUID.randomUUID().toString())
                check(directory.mkdirs())
                val file = File(directory, "diabetespaivakirja.json")
                file.writeText(contents)
                val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "application/json"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    clipData = ClipData.newRawUri("GlucoseBuddy", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                runOnUiThread {
                    try {
                        startActivity(Intent.createChooser(send, "Jaa tiedot"))
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("file_error", null, null)
                    }
                }
            } catch (error: Exception) {
                runOnUiThread { result.error("file_error", null, null) }
            }
        }
    }

    private fun fileWork(result: MethodChannel.Result, action: () -> Any?) {
        worker.execute {
            try {
                val value = action()
                runOnUiThread { result.success(value) }
            } catch (error: Exception) {
                runOnUiThread { result.error("file_error", null, null) }
            }
        }
    }

    private fun readText(input: InputStream): String {
        val contents = ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while (true) {
            val length = input.read(buffer)
            if (length == -1) break
            require(contents.size() + length <= MAX_BYTES)
            contents.write(buffer, 0, length)
        }
        return contents.toByteArray().decodeToString(throwOnInvalidSequence = true)
    }

    override fun onDestroy() {
        pendingPick?.success(null)
        pendingPick = null
        pendingSamsungDay?.second?.error("cancelled", null, null)
        pendingSamsungDay = null
        worker.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val PICK_FILE = 4100
        private const val HEALTH_PERMISSIONS = 4101
        private const val MAX_BYTES = 16 * 1024 * 1024
    }
}
