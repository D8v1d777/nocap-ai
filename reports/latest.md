# Nocap-ai Engineering Report

**Status: NOT READY — feasibility benchmark only.**

## Repository baseline

- Main branch baseline inspected: `f856986d71dbca97a84fcb7c187a29cba86866f5`.
- The application source and CI are Flutter Android, while the previous README described a TWA/PWA + ONNX Runtime Web product. The README is now being corrected to distinguish product intent from implemented functionality.
- The generated model script exports `distilbert-base-multilingual-cased`. The app supplies fixed synthetic token IDs and calls ONNX Runtime; it does not tokenize real messages or produce a verified scam verdict.
- No scam-specific fine-tuning, class-label mapping, calibration, held-out evaluation, or dataset provenance was established by this audit.
- The latest recorded Actions run visible during this audit was run #1 on an earlier commit and failed. A successful current-commit APK build has not been verified.
- Physical-device performance values remain unmeasured.

## Benchmark integrity changes on `fix/benchmark-integrity-disclosure`

- UI names the app as an ONNX runtime feasibility benchmark, not a scam detector.
- Added an explicit disclosure that the fixed-input workload does not validate scam classification, real-message tokenization, labels, or end-to-end verdicts.
- Changed model/session timing to monotonic `Stopwatch` timing with microsecond resolution.
- Added three warm-up session calls excluded from the reported average; the 20 measured calls are explicitly labelled as `session.run` timing.
- Clarified that runtime target success is not product readiness.
- Replaced README capability claims with a clear distinction between intended product goals and the current feasibility spike.
- Added a pull-request trigger to the Android build workflow so changes on review branches can be built before merge.

## Verification

- Repository files and the current branch contents were inspected through GitHub.
- No Flutter/Dart toolchain is available in this environment; formatting, analysis, unit tests, model export, APK build, and on-device execution are **NOT RUN**.
- CI on this branch is pending; no green check is claimed.
- The benchmark still does not measure end-to-end message processing or detection quality.
- The benchmark's model-generation path still requires a separate compatibility and provenance audit before its artifact can be treated as a valid classifier.

## Physical-device measurements

| Metric | Measured | Target |
|---|---:|---:|
| Model size | Pending | <150 MB |
| Model/session load | Pending | <2,000 ms |
| ONNX session.run average (20, after 3 warm-ups) | Pending | <800 ms |
| Process peak RAM (VmHWM) | Pending | ≤600 MB |

Record device model, Android version, RAM, build SHA, test protocol, and raw output with any measurements.

## Next priority

1. Obtain a successful PR CI build and fix actual build failures without weakening checks.
2. Audit the generated ONNX model's architecture, inputs, outputs, task head, tokenizer, and source/license. Do not call it a scam classifier unless this is demonstrated.
3. Decide and document the intended product architecture after comparing actual source, requirements, and device constraints.
4. Implement a real, provenance-backed detection pipeline only after model/data requirements are resolved.
5. Continue offline, privacy, multilingual, OCR, evaluation, device, accessibility, and release gates.

## Production decision

**NOT READY.** A runtime benchmark pass, debug APK, or successful build is not evidence of a functioning or safe scam detector. Release approval remains a human decision.
