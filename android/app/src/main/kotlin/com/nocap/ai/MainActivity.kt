package com.nocap.ai

import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.nocap.ai/notification_listener"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        GeneratedPluginRegistrant.registerWith(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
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
                "startNotificationListener" -> {
                    // The service is started automatically when user enables it in settings
                    // This is just a placeholder for future use
                    result.success(true)
                }
                "stopNotificationListener" -> {
                    // Cannot programmatically stop - user must disable in settings
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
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
}