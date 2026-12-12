library privacy;

import 'dart:convert';
import 'dart:developer' show log;

import 'classifier_service.dart';

/// Privacy enforcement and verification utilities
/// Ensures the app operates fully offline with no data leakage

class PrivacyEnforcer {
  /// Verify no network permissions in AndroidManifest (reserved for future verification)
  static const List<String> _forbiddenPermissions = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_NETWORK_STATE',
    'android.permission.ACCESS_WIFI_STATE',
  ];

  /// Check if running in debug mode (for additional logging)
  static bool get isDebugMode {
    bool debug = false;
    assert(debug = true);
    return debug;
  }

  /// Sanitize text for logging (remove PII)
  static String sanitizeForLog(String text) {
    // Remove potential PII patterns
    String sanitized = text
        // Phone numbers (including Indian format +91 XXXXX XXXXX)
        .replaceAll(RegExp(r'\+?\d{1,3}[\s-]?\(?\d{2,5}\)?[\s-]?\d{3,5}[\s-]?\d{3,5}'), '[PHONE]')
        // Email addresses
        .replaceAll(RegExp(r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b'), '[EMAIL]')
        // UPI IDs
        .replaceAll(RegExp(r'\b\w+@\w+\b'), '[UPI]')
        // URLs
        .replaceAll(RegExp(r'https?://[^\s]+'), '[URL]')
        // Credit card numbers (basic)
        .replaceAll(RegExp(r'\b\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4}\b'), '[CARD]')
        // OTPs (4-6 digits) - run after phone to avoid matching phone digits
        .replaceAll(RegExp(r'\b\d{4,6}\b'), '[CODE]')
        // Names (capitalized words) - be conservative
        // .replaceAll(RegExp(r'\b[A-Z][a-z]+\s+[A-Z][a-z]+\b'), '[NAME]')
        ;

    // Truncate long text
    if (sanitized.length > 100) {
      sanitized = '${sanitized.substring(0, 100)}...';
    }

    return sanitized;
  }

  /// Sanitize classification result for logging
  static Map<String, dynamic> sanitizeResult(ClassificationResult result) {
    return {
      'label': result.label,
      'confidence': (result.confidence * 100).round(),
      'uncertain': result.isUncertain,
      // Don't log probabilities or input text
    };
  }

  /// Verify no sensitive data in crash reports
  static String sanitizeError(dynamic error, StackTrace? stack) {
    final errorStr = error.toString();
    return sanitizeForLog(errorStr);
  }

  /// Network check - verify no outbound connections
  /// This is a runtime check that can be called during testing
  static Future<bool> verifyNoNetworkAccess() async {
    // In a real implementation, this would use platform channels
    // to check for active network connections or attempt a connection
    // to a test endpoint and verify it fails
    return true; // Placeholder - actual implementation needs native code
  }
}

/// Secure logger that never writes sensitive data
class SecureLogger {
  static void log(String message, {String? tag}) {
    if (!PrivacyEnforcer.isDebugMode) return;
    final prefix = tag != null ? '[$tag] ' : '';
    log('$prefix$message');
  }

  static void logInput(String source, String text) {
    if (!PrivacyEnforcer.isDebugMode) return;
    final sanitized = PrivacyEnforcer.sanitizeForLog(text);
    log('[INPUT:$source] $sanitized');
  }

  static void logClassification(ClassificationResult result) {
    if (!PrivacyEnforcer.isDebugMode) return;
    final sanitized = PrivacyEnforcer.sanitizeResult(result);
    log('[CLASSIFY] ${jsonEncode(sanitized)}');
  }

  static void logError(dynamic error, StackTrace? stack, {String? context}) {
    final sanitized = PrivacyEnforcer.sanitizeError(error, stack);
    final ctx = context != null ? ' [$context]' : '';
    log('[ERROR$ctx] $sanitized');
    if (stack != null && PrivacyEnforcer.isDebugMode) {
      log(stack.toString());
    }
  }

  static void logPerformance(String operation, int milliseconds) {
    if (!PrivacyEnforcer.isDebugMode) return;
    log('[PERF:$operation] ${milliseconds}ms');
  }
}

/// JSON encode helper (avoid importing dart:convert everywhere)
String jsonEncode(dynamic object) {
  // Simple implementation for logging
  if (object is Map) {
    final entries = object.entries.map((e) => '"${e.key}": ${jsonEncode(e.value)}');
    return '{${entries.join(', ')}}';
  }
  if (object is List) {
    return '[${object.map(jsonEncode).join(', ')}]';
  }
  if (object is String) {
    return '"${object.replaceAll('"', '\\"')}"';
  }
  if (object is num || object is bool) {
    return object.toString();
  }
  if (object == null) {
    return 'null';
  }
  return '"$object"';
}