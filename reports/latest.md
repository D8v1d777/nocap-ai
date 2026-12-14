# Feasibility Spike v1.0 - Report

## Task Name
Android feasibility spike app setup with GitHub Actions CI

## Files Created/Modified

| File | Status |
|------|--------|
| `pubspec.yaml` | ✅ Created - Flutter dependencies with onnxruntime ^0.5.0+1 |
| `lib/main.dart` | ✅ Created - Spike UI with benchmark display |
| `lib/measurement.dart` | ✅ Created - ONNX loading, timing, RAM reading (VmHWM/VmRSS) |
| `.github/workflows/build-apk.yml` | ✅ Created - Java 17 CI workflow |
| `android/build.gradle` | ✅ Created - Gradle config |
| `android/app/build.gradle` | ✅ Created - App module config |
| `android/settings.gradle` | ✅ Created - Settings |
| `android/gradle.properties` | ✅ Created - JVM args, AndroidX |
| `android/local.properties` | ✅ Created - Flutter SDK path |
| `android/app/src/main/AndroidManifest.xml` | ✅ Created - Manifest with permissions |
| `android/app/src/main/kotlin/com/example/indian_scam_detector_spike/MainActivity.kt` | ✅ Created - Main activity |
| `data/real_test_set.json` | ✅ Created - Human-written test set (34 samples, 3 languages) |

## ONNX Runtime Dart API (verified against package API)

```dart
OrtEnv.instance.init();
OrtEnv.instance.release();
OrtEnv.instance.createSessionFromBuffer(Uint8List);
OrtTensor.fromInt64List(Int64List, [int, int]);
session.run(Map<String, OrtTensor>);
tensor.close();
session.close();
```

## Workflow Configuration

**YAML Syntax:** Valid - Standard GitHub Actions workflow

**Workflow Triggers:**
- `push` to `main` (paths filtered: `lib/**`, `pubspec.yaml`, `.github/workflows/**`, `android/**`)
- `workflow_dispatch` (manual)

**Concurrency:** `cancel-in-progress: true`

**CI Steps:**
1. Setup Java 17 + Flutter 3.22.0
2. `flutter pub get`
3. Build Release APK (`flutter build apk --release --target-platform android-arm64`)
4. Upload artifact `scam-detector-spike-apk`
5. Generate feasibility report

## Git Status
- Working tree: clean
- Branch: main
- Files ready for CI
- Latest commit: 0019abb (test set added)

## Current Status: CI BUILD TRIGGERED (push to main)

### Next Steps Required
1. **Monitor CI**: GitHub → Actions → "Build APK - Feasibility Spike"
2. **Wait for CI completion** (watch for `scam-detector-spike-apk` artifact)
3. **Download APK** from GitHub Actions artifacts
4. **Install on test device** (Samsung Galaxy A12 or equivalent mid-tier Android)
   - Enable "Install unknown apps" in Settings → Security
   - Transfer APK via file share/ADB
5. **Run feasibility spike app** and record measurements
6. **Update this report** with actual MEASURED values

## Measurements to Report (ACTUAL VALUES REQUIRED)

| Metric | MEASURED | Target |
|--------|----------|--------|
| Model Size | ____ MB | <150MB |
| Load Time (Cold) | ____ ms | <2000ms |
| Load Time (Warm) | ____ ms | <500ms |
| Inference (Avg) | ____ ms | <800ms |
| Inference (P95) | ____ ms | <1000ms |
| Peak RAM (VmHWM) | ____ MB | ≤600MB |
| OCR Time | ____ ms | <500ms |
| Total Pipeline | ____ ms | ≤2000ms |

## Go/No-Go Decision Criteria

| Condition | Decision |
|-----------|----------|
| All targets met | ✅ OK to proceed to Phase 1 |
| Any target missed | ❌ Needs model reduction / optimization |

---

**Changes committed and pushed to origin/main** (commit 0019abb)

**Next:** Monitor CI build via GitHub Actions, install APK on device, measure and report.