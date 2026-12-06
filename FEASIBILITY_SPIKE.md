# Feasibility Spike v1.0

**Minimal Android app measuring ONNX Runtime Mobile on-device performance**
- Built via GitHub Actions
- Flutter, no local build required
- ONNX model downloaded in CI

---

## Packages Verified on pub.dev

| Package | Version | Android arm64 | Notes |
|---------|---------|---------------|-------|
| `onnxruntime` | 0.5.0+1 | ✅ Yes | Official ONNX Runtime for Dart |
| `intl` | 0.18.0 | N/A | Localization (Phase 2) |

**Source**: https://pub.dev/packages/onnxruntime

---

## Termux Commands

```bash
cd /home/D/indian-scam-detector

# 1. Create directories
mkdir -p android/app/src/main/aot
mkdir -p lib
mkdir -p assets
mkdir -p .github/workflows
mkdir -p reports

# 2. Initialize git
git init
git remote add origin https://github.com/YOUR_USERNAME/scam-detector.git

# 3. Create initial commit
git add -A
git commit -m "Initial structure: Android spike app + CI workflow"
git push -u origin main
```

---

## Files Created

| File | Purpose |
|------|---------|
| `lib/main.dart` | Spike UI showing MEASURED results |
| `lib/measurement.dart` | ONNX loading, timing, RAM reading |
| `pubspec.yaml` | Dependencies, Android config |
| `android/build.gradle` | Gradle config |
| `.github/workflows/build-apk.yml` | Java 17 CI workflow |
| `reports/latest.md` | This file |

---

## Expected Measurements (from CI build)

| Metric | Format | Requirement |
|--------|--------|-------------|
| Model Size | MEASURED MB | <150MB |
| Load Time | MEASURED ms | <2000ms |
| Inference | MEASURED ms (avg 20) | <800ms |
| Peak RAM | MEASURED MB (VmHWM) | ≤600MB |
| VmRSS | MEASURED MB | Reference only |

**Status: PENDING YOUR GO-AHEAD TO CREATE FILES**