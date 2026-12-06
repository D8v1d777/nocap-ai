# Nocap-ai Engineering Report

**Status: NOT READY — feasibility benchmark only.**

## Repository baseline

- Main branch baseline inspected: `f856986d71dbca97a84fcb7c187a29cba86866f5`.
- The implementation and CI are Flutter Android, while the former README described a TWA/PWA + ONNX Runtime Web product. README claims have been replaced with an explicit distinction between product intent and implemented functionality.
- The model-generation script exports `distilbert-base-multilingual-cased`. The app supplies fixed synthetic token IDs; it does not tokenize real messages or produce a verified scam verdict.
- No scam-specific fine-tuning, class-label mapping, calibration, held-out evaluation, or dataset provenance was established by this audit.
- Physical-device performance values remain unmeasured.

## CI root cause and remediation

- Inspected failed GitHub Actions job logs for run `47672854456`.
- Failure occurred during `flutter create` dependency resolution: `onnxruntime: ^0.5.0` matched no published versions. Pub suggested `^1.4.1`.
- Updated the dependency to `onnxruntime: ^1.4.1`.
- The previous Dart code also used APIs that do not match the documented 1.4.1 package interface. Migrated to `OrtSession.fromBuffer`, `OrtValueTensor.createTensorWithDataList`, `OrtRunOptions`, and `runAsync`, with explicit release of output tensors, input tensors, run options, session, session options, and environment.
- Added a pull-request workflow trigger. A PR build has run, but the earlier attempt failed before the dependency correction. The post-correction run must be checked before claiming a pass.

## Benchmark integrity changes on `fix/benchmark-integrity-disclosure`

- UI identifies the app as an ONNX runtime feasibility benchmark, not a scam detector.
- Explicitly discloses that fixed synthetic inputs do not validate scam classification, real-message tokenization, labels, or end-to-end verdicts.
- Cold-load timing now uses monotonic `Stopwatch` timing and includes bundled model asset read, environment initialization, and session creation.
- Three warm-up inference calls are excluded; the 20 measured `runAsync` calls use microsecond-resolution timing.
- Output tensors are released after every run; inputs, run options, session, options, and environment are released in `finally`.
- README no longer presents intended privacy, language, OCR, detection, or performance features as implemented facts.
- CI now runs on pull requests.

## Verification

- Inspected repository source, model-generation script, README, workflow, and failed Actions logs.
- Package API references were checked against the published `onnxruntime 1.4.1` documentation.
- No local Flutter/Dart toolchain is available here; formatting, static analysis, unit tests, model export, APK build, and device execution are not run locally.
- Post-correction PR CI status: pending verification.
- The benchmark still does not measure end-to-end message processing or detection quality.
- The model-generation path still requires a compatibility, architecture, tokenizer, task-head, and provenance audit before its artifact can be treated as a classifier.

## Physical-device measurements

| Metric | Measured | Target |
|---|---:|---:|
| Model size | Pending | <150 MB |
| Cold load (asset + environment + session) | Pending | <2,000 ms |
| ONNX runAsync average (20, after 3 warm-ups) | Pending | <800 ms |
| Process peak RAM (VmHWM) | Pending | ≤600 MB |

Record device model, Android version, RAM, build SHA, test protocol, and raw output with any measurements.

## Next priority

1. Verify the post-correction PR CI run; fix any new failures from actual logs.
2. Audit the generated ONNX model's architecture, inputs, outputs, task head, tokenizer, and source/license. Do not call it a scam classifier unless demonstrated.
3. Decide and document the intended product architecture after comparing actual source, requirements, and device constraints.
4. Implement a real, provenance-backed detection pipeline only after model/data requirements are resolved.
5. Continue offline, privacy, multilingual, OCR, evaluation, device, accessibility, and release gates.

## Production decision

**NOT READY.** A runtime benchmark pass, debug APK, or successful build is not evidence of a functioning or safe scam detector. Release approval remains a human decision.
