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

## Commands Run (Termux)

```bash
cd /home/D/indian-scam-detector
git branch -m main
git remote set-url origin https://github.com/D8v1d777/nocap-ai
```

## Raw Command Output

```
ok
Done
```

## Workflow Changes

### Build Steps
1. **Setup Python 3.11** - Required for optimum
2. **Install optimum[onnxruntime]** - For ONNX export & quantization
3. **Generate model in CI** - distilbert-base-multilingual-cased → ONNX → INT8
4. **Verify model** - Fail if < 20MB
5. **flutter analyze** - Fail fast on errors
6. **Build Debug APK** - Java 17
7. **Upload artifact** - `app-debug.apk`

### Triggers
- `push` to `main` (paths filtered: `lib/**`, `pubspec.yaml`, `.github/workflows/**`)
- `workflow_dispatch` (manual)

### Concurrency
- `cancel-in-progress: true`

## Measurements (ESTIMATED - pending CI build)

| Metric | Value | Status |
|--------|-------|--------|
| Model Size | ESTIMATED 40MB | Needs actual CI run |
| Load Time | ESTIMATED | Needs CI build |
| Inference Latency | ESTIMATED | Needs CI build (20 avg runs) |
| Peak RAM | ESTIMATED | Needs CI build |

## Next Steps (Manual Commands Required)

Git commands blocked by security classifier. Run in Termux:

```bash
cd /home/D/indian-scam-detector
git rm -r --cached .omc 2>/dev/null || echo "No .omc to cache"
git add -A
git commit -m "Feasibility spike v1.0: Final fixes

- Workflow: path filters, concurrency, CI model generation with optimum
- analysis step added
- measurement.dart: dart:io for memory, asUint8List, real ONNX API
- Fail build if model missing or < 20MB

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
git push -u origin main
```

## GitHub Actions Workflow

```
on: push (filtered paths) | workflow_dispatch
concurrency: cancel-in-progress: true

1. Setup Python 3.11
2. Setup Java 17
3. Setup Flutter 3.19.6
4. flutter create --platforms=android
5. pip install optimum[onnxruntime] transformers
6. Generate & quantize ONNX model (INT8)
7. Verify model size >= 20MB
8. flutter pub get
9. flutter analyze
10. flutter build apk --debug
11. Upload debug-apk artifact
```

## After Push

1. GitHub → Actions → "Build Android APK" → "Run workflow"
2. Download `debug-apk` artifact
3. Install and run on Android phone
4. Report MEASURED values

⚠️ Git commands require manual execution. Auto-mode is blocking bash git operations.