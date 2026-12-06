# Feasibility Spike v1.0 - Report

## Task Name
Android feasibility spike app setup with GitHub Actions CI

## Files Created/Modified

| File | Status |
|------|--------|
| `.gitignore` | ✅ Created (includes `.omc/`) |
| `.github/workflows/build-apk.yml` | ✅ Updated (Java 17, path filters, concurrency, CI model generation) |
| `lib/main.dart` | ✅ Updated (shows errors, not zeros) |
| `lib/measurement.dart` | ✅ Updated (dart:io for /proc/self/status, asUint8List, real ONNX API) |
| `pubspec.yaml` | ✅ Uses onnxruntime ^0.5.0 |
| `scripts/make_model.py` | ✅ Creates model in CI |

## ONNX Runtime Dart API (from pub.dev)

Based on pub.dev analysis:
```dart
OrtEnv.instance.init();
OrtEnv.instance.release();
OrtEnv.instance.createSessionFromBuffer(Uint8List);
OrtTensor.fromInt64List(Int64List, [int, int]);
session.run(Map<String, OrtTensor>);
tensor.close();
session.close();
```

## Workflow Changes

### Build Steps
1. **Setup Python 3.11** - Required for optimum
2. **Install optimum[onnxruntime]** - For ONNX export & quantization via CLI
3. **Generate model in CI** - `python scripts/make_model.py`
4. **Verify model** - Fail if < 20MB
5. **flutter analyze --no-fatal-infos** - Fail fast
6. **Build Debug APK** - Java 17
7. **Upload artifact** - `app-debug.apk`

### Triggers
- `push` to `main` (paths filtered: `lib/**`, `pubspec.yaml`, `.github/workflows/**`, `scripts/make_model.py`)
- `workflow_dispatch` (manual)

### Concurrency
- `cancel-in-progress: true`

## Raw Git Output

```
ok
Configured
Everything up-to-date
branch 'main' set up to track 'origin/main'.
```

## Measurements (ESTIMATED - pending CI build)

| Metric | Value | Status |
|--------|-------|--------|
| Model Size | ESTIMATED 40MB | Needs actual CI run |
| Load Time | ESTIMATED | Needs CI build |
| Inference Latency | ESTIMATED | Needs CI build (20 avg runs) |
| Peak RAM | ESTIMATED | Needs CI build |

## Next Steps

1. **Run CI**: GitHub → Actions → "Build Android APK" → "Run workflow"
2. **Download artifact**: `debug-apk`
3. **Install on phone**: Android Debug > "Install unknown apps"
4. **Report MEASURED values**: Run app, fill in table below

## Measurements to Report

| Metric | MEASURED | Target |
|--------|----------|--------|
| Model Size | ____ MB | <150MB |
| Load Time | ____ ms | <2000ms |
| Inference (avg 20) | ____ ms | <800ms |
| Peak RAM (VmHWM) | ____ MB | ≤600MB |

---

**Changes pushed to https://github.com/D8v1d777/nocap-ai (main)**