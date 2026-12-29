package com.example.bet_blocker

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.betblocker/control"

    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        val devicePolicyManager = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        val compName = ComponentName(this, MyDeviceAdminReceiver::class.java)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startVpn" -> {
                    val intent = Intent(this, BetVpnService::class.java)
                    startService(intent)
                    result.success(true)
                }
                "stopVpn" -> {
                    val intent = Intent(this, BetVpnService::class.java)
                    stopService(intent)
                    result.success(true)
                }
                "updateBlockedKeywords" -> {
                    val keywords = call.argument<List<String>>("keywords")
                    if (keywords != null) {
                        val prefs = getSharedPreferences("BetBlockerPrefs", Context.MODE_PRIVATE)
                        prefs.edit().putStringSet("blocked_keywords", keywords.toSet()).apply()
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGUMENT", "Keywords list is null", null)
                    }
                }
                "requestDeviceAdmin" -> {
                    val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                        putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, compName)
                        putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "Activez le mode administrateur pour empÃªcher la dÃ©sinstallation de l'application.")
                    }
                    startActivityForResult(intent, 1001)
                    result.success(true)
                }
                "setUninstallBlocked" -> {
                    val block = call.argument<Boolean>("block") ?: true
                    try {
                        if (devicePolicyManager.isAdminActive(compName)) {
                            devicePolicyManager.setUninstallBlocked(compName, packageName, block)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (e: Exception) {
                        result.error("ADMIN_ERROR", e.message, null)
                    }
                }
                "isDeviceAdminActive" -> {
                    result.success(devicePolicyManager.isAdminActive(compName))
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
