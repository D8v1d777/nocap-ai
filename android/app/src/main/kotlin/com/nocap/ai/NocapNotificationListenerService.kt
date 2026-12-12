package com.nocap.ai

import android.app.Notification
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.os.Bundle
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import androidx.localbroadcastmanager.content.LocalBroadcastManager
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.util.concurrent.ConcurrentHashMap

/**
 * Nocap Notification Listener Service
 *
 * Observes notifications from user-selected apps and forwards them to Flutter
 * for local analysis. This is an observation-only service - it never modifies,
 * dismisses, or deletes source notifications.
 *
 * Key design principles:
 * - Only processes notifications from user-selected packages
 * - Extracts only visible notification text (title, text, bigText)
 * - Handles empty/redacted/hidden content gracefully
 * - Deduplicates repeated callbacks and group summaries
 * - Returns promptly - no permanent foreground service
 * - No network access, no sensitive data logging
 */
class NocapNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val TAG = "NocapNotificationListener"
        private const val PREFS_NAME = "nocap_notification_prefs"
        private const val KEY_ENABLED_PACKAGES = "enabled_packages"
        private const val KEY_LAST_PROCESSED = "last_processed_"

        // Minimum time between processing same notification (deduplication)
        private const val DEDUP_WINDOW_MS = 2000L

        // Broadcast actions for communication with MainActivity/Flutter
        const val ACTION_NOTIFICATION_RECEIVED = "com.nocap.ai.NOTIFICATION_RECEIVED"
        const val ACTION_SET_ENABLED_PACKAGES = "com.nocap.ai.SET_ENABLED_PACKAGES"
    }

    private val enabledPackages = ConcurrentHashMap<String, Boolean>()
    private val lastProcessed = ConcurrentHashMap<String, Long>()
    private var isBound = false
    private var packagesReceiver: BroadcastReceiver? = null

    override fun onCreate() {
        super.onCreate()
        loadEnabledPackages()
        registerPackagesReceiver()
        Log.d(TAG, "NocapNotificationListenerService created")
    }

    override fun onDestroy() {
        super.onDestroy()
        unregisterPackagesReceiver()
        Log.d(TAG, "NocapNotificationListenerService destroyed")
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        isBound = true
        Log.d(TAG, "Notification listener connected")

        // Request rebind to get current notifications if needed (API 24+)
        // requestRebind() requires ComponentName parameter in some versions, skip for compatibility
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        isBound = false
        Log.d(TAG, "Notification listener disconnected")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        // Process notification asynchronously to return promptly
        CoroutineScope(Dispatchers.IO).launch {
            processNotification(sbn)
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        // Could track removals for deduplication cleanup
        sbn?.let { Log.d(TAG, "Notification removed: ${it.packageName}") }
    }

    // onNotificationRankingUpdate not available in API 23, skip override

    private fun loadEnabledPackages() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val packagesJson = prefs.getString(KEY_ENABLED_PACKAGES, "[]")
        try {
            // Parse JSON array of package names
            val packages = parseJsonArray(packagesJson)
            enabledPackages.clear()
            for (pkg in packages) {
                enabledPackages[pkg] = true
            }
            Log.d(TAG, "Loaded ${enabledPackages.size} enabled packages")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse enabled packages", e)
        }
    }

    // Internal for testing
    fun parseJsonArray(json: String?): List<String> {
        // Simple JSON array parsing for package names
        val trimmed = json?.trim() ?: return emptyList()
        if (!trimmed.startsWith("[") || !trimmed.endsWith("]")) return emptyList()
        val content = trimmed.substring(1, trimmed.length - 1).trim()
        if (content.isEmpty()) return emptyList()
        return content.split(",").map { it.trim().trim('"') }.filter { it.isNotEmpty() }
    }

    private fun registerPackagesReceiver() {
        packagesReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action == ACTION_SET_ENABLED_PACKAGES) {
                    val packages = intent.getStringArrayListExtra("packages")
                    if (packages != null) {
                        setEnabledPackages(packages)
                    }
                }
            }
        }
        val filter = IntentFilter(ACTION_SET_ENABLED_PACKAGES)
        LocalBroadcastManager.getInstance(this).registerReceiver(packagesReceiver!!, filter)
    }

    private fun unregisterPackagesReceiver() {
        packagesReceiver?.let {
            LocalBroadcastManager.getInstance(this).unregisterReceiver(it)
            packagesReceiver = null
        }
    }

    private fun processNotification(sbn: StatusBarNotification) {
        val packageName = sbn.packageName

        // Check if this package is enabled for monitoring
        if (!enabledPackages.containsKey(packageName)) {
            return // Not monitoring this app
        }

        // Skip our own notifications to avoid loops
        if (packageName == "com.nocap.ai") {
            return
        }

        // Extract notification content
        val notification = sbn.notification
        val extras = notification.extras

        // Get text content from notification
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""
        val summaryText = extras.getCharSequence(Notification.EXTRA_SUMMARY_TEXT)?.toString() ?: ""
        // Ensure non-null strings for Flutter
        val safeTitle = title
        val safeText = text
        val safeBigText = bigText
        val safeSummaryText = summaryText

        // Combine all text fields
        val fullText = buildTextContent(safeTitle, safeText, safeBigText, safeSummaryText)

        // Check for empty/redacted/hidden content
        val isAssessable = fullText.isNotBlank()
        val isRedacted = isContentRedacted(notification)
        val isOngoing = (notification.flags and Notification.FLAG_ONGOING_EVENT) != 0
        val isGroupSummary = (notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0

        // Deduplication: skip if we processed this notification recently
        val dedupKey = "$packageName:${sbn.id}:${sbn.postTime}"
        val now = System.currentTimeMillis()
        val lastTime = lastProcessed[dedupKey] ?: 0L
        if (now - lastTime < DEDUP_WINDOW_MS) {
            return // Duplicate within window
        }
        lastProcessed[dedupKey] = now

        // Clean old deduplication entries periodically
        if (lastProcessed.size > 100) {
            cleanupDedupCache(now)
        }

        // Create notification data for Flutter
        val notificationData = Bundle()
        notificationData.putString("packageName", packageName)
        notificationData.putInt("notificationId", sbn.id)
        notificationData.putLong("postTime", sbn.postTime)
        notificationData.putString("title", title)
        notificationData.putString("text", text)
        notificationData.putString("bigText", bigText)
        notificationData.putString("summaryText", summaryText)
        notificationData.putString("fullText", fullText)
        notificationData.putBoolean("isAssessable", isAssessable)
        notificationData.putBoolean("isRedacted", isRedacted)
        notificationData.putBoolean("isOngoing", isOngoing)
        notificationData.putBoolean("isGroupSummary", isGroupSummary)
        notificationData.putString("category", notification.category ?: "")

        // Forward to MainActivity via LocalBroadcastManager (which forwards to Flutter via EventChannel)
        val intent = Intent(ACTION_NOTIFICATION_RECEIVED)
        intent.putExtra("notificationData", notificationData)
        LocalBroadcastManager.getInstance(this).sendBroadcast(intent)

        Log.d(TAG, "Processed notification from $packageName: assessable=$isAssessable, redacted=$isRedacted")
    }

    // Internal for testing
    fun buildTextContent(title: String, text: String, bigText: String, summaryText: String): String {
        val builder = StringBuilder()
        if (title.isNotBlank()) builder.append(title).append(" ")
        if (text.isNotBlank()) builder.append(text).append(" ")
        if (bigText.isNotBlank()) builder.append(bigText).append(" ")
        if (summaryText.isNotBlank()) builder.append(summaryText).append(" ")
        return builder.toString().trim()
    }

    // Internal for testing
    fun isContentRedacted(notification: Notification): Boolean {
        return NotificationUtils.isContentRedacted(notification)
    }

    private fun cleanupDedupCache(now: Long) {
        val keysToRemove = lastProcessed.entries
            .filter { now - it.value > DEDUP_WINDOW_MS * 10 }
            .map { it.key }
            .toList()
        for (key in keysToRemove) {
            lastProcessed.remove(key)
        }
    }

    /**
     * Updates the set of enabled packages from Flutter
     */
    fun setEnabledPackages(packages: List<String>) {
        enabledPackages.clear()
        for (pkg in packages) {
            enabledPackages[pkg] = true
        }

        // Persist to SharedPreferences
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val json = packages.joinToString(", ", "[", "]") { "\"$it\"" }
        prefs.edit().putString(KEY_ENABLED_PACKAGES, json).apply()

        Log.d(TAG, "Updated enabled packages: ${enabledPackages.size}")
    }
}

/**
 * Utility functions for notification processing.
 * Separated for testability without Robolectric service proxy issues.
 */
object NotificationUtils {
    // EXTRA_HIDDEN_CONTENT constant value (API 28+)
    private const val EXTRA_HIDDEN_CONTENT = "android.hiddenContent"

    fun isContentRedacted(notification: Notification): Boolean {
        val extras = notification.extras
        return extras.getBoolean(EXTRA_HIDDEN_CONTENT, false)
    }
}