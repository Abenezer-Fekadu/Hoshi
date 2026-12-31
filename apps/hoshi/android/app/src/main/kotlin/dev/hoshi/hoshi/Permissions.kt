package dev.hoshi.hoshi

import android.app.Activity
import android.content.Intent
import android.content.pm.verify.domain.DomainVerificationManager
import android.content.pm.verify.domain.DomainVerificationUserState
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** What Android allows this app, and where that is changed. See `permissions.dart`. */
class Permissions(private val activity: Activity) {
    private val name get() = activity.packageName

    fun listen(messenger: BinaryMessenger) {
        MethodChannel(messenger, "hoshi/permissions").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "look" -> result.success(look())
                    "open" -> {
                        open(call.arguments as String)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("permissions", e.toString(), null)
            }
        }
    }

    /** Without what this version of Android does not have. */
    private fun look(): Map<String, Boolean> = buildMap {
        put("notifications", NotificationManagerCompat.from(activity).areNotificationsEnabled())
        put(
            "background",
            activity.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(name),
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            put("install", activity.packageManager.canRequestPackageInstalls())
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val links = activity.getSystemService(DomainVerificationManager::class.java)
                .getDomainVerificationUserState(name)
            put(
                "links",
                links != null && links.isLinkHandlingAllowed &&
                    links.hostToStateMap.values.any {
                        it != DomainVerificationUserState.DOMAIN_STATE_NONE
                    },
            )
        }
        put("files", mayWriteAnywhere(activity))
    }

    private fun open(permission: String) {
        val app = Uri.parse("package:$name")
        val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app)
        val page = when {
            permission == "notifications" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, name)
            // The list of all apps. Asking directly needs a permission that is
            // meant for few of them.
            permission == "background" ->
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            permission == "install" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, app)
            permission == "links" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                Intent(Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS, app)
            permission == "files" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                filesPageOf(name)
            else -> details
        }
        try {
            activity.startActivity(page)
        } catch (e: android.content.ActivityNotFoundException) {
            // Some makers leave pages out.
            activity.startActivity(details)
        }
    }
}
