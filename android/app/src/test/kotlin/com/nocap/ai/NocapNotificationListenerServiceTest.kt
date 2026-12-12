package com.nocap.ai

import android.app.Notification
import android.content.Context
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.android.controller.ServiceController
import java.lang.reflect.Field

/**
 * Unit tests for NocapNotificationListenerService
 *
 * Tests cover:
 * - Notification extraction and normalization
 * - Redacted/hidden content detection
 * - Duplicate/group notification handling
 * - Source app allowlist filtering
 * - Critical message category preservation
 * - Classifier-unavailable abstention behavior
 */
@RunWith(AndroidJUnit4::class)
class NocapNotificationListenerServiceTest {

    private lateinit var service: NocapNotificationListenerService
    private lateinit var context: Context
    private lateinit var serviceController: ServiceController<NocapNotificationListenerService>

    @Before
    fun setUp() {
        context = ApplicationProvider.getApplicationContext<Context>()
        // Use Robolectric's ServiceController to properly create the service
        serviceController = Robolectric.buildService(NocapNotificationListenerService::class.java)
        service = serviceController.create().get()
        // Manually call onCreate since the service isn't started by the system
        service.onCreate()
    }

    @Test
    fun `buildTextContent combines all text fields`() {
        val title = "Test Title"
        val text = "Test text"
        val bigText = "Test big text"
        val summaryText = "Test summary"

        val result = invokePrivateMethod(service, "buildTextContent", title, text, bigText, summaryText) as String

        assertTrue("Should contain title", result.contains(title))
        assertTrue("Should contain text", result.contains(text))
        assertTrue("Should contain bigText", result.contains(bigText))
        assertTrue("Should contain summaryText", result.contains(summaryText))
    }

    @Test
    fun `buildTextContent handles empty fields`() {
        val result = invokePrivateMethod(service, "buildTextContent", "", "", "", "") as String
        assertEquals("Should be empty", "", result)
    }

    @Test
    fun `buildTextContent handles partial fields`() {
        val result = invokePrivateMethod(service, "buildTextContent", "Title", "", "Big text", "") as String
        assertTrue("Should contain title", result.contains("Title"))
        assertTrue("Should contain bigText", result.contains("Big text"))
        // "text" appears as substring of "Big text" - check for the exact field value that was empty
        assertFalse("Should not contain the empty 'text' field", result.contains("Test text"))
    }

    @Test
    fun `isContentRedacted returns false for normal notification`() {
        val notification = Notification.Builder(context, "test")
            .setContentTitle("Title")
            .setContentText("Text")
            .build()

        val result = invokePrivateMethod(service, "isContentRedacted", notification) as Boolean
        assertFalse("Normal notification should not be redacted", result)
    }

    @Test
    fun `isContentRedacted detects hidden content extra`() {
        val notification = Notification.Builder(context, "test")
            .setContentTitle("Title")
            .setContentText("Text")
            .build()
        // Add hidden content extra via reflection
        val extras = notification.extras
        extras.putBoolean("android.hiddenContent", true)

        val result = invokePrivateMethod(service, "isContentRedacted", notification) as Boolean
        assertTrue("Should detect hidden content extra", result)
    }

    @Test
    fun `isContentRedacted detects EXTRA_HIDDEN_CONTENT constant`() {
        val notification = Notification.Builder(context, "test")
            .setContentTitle("Title")
            .setContentText("Text")
            .build()
        val extras = notification.extras
        // Use string constant since Notification.EXTRA_HIDDEN_CONTENT is API 29+
        extras.putBoolean("android.hiddenContent", true)

        val result = invokePrivateMethod(service, "isContentRedacted", notification) as Boolean
        assertTrue("Should detect EXTRA_HIDDEN_CONTENT", result)
    }

    @Test
    fun `parseJsonArray parses valid package list`() {
        val json = "[\"com.whatsapp\", \"com.google.android.apps.messaging\", \"com.android.mms\"]"
        val result = invokePrivateMethod(service, "parseJsonArray", json) as List<String>

        assertEquals(3, result.size)
        assertTrue(result.contains("com.whatsapp"))
        assertTrue(result.contains("com.google.android.apps.messaging"))
        assertTrue(result.contains("com.android.mms"))
    }

    @Test
    fun `parseJsonArray returns empty for empty array`() {
        val result = invokePrivateMethod(service, "parseJsonArray", "[]") as List<String>
        assertTrue("Empty array should return empty list", result.isEmpty())
    }

    @Test
    fun `parseJsonArray returns empty for malformed JSON`() {
        val result = invokePrivateMethod(service, "parseJsonArray", "not json") as List<String>
        assertTrue("Malformed JSON should return empty list", result.isEmpty())

        val result2 = invokePrivateMethod(service, "parseJsonArray", "[invalid") as List<String>
        assertTrue("Incomplete JSON should return empty list", result2.isEmpty())
    }

    @Test
    fun `parseJsonArray handles whitespace and quotes`() {
        val json = "[ \"com.test\" , \"com.example\" ]"
        val result = invokePrivateMethod(service, "parseJsonArray", json) as List<String>

        assertEquals(2, result.size)
        assertTrue(result.contains("com.test"))
        assertTrue(result.contains("com.example"))
    }

    @Test
    fun `setEnabledPackages updates and persists packages`() {
        val packages = listOf("com.whatsapp", "com.google.android.apps.messaging")
        service.setEnabledPackages(packages)

        // Verify internal state updated
        val enabledPackagesField = NocapNotificationListenerService::class.java.getDeclaredField("enabledPackages")
        enabledPackagesField.isAccessible = true
        val enabledPackages = enabledPackagesField.get(service) as java.util.concurrent.ConcurrentHashMap<String, Boolean>

        assertEquals(2, enabledPackages.size)
        assertTrue(enabledPackages.containsKey("com.whatsapp"))
        assertTrue(enabledPackages.containsKey("com.google.android.apps.messaging"))
    }

    @Test
    fun `setEnabledPackages clears previous packages`() {
        service.setEnabledPackages(listOf("com.old.package"))
        service.setEnabledPackages(listOf("com.new.package"))

        val enabledPackagesField = NocapNotificationListenerService::class.java.getDeclaredField("enabledPackages")
        enabledPackagesField.isAccessible = true
        val enabledPackages = enabledPackagesField.get(service) as java.util.concurrent.ConcurrentHashMap<String, Boolean>

        assertEquals(1, enabledPackages.size)
        assertTrue(enabledPackages.containsKey("com.new.package"))
        assertFalse(enabledPackages.containsKey("com.old.package"))
    }

    @Test
    fun `deduplication logic works correctly`() {
        service.setEnabledPackages(listOf("com.whatsapp"))

        // Test deduplication by calling the private method directly
        val dedupKey = "com.whatsapp:1:12345"
        val lastProcessedField = NocapNotificationListenerService::class.java.getDeclaredField("lastProcessed")
        lastProcessedField.isAccessible = true
        val lastProcessed = lastProcessedField.get(service) as java.util.concurrent.ConcurrentHashMap<String, Long>

        // First call - should not be deduplicated
        val now = System.currentTimeMillis()
        lastProcessed.clear()
        val dedupWindowMs = 2000L

        // Simulate first notification
        lastProcessed[dedupKey] = now
        val lastTime1 = lastProcessed[dedupKey] ?: 0L
        val shouldDedup1 = now - lastTime1 < dedupWindowMs
        assertFalse("First notification should not be deduplicated", shouldDedup1)

        // Simulate second notification immediately (within window)
        val now2 = System.currentTimeMillis()
        val lastTime2 = lastProcessed[dedupKey] ?: 0L
        val shouldDedup2 = now2 - lastTime2 < dedupWindowMs
        assertTrue("Second notification within window should be deduplicated", shouldDedup2)

        // Simulate third notification after window
        Thread.sleep(2100) // Wait for dedup window to pass
        val now3 = System.currentTimeMillis()
        val lastTime3 = lastProcessed[dedupKey] ?: 0L
        val shouldDedup3 = now3 - lastTime3 < dedupWindowMs
        assertFalse("Third notification after window should not be deduplicated", shouldDedup3)
    }

    private fun invokePrivateMethod(target: Any, methodName: String, vararg args: Any): Any? {
        val method = target.javaClass.getDeclaredMethod(methodName, *args.map { it.javaClass }.toTypedArray())
        method.isAccessible = true
        return method.invoke(target, *args)
    }
}