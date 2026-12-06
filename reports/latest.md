# Nocap-ai Engineering Report

**Status: NOT READY — feasibility benchmark only.**

## Repository baseline

- Main branch baseline inspected: `f856986d71dbca97a84fcb7c187a29cba86866f5`.
- Implementation and CI are Flutter Android, while the former README described a TWA/PWA + ONNX Runtime Web product. README claims now distinguish intended product goals from implemented functionality.
- The selected Hugging Face checkpoint is a pretrained multilingual DistilBERT model, not a scam classifier. The app uses fixed synthetic token IDs and does not tokenize real messages or produce a verified scam verdict.
- No scam-specific fine-tuning, class-label mapping, calibration, held-out evaluation, or dataset provenance was established.
- Physical-device performance values remain unmeasured.

## CI root cause and remediation

- Failed Actions logs for run `47672854456` showed `flutter create` failing dependency resolution: `onnxruntime: ^0.5.0` matched no published versions. Pub suggested `^1.4.1`.
- Updated the dependency to `onnxruntime: ^1.4.1`.
- Migrated the Dart benchmark to the documented 1.4.1 API: `OrtSession.fromBuffer`, `OrtValueTensor.createTensorWithDataList`, `OrtRunOptions`, and `runAsync`, with explicit native-resource cleanup.
- Added a pull-request workflow trigger. The corrected dependency passed Flutter project initialization in the first retry. That run was superseded while the model-generation stage was running; a new run is required for the latest model-generator changes.

## Benchmark integrity changes on `fix/benchmark-integrity-disclosure`

- UI identifies the app as an ONNX runtime feasibility benchmark, not a scam detector.
- Explicitly discloses that fixed synthetic inputs do not validate scam classification, real-message tokenization, labels, or end-to-end verdicts.
- Cold-load timing uses monotonic `Stopwatch` timing and includes bundled model asset read, environment initialization, and session creation.
- Three warm-up inference calls are excluded; the 20 measured `runAsync` calls use microsecond-resolution timing.
- Output tensors are released after every run; input tensors, run options, session, session options, and environment are released in `finally`.
- Reworked model generation to export a generic `feature-extraction` model instead of requesting a text-classification head from a base checkpoint. Quantization uses the documented ARM64 CLI path.
- Generated artifact is named `runtime-benchmark-model_quantized.onnx`, not `scams-detector_quantized.onnx`. Build metadata records model identity, task, license, input/output names, and SHA-256; generation rejects a logits output.
- README no longer presents intended privacy, language, OCR, detection, or performance features as implemented facts.

## Verification

- Inspected repository source, model-generation script, README, workflow, and failed Actions logs.
- Package API and Optimum CLI usage were checked against published documentation.
- No local Flutter/Dart toolchain is available here; formatting, static analysis, unit tests, model export, APK build, and device execution are not run locally.
- Latest CI for the current branch head: pending; no green check is claimed.
- The benchmark does not measure end-to-end message processing or detection quality.
- The feature-extraction model is only a runtime workload. It must not be treated as a scam classifier.

## Physical-device measurements

| Metric | Measured | Target |
|---|---:|---:|
| Model size | Pending | <150 MiB |
| Cold load (asset + environment + session) | Pending | <2,000 ms |
| ONNX runAsync average (20, after 3 warm-ups) | Pending | <800 ms |
| Process peak RAM (VmHWM) | Pending | ≤600 MiB |

Record device model, Android version, RAM, build SHA, test protocol, and raw output with any measurements.

## Next priority

1. Verify CI on the latest PR head and fix any new failures using the actual logs.
2. Verify ONNX input/output compatibility and the generated model hash in the Android app.
3. Decide and document the intended product architecture after comparing actual source, requirements, and device constraints.
4. Implement a real, provenance-backed detection pipeline only after model/data requirements are resolved.
5. Continue offline, privacy, multilingual, OCR, evaluation, device, accessibility, and release gates.

## Production decision

**NOT READY.** A runtime benchmark pass, debug APK, or successful build is not evidence of a functioning or safe scam detector. Release approval remains a human decision.
