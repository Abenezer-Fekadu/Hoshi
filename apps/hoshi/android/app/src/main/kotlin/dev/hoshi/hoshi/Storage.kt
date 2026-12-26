package dev.hoshi.hoshi

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Where downloads can be kept, and which other apps can fetch them. The other
 * sides are `places.dart` and `other_app.dart`.
 */
class Storage(private val activity: Activity) {
    /** Kept in step with `queries` in the manifest. */
    private val downloaders = mapOf(
        "idm.internet.download.manager.plus" to "1DM+",
        "idm.internet.download.manager" to "1DM",
        "idm.internet.download.manager.adm.lite" to "1DM Lite",
        "com.dv.adm" to "ADM",
        "com.dv.adm.pay" to "ADM Pro",
        "org.freedownloadmanager.fdm" to "Free Download Manager",
        "com.junkfood.seal" to "Seal",
    )

    fun listen(messenger: BinaryMessenger) {
        MethodChannel(messenger, "hoshi/storage").setMethodCallHandler { call, result ->
            when (call.method) {
                "places" -> result.success(places())
                "space" -> try {
                    val space = StatFs(call.arguments as String)
                    result.success(listOf(space.availableBytes, space.totalBytes))
                } catch (e: IllegalArgumentException) {
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, "hoshi/downloader").setMethodCallHandler { call, result ->
            when (call.method) {
                "apps" -> result.success(downloaders.filterKeys(::isHere))
                "send" -> result.success(
                    send(
                        Uri.parse(call.argument<String>("url")),
                        call.argument<String>("app"),
                        call.argument<String>("name")!!,
                        call.argument<Map<String, String>>("headers") ?: emptyMap(),
                    ),
                )
                else -> result.notImplemented()
            }
        }
    }

    private fun isHere(app: String) =
        activity.packageManager.getLaunchIntentForPackage(app) != null

    private fun places(): List<Map<String, String>> = buildList {
        activity.getExternalFilesDirs(null).filterNotNull().forEachIndexed { index, folder ->
            // The first is always the storage of the phone itself.
            add(place(if (index == 0) "phone" else "card", File(folder, "downloads")))
        }
        // Since Android 11 an app may put files of its own there without asking.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val shared = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS,
            )
            add(place("shared", File(shared, "Hoshi")))
        }
    }

    private fun place(kind: String, folder: File) =
        mapOf("kind" to kind, "path" to folder.path)

    private fun send(
        url: Uri,
        app: String?,
        name: String,
        headers: Map<String, String>,
    ): Boolean {
        val extras = Bundle().apply {
            putString("title", name)
            // As 1DM reads them. Other apps ignore what they do not know.
            putString("extra_filename", name)
            putBundle(
                "extra_headers",
                Bundle().apply { headers.forEach { (key, value) -> putString(key, value) } },
            )
        }
        val open = Intent(Intent.ACTION_VIEW, url).putExtras(extras)
        val share = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, url.toString())
            .putExtras(extras)
        val attempts = if (app == null) {
            listOf(Intent.createChooser(share, name))
        } else {
            listOf(open.setPackage(app), share.setPackage(app))
        }
        for (intent in attempts) {
            try {
                activity.startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                // Perhaps it takes links in the other way.
            } catch (e: SecurityException) {
                // It has such a page, but not for others.
            }
        }
        return false
    }
}
