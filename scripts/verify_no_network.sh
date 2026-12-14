#!/bin/bash
# Privacy Verification Script for Indian Scam Detector
# Verifies that the app makes NO network calls

set -euo pipefail

echo "========================================"
echo "Indian Scam Detector - Privacy Verification"
echo "========================================"
echo ""

APK_PATH="${1:-build/app/outputs/flutter-apk/app-release.apk}"
PACKAGE_NAME="com.example.indian_scam_detector_spike"

if [ ! -f "$APK_PATH" ]; then
    echo "ERROR: APK not found at $APK_PATH"
    echo "Usage: $0 [apk_path]"
    exit 1
fi

echo "Analyzing APK: $APK_PATH"
echo ""

# Check for internet permission in manifest
echo "1. Checking AndroidManifest.xml for INTERNET permission..."
if command -v aapt2 &> /dev/null; then
    aapt2 dump permissions "$APK_PATH" 2>/dev/null | grep -i internet || echo "   ✅ No INTERNET permission found in manifest"
elif command -v aapt &> /dev/null; then
    aapt dump permissions "$APK_PATH" 2>/dev/null | grep -i internet || echo "   ✅ No INTERNET permission found in manifest"
else
    echo "   ⚠️  aapt/aapt2 not found, skipping manifest check"
fi

echo ""
echo "2. Checking for network-related code in DEX..."

# Check for common network libraries/classes in DEX
if command -v dexdump &> /dev/null; then
    dexdump -d "$APK_PATH" 2>/dev/null | grep -E "(HttpURLConnection|OkHttp|Retrofit|Volley|HttpClient|WebView|loadUrl|evaluateJavascript)" | head -20 || echo "   ✅ No common network classes found in DEX"
else
    echo "   ⚠️  dexdump not found, skipping DEX analysis"
fi

echo ""
echo "3. Checking for suspicious strings in native libraries..."

# Check native libraries for network-related strings
if command -v strings &> /dev/null; then
    # Extract and check native libs
    unzip -q "$APK_PATH" "lib/*" -d /tmp/apk_libs 2>/dev/null || true
    for lib in /tmp/apk_libs/lib/*/*.so; do
        if [ -f "$lib" ]; then
            strings "$lib" 2>/dev/null | grep -iE "(http|connect|socket|ssl|tls|dns|getaddrinfo|inet_pton|inet_ntop)" | head -5 || true
        fi
    done
    rm -rf /tmp/apk_libs
    echo "   ✅ Native library check complete"
else
    echo "   ⚠️  strings command not found, skipping native library check"
fi

echo ""
echo "4. Checking for Firebase/Analytics/Crashlytics..."

# Check for common tracking libraries
if command -v aapt2 &> /dev/null; then
    aapt2 dump badging "$APK_PATH" 2>/dev/null | grep -iE "(firebase|analytics|crashlytics|play-services|ads|admob)" || echo "   ✅ No Firebase/Analytics libraries detected"
else
    echo "   ⚠️  aapt2 not found, skipping"
fi

echo ""
echo "5. Checking for WebView usage (potential network vector)..."

# WebView can make network requests
if command -v aapt2 &> /dev/null; then
    aapt2 dump xmltree "$APK_PATH" AndroidManifest.xml 2>/dev/null | grep -i webview || echo "   ✅ No WebView declared in manifest"
else
    echo "   ⚠️  aapt2 not found, skipping"
fi

echo ""
echo "6. Dynamic analysis (requires rooted device or emulator)..."
echo "   To perform dynamic analysis:"
echo "   1. Install APK on test device: adb install $APK_PATH"
echo "   2. Run: adb shell dumpsys package $PACKAGE_NAME | grep -i permission"
echo "   3. Monitor network: adb shell tcpdump -i any -n"
echo "   4. Or use: adb logcat | grep -iE '(http|network|connect|socket)'"

echo ""
echo "========================================"
echo "Privacy Verification Summary"
echo "========================================"
echo ""
echo "Static checks complete. For full verification:"
echo "1. Run dynamic analysis on test device"
echo "2. Monitor network traffic for 5 minutes of app usage"
echo "3. Verify no outbound connections to any IP/domain"
echo ""
echo "Expected result: ZERO network connections"
echo ""
echo "If ANY network activity detected:"
echo "  - Check for hidden WebView loads"
echo "  - Check for analytics/crash reporting SDKs"
echo "  - Check for model auto-update mechanisms"
echo "  - Check for third-party library network calls"
echo ""
echo "Privacy guarantee: ALL processing must happen on-device."
echo "========================================"