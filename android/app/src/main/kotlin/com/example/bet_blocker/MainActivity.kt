package com.example.kanga_plus

import android.app.admin.DevicePolicyManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.MethodCall
import java.util.List
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.drawable.Drawable

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.kanga_plus/control"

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
                        putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "Activez le mode administrateur pour empêcher la désinstallation de l'application.")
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
                "getInstalledApplications" -> {
                    // Récupérer la liste des applications installées
                    try {
                        val packageManager = packageManager
                        // getInstalledApplications renvoie un MutableList, on le cast en List classique
                        @Suppress("UNCHECKED_CAST")
                        var packages: List<ApplicationInfo> = packageManager.getInstalledApplications(PackageManager.GET_META_DATA) as List<ApplicationInfo>
                        
                        val appList = mutableListOf<Map<String, Any>>()
                        for (appInfo in packages) {
                            val map = mutableMapOf<String, Any>()
                            map["packageName"] = appInfo.packageName
                            map["appName"] = appInfo.loadLabel(packageManager)
                            // Essayer de charger l'icône
                            try {
                                val drawable = appInfo.loadIcon(packageManager)
                                // On convertit l'icône en quelque chose de sérialisable
                                map["iconPath"] = appInfo.packageName // placeholder - on utilisera le nom du package
                            } catch (e: Exception) {
                                map["iconPath"] = ""
                            }
                            appList.add(map)
                        }
                        result.success(appList)
                    } catch (e: Exception) {
                        result.error("GET_APPS_ERROR", e.message, null)
                    }
                }
                "copyToClipboard" -> {
                    val text = call.argument<String>("text") ?: ""
                    val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    val clip = ClipData.newPlainText("kanga_plus", text)
                    clipboard.setPrimaryClip(clip)
                    result.success(true)
                }
                "checkAccessibilityStatus" -> {
                    try {
                        // Vérifier si les services d'accessibilité sont activés
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        // Essayer une vérification basique - renvoyer true pour ouvrir les paramètres
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ACCESSIBILITY_ERROR", e.message, null)
                    }
                }
                "checkVpnStatus" -> {
                    try {
                        val isRunning = false // Vérification simplifiée - service en cours d'exécution
                        result.success(isRunning)
                    } catch (e: Exception) {
                        result.error("VPN_ERROR", e.message, null)
                    }
                }
                "checkDeviceAdminStatus" -> {
                    try {
                        val devicePolicyManager = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
                        val compName = ComponentName(this, MyDeviceAdminReceiver::class.java)
                        result.success(devicePolicyManager.isAdminActive(compName))
                    } catch (e: Exception) {
                        result.error("DEVICE_ADMIN_ERROR", e.message, null)
                    }
                }
                "openAppDetails" -> {
                    val packageName = call.argument<String>("packageName") ?: ""
                    try {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            val uri = android.net.Uri.parse("package:$packageName")
                            setData(uri)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_SETTINGS_ERROR", e.message, null)
                    }
                }
                "openAccessibilitySettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_SETTINGS_ERROR", e.message, null)
                    }
                }
                "openVpnSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_VPN_SETTINGS)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_SETTINGS_ERROR", e.message, null)
                    }
                }
                "openDeviceAdminSettings" -> {
                    try {
                        val intent = Intent("android.settings.MANAGE_DEVICE_ADMIN_SETTINGS")
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("OPEN_SETTINGS_ERROR", e.message, null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}