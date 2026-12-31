package com.netkings.netkings

import android.app.PendingIntent
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** Quick Settings tile: VPN on / off without opening the app, with the last config the app prepared. */
class NkTileService : TileService() {
    private val main = Handler(Looper.getMainLooper())

    override fun onStartListening() {
        super.onStartListening()
        NkVpnService.tileListener = { main.post { show() } }
        show()
    }

    override fun onStopListening() {
        NkVpnService.tileListener = null
        super.onStopListening()
    }

    private fun show() {
        val t = qsTile ?: return
        val s = NkVpnService.status
        t.state = if (s == "stopped" || s == "stopping") Tile.STATE_INACTIVE else Tile.STATE_ACTIVE
        t.label = "NetKings"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            t.subtitle = when (s) {
                "started" -> "Подключено"
                "starting" -> "Подключаюсь…"
                "stopping" -> "Отключаюсь…"
                else -> "Выключено"
            }
        }
        t.updateTile()
    }

    override fun onClick() {
        super.onClick()
        val i = Intent(this, NkVpnService::class.java)
        when (NkVpnService.status) {
            "started" -> startService(i.setAction(NkVpnService.ACTION_STOP))
            "stopped" ->
                // no permission yet / no subscription: the app shows what is missing
                if (VpnService.prepare(this) != null || !NkVpnService.configFile(this).exists()) openApp()
                else {
                    i.action = NkVpnService.ACTION_START
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(i) else startService(i)
                }
        }
    }

    private fun openApp() {
        val i = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(PendingIntent.getActivity(this, 2, i, PendingIntent.FLAG_IMMUTABLE))
        } else {
            @Suppress("DEPRECATION", "StartActivityAndCollapseDeprecated")
            startActivityAndCollapse(i)
        }
    }
}
