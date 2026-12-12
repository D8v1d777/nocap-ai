package com.nocap.ai

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import android.provider.Settings
import androidx.annotation.NonNull
import androidx.localbroadcastmanager.content.LocalBroadcastManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class MainActivity: FlutterActivity() {
    private val METHOD_CHANNEL = "com.nocap.ai/notification_listener"
    private val EVENT_CHANNEL = "com.nocap.ai/notification_events"
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private val notificationReceiver = NotificationBroadcastReceiver()

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        GeneratedPluginRegistrant.registerWith(flutterEngine)

        // Method channel for control operations
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isNotificationListenerEnabled" -> {
                    result.success(isNotificationListenerEnabled())
                }
                "openNotificationListenerSettings" -> {
                    openNotificationListenerSettings()
                    result.success(true)
                }
                "getInstalledApps" -> {
                    result.success(getInstalledApps())
                }
                "setEnabledPackages" -> {
                    val packages = (call.arguments as Map<String, Any>)["packages"] as List<String>
                    setEnabledPackages(packages)
                    result.success(true)
                }
                "startNotificationListener" -> {
                    // The service is started automatically when user enables it in settings
                    result.success(true)
                }
                "stopNotificationListener" -> {
                    // Cannot programmatically stop - user must disable in settings
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // Event channel for streaming notifications from native to Flutter
        eventChannel = EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
        eventChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                eventSink = events
                // Register for local broadcasts from the notification service
                val filter = IntentFilter(NocapNotificationListenerService.ACTION_NOTIFICATION_RECEIVED)
                LocalBroadcastManager.getInstance(this@MainActivity).registerReceiver(notificationReceiver, filter)
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
                LocalBroadcastManager.getInstance(this@MainActivity).unregisterReceiver(notificationReceiver)
            }
        })
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabledListeners = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        return enabledListeners?.contains("com.nocap.ai/com.nocap.ai.NocapNotificationListenerService") == true
    }

    private fun openNotificationListenerSettings() {
        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun getInstalledApps(): List<Map<String, String>> {
        val packageManager = packageManager
        val intent = Intent(Intent.ACTION_MAIN)
        intent.addCategory(Intent.CATEGORY_LAUNCHER)
        val resolveInfoList = packageManager.queryIntentActivities(intent, 0)
        val apps = mutableListOf<Map<String, String>>()
        for (resolveInfo in resolveInfoList) {
            val packageName = resolveInfo.activityInfo.packageName
            val appName = resolveInfo.loadLabel(packageManager).toString()
            // Filter for messaging/communication apps
            if (isMessagingApp(packageName, appName)) {
                apps.add(mapOf(
                    "packageName" to packageName,
                    "appName" to appName
                ))
            }
        }
        return apps
    }

    private fun isMessagingApp(packageName: String, appName: String): Boolean {
        val messagingKeywords = listOf(
            "sms", "message", "whatsapp", "telegram", "signal", "messenger",
            "chat", "hangouts", "viber", "line", "kakaotalk", "wechat",
            "google.messages", "android.mms", "android.messaging"
        )
        val lowerPackage = packageName.lowercase()
        val lowerName = appName.lowercase()
        return messagingKeywords.any { lowerPackage.contains(it) || lowerName.contains(it) }
    }

    private fun setEnabledPackages(packages: List<String>) {
        // Send to the notification listener service via broadcast
        val intent = Intent(NocapNotificationListenerService.ACTION_SET_ENABLED_PACKAGES)
        intent.putStringArrayListExtra("packages", packages as ArrayList<String>)
        LocalBroadcastManager.getInstance(this).sendBroadcast(intent)
    }

    /**
     * Broadcast receiver to forward notifications from the service to Flutter via EventChannel
     */
    private inner class NotificationBroadcastReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == NocapNotificationListenerService.ACTION_NOTIFICATION_RECEIVED) {
                val notificationData = intent.getBundleExtra("notificationData")
                if (notificationData != null && eventSink != null) {
                    // Convert Bundle to Map for Flutter
                    val map = mutableMapOf<String, Any?>()
                    for (key in notificationData.keySet()) {
                        map[key] = notificationData.get(key)
                    }
                    // Send on the Dart event loop to avoid threading issues
                    CoroutineScope(Dispatchers.Main).launch {
                        eventSink?.success(map)
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        // Cleanup is handled by EventChannel's onCancel
    }
}