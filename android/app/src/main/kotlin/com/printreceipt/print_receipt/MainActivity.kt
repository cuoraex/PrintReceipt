package com.printreceipt.print_receipt

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.drawable.ColorDrawable
import android.net.Uri
import android.os.Bundle
import android.provider.DocumentsContract
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val browserChannelName = "com.printreceipt/browser"
    private val bluetoothChannelName = "com.printreceipt/bluetooth"
    private val themeChannelName = "com.printreceipt/theme"
    private val filesChannelName = "com.printreceipt/files"
    private val themePrefsName = "printreceipt_theme_prefs"
    private val themeDarkKey = "is_dark_theme"
    private val launchBgColorKey = "launch_bg_color"

    private val reqCreateBackup = 4101
    private val reqOpenBackup = 4102
    private val reqPickBackupFolder = 4103

    private var bluetoothChannel: MethodChannel? = null
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingBackupContent: String? = null

    private val bluetoothStateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != BluetoothAdapter.ACTION_STATE_CHANGED) return
            val state = intent.getIntExtra(
                BluetoothAdapter.EXTRA_STATE,
                BluetoothAdapter.ERROR,
            )
            when (state) {
                BluetoothAdapter.STATE_OFF,
                BluetoothAdapter.STATE_TURNING_OFF -> {
                    bluetoothChannel?.invokeMethod("onBluetoothStateChanged", false)
                }
                BluetoothAdapter.STATE_ON -> {
                    bluetoothChannel?.invokeMethod("onBluetoothStateChanged", true)
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val prefs = getSharedPreferences(themePrefsName, Context.MODE_PRIVATE)
        if (prefs.contains(launchBgColorKey)) {
            window.setBackgroundDrawable(
                ColorDrawable(prefs.getInt(launchBgColorKey, 0xFFE7E7E1.toInt())),
            )
        } else if (prefs.contains(themeDarkKey)) {
            val isDark = prefs.getBoolean(themeDarkKey, false)
            window.setBackgroundDrawable(
                ColorDrawable(if (isDark) 0xFF1E201E.toInt() else 0xFFE7E7E1.toInt()),
            )
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, browserChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "openUrl") {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                } else {
                    result.notImplemented()
                }
            }

        bluetoothChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            bluetoothChannelName,
        )
        registerReceiver(
            bluetoothStateReceiver,
            IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED),
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, themeChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setDarkTheme" -> {
                        try {
                            val isDark = call.argument<Boolean>("isDark") ?: false
                            val color = (call.argument<Any>("launchBgColor") as? Number)?.toInt()
                                ?: if (isDark) 0xFF1E201E.toInt() else 0xFFE7E7E1.toInt()
                            getSharedPreferences(themePrefsName, Context.MODE_PRIVATE)
                                .edit()
                                .putBoolean(themeDarkKey, isDark)
                                .putInt(launchBgColorKey, color)
                                .apply()
                            window.setBackgroundDrawable(ColorDrawable(color))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "minimizeApp" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, filesChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveJsonFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "printreceipt_backup.json"
                        val content = call.argument<String>("content") ?: ""
                        if (pendingFileResult != null) {
                            result.error("BUSY", "Operasi file lain sedang berjalan", null)
                            return@setMethodCallHandler
                        }
                        pendingFileResult = result
                        pendingBackupContent = content
                        try {
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/json"
                                putExtra(Intent.EXTRA_TITLE, fileName)
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, reqCreateBackup)
                        } catch (e: Exception) {
                            pendingFileResult = null
                            pendingBackupContent = null
                            result.error("LAUNCH_FAILED", e.message, null)
                        }
                    }
                    "pickJsonFile" -> {
                        if (pendingFileResult != null) {
                            result.error("BUSY", "Operasi file lain sedang berjalan", null)
                            return@setMethodCallHandler
                        }
                        pendingFileResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                putExtra(
                                    Intent.EXTRA_MIME_TYPES,
                                    arrayOf("application/json", "text/plain", "application/octet-stream"),
                                )
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, reqOpenBackup)
                        } catch (e: Exception) {
                            pendingFileResult = null
                            result.error("LAUNCH_FAILED", e.message, null)
                        }
                    }
                    "pickBackupFolder" -> {
                        if (pendingFileResult != null) {
                            result.error("BUSY", "Operasi file lain sedang berjalan", null)
                            return@setMethodCallHandler
                        }
                        pendingFileResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                        Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
                                )
                            }
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, reqPickBackupFolder)
                        } catch (e: Exception) {
                            pendingFileResult = null
                            result.error("LAUNCH_FAILED", e.message, null)
                        }
                    }
                    "writeAutoBackup" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val content = call.argument<String>("content") ?: ""
                        if (treeUriStr.isNullOrBlank()) {
                            result.error("FOLDER_UNAVAILABLE", "Folder cadangan belum dipilih", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                performAutoBackupToTree(
                                    treeUri = Uri.parse(treeUriStr),
                                    content = content,
                                )
                                runOnUiThread { result.success(true) }
                            } catch (e: SecurityException) {
                                runOnUiThread {
                                    result.error(
                                        "FOLDER_UNAVAILABLE",
                                        "Izin folder cadangan hilang atau folder dihapus.",
                                        null,
                                    )
                                }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "FOLDER_UNAVAILABLE",
                                        e.message ?: "Gagal menulis ke folder cadangan.",
                                        null,
                                    )
                                }
                            }
                        }.start()
                    }
                    "shareImageFile" -> {
                        val filePath = call.argument<String>("filePath")
                        val title = call.argument<String>("title") ?: "Bagikan Struk"
                        if (filePath.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            val srcFile = File(filePath)
                            val shareDir = File(cacheDir, "shared_receipts")
                            if (!shareDir.exists()) shareDir.mkdirs()
                            val destFile = File(shareDir, srcFile.name)
                            if (srcFile.absolutePath != destFile.absolutePath) {
                                srcFile.copyTo(destFile, overwrite = true)
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                destFile,
                            )
                            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(shareIntent, title))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun performAutoBackupToTree(
        treeUri: Uri,
        content: String,
    ) {
        val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
        val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)

        val fileName = "PrintReceipt_AutoBackup.json"
        var existingUri: Uri? = null
        contentResolver.query(
            childrenUri,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            ),
            null,
            null,
            null,
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            while (cursor.moveToNext()) {
                if (idIdx >= 0 && nameIdx >= 0) {
                    val docId = cursor.getString(idIdx) ?: continue
                    val name = cursor.getString(nameIdx) ?: continue
                    if (name == fileName) {
                        existingUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                        break
                    }
                }
            }
        } ?: throw IllegalStateException("Folder cadangan tidak dapat diakses.")

        val targetUri = existingUri ?: DocumentsContract.createDocument(
            contentResolver,
            parentDocUri,
            "application/json",
            fileName,
        ) ?: throw IllegalStateException("Gagal membuat file $fileName")

        val bytes = content.toByteArray(Charsets.UTF_8)
        val out = contentResolver.openOutputStream(targetUri, "wt")
            ?: contentResolver.openOutputStream(targetUri)
            ?: throw IllegalStateException("Gagal membuka file $fileName")
        out.use {
            it.write(bytes)
            it.flush()
        }
    }

    private fun extractFriendlyFolderLabel(treeUri: Uri): String {
        return try {
            val docId = DocumentsContract.getTreeDocumentId(treeUri)
            val cleaned = docId
                .replaceFirst("primary:", "Penyimpanan Internal/")
                .replace(":", "/")
            if (cleaned.isBlank()) "Folder Pilihan" else cleaned
        } catch (_: Exception) {
            treeUri.lastPathSegment ?: "Folder Pilihan"
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            reqCreateBackup -> {
                val callback = pendingFileResult
                val content = pendingBackupContent
                pendingFileResult = null
                pendingBackupContent = null
                if (callback == null) return
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    callback.success(false)
                    return
                }
                try {
                    contentResolver.openOutputStream(data.data!!)?.use { out ->
                        out.write((content ?: "").toByteArray(Charsets.UTF_8))
                        out.flush()
                    }
                    callback.success(true)
                } catch (e: Exception) {
                    callback.error("WRITE_FAILED", e.message, null)
                }
            }
            reqOpenBackup -> {
                val callback = pendingFileResult
                pendingFileResult = null
                if (callback == null) return
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    callback.success(null)
                    return
                }
                try {
                    val text = contentResolver.openInputStream(data.data!!)?.use { input ->
                        input.bufferedReader(Charsets.UTF_8).readText()
                    }
                    callback.success(text)
                } catch (e: Exception) {
                    callback.error("READ_FAILED", e.message, null)
                }
            }
            reqPickBackupFolder -> {
                val callback = pendingFileResult
                pendingFileResult = null
                if (callback == null) return
                val treeUri = data?.data
                if (resultCode != Activity.RESULT_OK || treeUri == null) {
                    callback.success(null)
                    return
                }
                try {
                    val takeFlags = (data.flags and
                        (Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION))
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        if (takeFlags != 0) takeFlags else (
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                            ),
                    )
                    callback.success(
                        mapOf(
                            "uri" to treeUri.toString(),
                            "label" to extractFriendlyFolderLabel(treeUri),
                        ),
                    )
                } catch (e: Exception) {
                    callback.error("FOLDER_PERMISSION_FAILED", e.message, null)
                }
            }
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(bluetoothStateReceiver)
        } catch (_: Exception) {
            // Receiver already unregistered.
        }
        super.onDestroy()
    }
}
