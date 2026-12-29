package com.example.bet_blocker

import android.content.Intent
import android.net.VpnService
import android.os.ParcelFileDescriptor
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.InetSocketAddress
import java.nio.ByteBuffer
        
class BetVpnService : VpnService() {
    private var vpnInterface: ParcelFileDescriptor? = null
    private var isRunning = false

    // Liste des mots-clés interdits dans les requêtes DNS / URLs
    private val blockedKeywords = listOf(
        "betclic", "winamax", "unibet", "pmu", "fdj", "parionsport", 
        "zebet", "bwin", "pokerstars", "vbet", "partouche", "genybet"
    )

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!isRunning) {
            startVpn()
        }
        return START_STICKY
    }

    private fun startVpn() {
        val builder = Builder()
        builder.setSession("BetBlocker Safe VPN")
        builder.addAddress("10.0.0.2", 24)
        builder.addDnsServer("8.8.8.8")
        builder.addRoute("0.0.0.0", 0)
        
        vpnInterface = builder.establish()
        isRunning = true
    }

    override fun onDestroy() {
        isRunning = false
        vpnInterface?.close()
        super.onDestroy()
    }
}
