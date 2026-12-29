package com.example.kanga_plus

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast

class BetAccessibilityService : AccessibilityService() {

    private val defaultBlockedPackages = listOf(
        "com.betclic.sport",
        "com.winamax.sports",
        "com.unibet.sport",
        "com.pmu.hippique.turf",
        "com.fdj.parionssport",
        "com.zebet.fr"
    )

    private val defaultKeywords = listOf(
        "betclic", "winamax", "unibet", "pmu", "parionsport", "zebet", "bwin", "pokerstars",
        "twitter.com", "x.com", "paris", "casino"
    )

    private fun getBlockedKeywords(): List<String> {
        val prefs = getSharedPreferences("BetBlockerPrefs", Context.MODE_PRIVATE)
        val customSet = prefs.getStringSet("blocked_keywords", emptySet()) ?: emptySet()
        return (defaultKeywords + customSet).distinct()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
            event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            
            val packageName = event.packageName?.toString() ?: return

            if (defaultBlockedPackages.contains(packageName)) {
                Toast.makeText(this, "âš ï¸ AccÃ¨s bloquÃ© par KANGA+ (Mode Fort)", Toast.LENGTH_LONG).show()
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
        }

        val rootNode = rootInActiveWindow ?: return
        checkNodeForBlockedContent(rootNode)
    }

    private fun checkNodeForBlockedContent(node: AccessibilityNodeInfo) {
        val text = node.text?.toString()?.lowercase() ?: ""
        val currentBlockedKeywords = getBlockedKeywords()
        
        for (keyword in currentBlockedKeywords) {
            if (text.contains(keyword) && (text.contains("http") || text.contains("www.") || text.contains("paris") || text.contains("cote"))) {
                performGlobalAction(GLOBAL_ACTION_HOME)
                Toast.makeText(this, "âš ï¸ Site bloquÃ© par KANGA+ : $keyword", Toast.LENGTH_LONG).show()
                break
            }
        }

        for (i in 0 until node.childCount) {
            val child = node.getChild(i) ?: continue
            checkNodeForBlockedContent(child)
            child.recycle()
        }
    }

    override fun onInterrupt() {}
}

