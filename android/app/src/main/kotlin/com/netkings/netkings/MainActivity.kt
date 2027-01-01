package com.netkings.netkings

import android.Manifest
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Icon
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** Bridge to the Flutter UI: method channel "netkings/vpn" (start / stop / status / links), event channel
 *  "netkings/vpn/status" (status changes), deep links netkings://import/<subscription url> from the bot. */
class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var pendingConfig: String? = null
    private var pendingResult: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private var initialLink: String? = null

    companion object {
        private const val REQ_VPN = 7001
        private const val REQ_NOTIFY = 7002
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialLink = intent?.dataString
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "netkings/vpn")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val config = call.argument<String>("config")!!
                    val prepare = VpnService.prepare(this)
                    if (prepare == null) {
                        startVpn(config)
                        result.success(true)
                    } else {
                        pendingConfig = config
                        pendingResult = result
                        startActivityForResult(prepare, REQ_VPN)
                    }
                }
                "stop" -> {
                    startService(Intent(this, NkVpnService::class.java).setAction(NkVpnService.ACTION_STOP))
                    result.success(true)
                }
                "status" -> result.success(mapOf("status" to NkVpnService.status, "error" to NkVpnService.lastError))
                "initialLink" -> {
                    result.success(initialLink)
                    initialLink = null
                }
                "device" -> result.success(mapOf("model" to "${Build.MANUFACTURER} ${Build.MODEL}", "os" to "Android ${Build.VERSION.RELEASE}",
                    "abi" to (Build.SUPPORTED_ABIS.firstOrNull() ?: "")))
                // update downloaded by the Flutter side: the system installer takes it from here
                "installApk" -> {
                    val uri = FileProvider.getUriForFile(this, "$packageName.files", File(call.argument<String>("path")!!))
                    startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(true)
                }
                // "always-on VPN" / "block connections without VPN" (kill switch) live in the system settings
                "vpnSettings" -> {
                    startActivity(Intent(Settings.ACTION_VPN_SETTINGS))
                    result.success(true)
                }
                // Android 13+: "add the NetKings tile to Quick Settings?" (false = by hand, before 13)
                "addTile" -> if (Build.VERSION.SDK_INT >= 33) {
                    getSystemService(StatusBarManager::class.java).requestAddTileService(
                        ComponentName(this, NkTileService::class.java), "NetKings",
                        Icon.createWithResource(this, R.drawable.ic_stat_vpn), mainExecutor) {}
                    result.success(true)
                } else result.success(false)
                // why nothing works: no network at all, or one without internet behind it
                "network" -> {
                    val cm = getSystemService(ConnectivityManager::class.java)
                    @Suppress("DEPRECATION") val real = cm.allNetworks.mapNotNull { cm.getNetworkCapabilities(it) }.filter {
                        it.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) && it.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
                    }
                    result.success(when {
                        real.isEmpty() -> "none"
                        real.any { it.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) } -> "ok"
                        else -> "dead"
                    })
                }
                // the list for «Приложения мимо VPN»: names and icons take a while, so not on the UI thread
                "apps" -> background(result) {
                    val open = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                    packageManager.queryIntentActivities(open, 0)
                        .map { it.activityInfo.applicationInfo }.filter { it.packageName != packageName }
                        .associate { it.packageName to it.loadLabel(packageManager).toString() }
                }
                "appIcon" -> background(result) {
                    val side = 96
                    val bitmap = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
                    packageManager.getApplicationIcon(call.argument<String>("id")!!).apply { setBounds(0, 0, side, side) }.draw(Canvas(bitmap))
                    ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
                }
                // Material You: the accent Android 12+ took from the phone's wallpaper (null before 12)
                "systemAccent" -> result.success(
                    if (Build.VERSION.SDK_INT >= 31) getColor(android.R.color.system_accent1_500) else null
                )
                else -> result.notImplemented()
            }
        }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "netkings/vpn/status").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    NkVpnService.listener = { s, e ->
                        val since = NkVpnService.startedAt
                        main.post { events.success(mapOf("status" to s, "error" to e, "since" to since)) }
                    }
                    events.success(mapOf("status" to NkVpnService.status, "error" to NkVpnService.lastError,
                        "since" to NkVpnService.startedAt))
                }

                override fun onCancel(arguments: Any?) {
                    NkVpnService.listener = null
                }
            },
        )
    }

    /** [work] off the UI thread; null to Dart when it fails (the app was just removed). */
    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            val r = runCatching(work).getOrNull()
            main.post { result.success(r) }
        }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    private fun startVpn(config: String) {
        val i = Intent(this, NkVpnService::class.java).setAction(NkVpnService.ACTION_START).putExtra(NkVpnService.EXTRA_CONFIG, config)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(i) else startService(i)
        // Android 13+ hides the VPN's notification (timer, «Отключить») until the user allows it; the system
        // itself stops showing this question after two refusals
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFY)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFY && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED && NkVpnService.status == "started") {
            startService(Intent(this, NkVpnService::class.java).setAction(NkVpnService.ACTION_NOTIFY))
        }
    }

    @Deprecated("startActivityForResult is enough for the one VPN consent dialog")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_VPN) return
        val ok = resultCode == RESULT_OK
        pendingConfig?.takeIf { ok }?.let { startVpn(it) }
        pendingResult?.success(ok)
        pendingConfig = null
        pendingResult = null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.dataString?.let { channel?.invokeMethod("link", it) }
    }
}
