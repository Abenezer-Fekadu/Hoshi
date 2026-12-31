package dev.hoshi.hoshi

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.provider.Settings
import androidx.activity.result.contract.ActivityResultContracts.OpenDocumentTree
import androidx.activity.result.contract.ActivityResultContracts.RequestPermission
import androidx.activity.result.contract.ActivityResultContracts.StartActivityForResult
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.nio.ByteBuffer

/**
 * Folders the person chose with Android's own dialog. The other side is
 * `folders.dart`. Has to be created together with the activity.
 */
class Folders(private val activity: FlutterFragmentActivity) {
    private val resolver get() = activity.contentResolver
    private var picking: MethodChannel.Result? = null
    private val picker = activity.registerForActivityResult(OpenDocumentTree()) { uri ->
        // Without this the permission ends when the phone restarts.
        uri?.let {
            resolver.takePersistableUriPermission(it, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        picking?.success(uri?.toString())
        picking = null
    }

    /** A folder to put downloads into. They are written as ordinary files. */
    private val placePicker = activity.registerForActivityResult(OpenDocumentTree()) { uri ->
        placing?.success(uri?.let(::placeOf))
        placing = null
    }
    private var placing: MethodChannel.Result? = null

    private val filesPage = activity.registerForActivityResult(StartActivityForResult()) {
        answerAllowed()
    }
    private val filesQuestion = activity.registerForActivityResult(RequestPermission()) {
        answerAllowed()
    }
    private var allowing: MethodChannel.Result? = null

    private fun answerAllowed() {
        allowing?.success(mayWriteAnywhere(activity))
        allowing = null
    }

    private val open = HashMap<Int, ParcelFileDescriptor>()
    private var opened = 0

    fun listen(messenger: BinaryMessenger) {
        MethodChannel(messenger, "hoshi/folders").setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> answer(result, later = true) {
                    picking?.success(null)
                    picking = result
                    picker.launch(null)
                }
                "pickPlace" -> answer(result, later = true) {
                    placing?.success(null)
                    placing = result
                    placePicker.launch(null)
                }
                "allowFiles" -> answer(result, later = true) {
                    allowing?.success(false)
                    allowing = result
                    askForFiles()
                }
                "forget" -> answer(result) {
                    try {
                        resolver.releasePersistableUriPermission(
                            Uri.parse(call.arguments as String),
                            Intent.FLAG_GRANT_READ_URI_PERMISSION,
                        )
                    } catch (e: SecurityException) {
                        // It was taken back in the settings already.
                    }
                    null
                }
                else -> result.notImplemented()
            }
        }
        // Reading must not hold up what is on screen.
        MethodChannel(
            messenger,
            "hoshi/files",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "list" -> answer(result) {
                    list(Uri.parse(call.argument("folder")), call.argument("depth")!!)
                }
                "open" -> answer(result) {
                    val file = resolver.openFileDescriptor(Uri.parse(call.arguments as String), "r")
                        ?: throw FileNotFoundException()
                    open[++opened] = file
                    listOf<Number>(opened, file.statSize)
                }
                "read" -> answer(result) {
                    val (handle, offset, length) = call.arguments<List<Number>>()!!
                    read(open.getValue(handle.toInt()), offset.toLong(), length.toInt())
                }
                "close" -> answer(result) {
                    open.remove(call.arguments as Int)?.close()
                    null
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun askForFiles() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            filesQuestion.launch(Manifest.permission.WRITE_EXTERNAL_STORAGE)
            return
        }
        try {
            filesPage.launch(filesPageOf(activity.packageName))
        } catch (e: android.content.ActivityNotFoundException) {
            filesPage.launch(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
        }
    }

    /**
     * Where a chosen folder is on the storage, and whether there is nothing in
     * it. The path is empty for one that is not on this device.
     */
    private fun placeOf(tree: Uri): Map<String, Any> {
        val id = DocumentsContract.getTreeDocumentId(tree)
        val (volume, below) = id.substringBefore(':') to id.substringAfter(':', "")
        val folder = when {
            volume == "raw" -> File(below)
            tree.authority != "com.android.externalstorage.documents" -> null
            volume == "primary" -> File(Environment.getExternalStorageDirectory(), below)
            volume == "home" -> File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS),
                below,
            )
            else -> File("/storage/$volume", below)
        }
        val empty = try {
            resolver.query(
                DocumentsContract.buildChildDocumentsUriUsingTree(tree, id),
                arrayOf(Document.COLUMN_DOCUMENT_ID),
                null,
                null,
                null,
            )?.use { it.count == 0 } ?: false
        } catch (e: Exception) {
            false
        }
        return mapOf("path" to (folder?.path?.trimEnd('/') ?: ""), "empty" to empty)
    }

    private fun answer(result: MethodChannel.Result, later: Boolean = false, action: () -> Any?) {
        try {
            val value = action()
            if (!later) result.success(value)
        } catch (e: Exception) {
            result.error("folders", e.toString(), null)
        }
    }

    private fun read(file: ParcelFileDescriptor, offset: Long, length: Int): ByteArray {
        val buffer = ByteBuffer.allocate(length)
        // Not closed: that would close the file itself.
        val channel = FileInputStream(file.fileDescriptor).channel
        while (buffer.hasRemaining()) {
            if (channel.read(buffer, offset + buffer.position()) < 0) break
        }
        check(!buffer.hasRemaining()) { "The file ended early" }
        return buffer.array()
    }

    /** Path, address, size and time of every file in the folder and below. */
    private fun list(folder: Uri, depth: Int): List<List<Any>> {
        val found = ArrayList<List<Any>>()
        fun visit(id: String, path: String, left: Int) {
            val below = ArrayList<Pair<String, String>>()
            resolver.query(
                DocumentsContract.buildChildDocumentsUriUsingTree(folder, id),
                arrayOf(
                    Document.COLUMN_DOCUMENT_ID,
                    Document.COLUMN_DISPLAY_NAME,
                    Document.COLUMN_MIME_TYPE,
                    Document.COLUMN_SIZE,
                    Document.COLUMN_LAST_MODIFIED,
                ),
                null,
                null,
                null,
            )?.use {
                while (it.moveToNext()) {
                    val name = it.getString(1) ?: continue
                    if (name.startsWith(".")) continue
                    val own = path + name
                    if (it.getString(2) == Document.MIME_TYPE_DIR) {
                        below.add(it.getString(0) to "$own/")
                    } else {
                        val uri = DocumentsContract.buildDocumentUriUsingTree(folder, it.getString(0))
                        found.add(listOf(own, uri.toString(), it.getLong(3), it.getLong(4)))
                    }
                }
            } ?: throw FileNotFoundException(path)
            if (left > 0) for ((next, name) in below) visit(next, name, left - 1)
        }
        visit(DocumentsContract.getTreeDocumentId(folder), "", depth)
        return found
    }
}

/** Whether downloads can go to any folder, and not only to those for all apps. */
fun mayWriteAnywhere(context: Context): Boolean =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        Environment.isExternalStorageManager()
    } else {
        context.checkCallingOrSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
    }

@RequiresApi(Build.VERSION_CODES.R)
fun filesPageOf(app: String) =
    Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:$app"))
