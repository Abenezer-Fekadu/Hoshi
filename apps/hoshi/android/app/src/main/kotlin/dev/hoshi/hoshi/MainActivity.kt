package dev.hoshi.hoshi

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val folders = Folders(this)
    private var started = false

    /**
     * A link that came before the app could listen. Android may close the app
     * while the browser is open, and then starts it again with the link.
     */
    private var early: Intent? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        intent = withSharedLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        val link = withSharedLink(intent)
        if (started) super.onNewIntent(link) else early = link
    }

    private val onStarted = object : FlutterUiDisplayListener {
        override fun onFlutterUiDisplayed() {
            if (started) return
            started = true
            early?.let(::onNewIntent)
            early = null
        }

        override fun onFlutterUiNoLongerDisplayed() = Unit
    }

    /** Turns text with a link to a title in it into opening that link. */
    private fun withSharedLink(intent: Intent): Intent {
        if (intent.action != Intent.ACTION_SEND) return intent
        val text = intent.getStringExtra(Intent.EXTRA_TEXT).orEmpty()
        val link = Regex(
            "https://(anilist\\.co/(anime|manga|character|staff)|(www\\.)?myanimelist\\.net/(anime|manga))/\\d+",
        ).find(text)
            // Maybe one that an extension knows.
            ?: Regex("https?://\\S+").find(text)
        return Intent(Intent.ACTION_VIEW, Uri.parse(link?.value ?: "https://anilist.co/"))
            .setPackage(packageName)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.renderer.addIsDisplayingFlutterUiListener(onStarted)
        folders.listen(flutterEngine.dartExecutor.binaryMessenger)
        Storage(this).listen(flutterEngine.dartExecutor.binaryMessenger)
        CastKeeper(this).listen(flutterEngine.dartExecutor.binaryMessenger)
        Permissions(this).listen(flutterEngine.dartExecutor.binaryMessenger)
        // The other side is `UpdateService`.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hoshi/updates")
            .setMethodCallHandler { call, result ->
                if (call.method != "install") return@setMethodCallHandler result.notImplemented()
                try {
                    openInstaller(File(call.arguments as String))
                    result.success(null)
                } catch (e: Exception) {
                    result.error("install", e.message, null)
                }
            }
        // The other side is `links.dart` and `share.dart`.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hoshi/links")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "openSettings" -> openLinkSettings()
                        "share" -> share(call.arguments as String)
                        else -> return@setMethodCallHandler result.notImplemented()
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("links", e.message, null)
                }
            }
        // The other side is `privacy.dart`.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hoshi/privacy")
            .setMethodCallHandler { call, result ->
                if (call.method != "hideContent") return@setMethodCallHandler result.notImplemented()
                val secure = WindowManager.LayoutParams.FLAG_SECURE
                if (call.arguments == true) window.addFlags(secure) else window.clearFlags(secure)
                result.success(null)
            }
    }

    /** Where Android lets people choose which app opens a link. */
    private fun openLinkSettings() {
        val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS
        } else {
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS
        }
        startActivity(Intent(action, Uri.parse("package:$packageName")))
    }

    private fun share(text: String) {
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, text)
        startActivity(Intent.createChooser(send, null))
    }

    private fun openInstaller(file: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
    }
}
