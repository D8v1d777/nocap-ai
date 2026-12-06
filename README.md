> [!WARNING]
> **Implementation status (2026-12-06): feasibility spike only.** The current main branch contains a Flutter Android benchmark shell. It does not yet implement the scam-detection product described below. The feature list, architecture table, performance targets, language/OCR claims, privacy guarantees, and sample metrics in this document are intended goals, not verified capabilities. Do not use this build to classify real messages or make safety decisions. See [the latest engineering report](./reports/latest.md).

# Indian Offline Scam Detector

Privacy-first scam detector for Indian users — intended to run entirely offline on a phone.

## Product intent

The intended product would help users assess suspicious SMS messages, WhatsApp forwards, and phishing attempts, including UPI fraud, fake KYC messages, digital-arrest scams, and malicious links.

## Intended capabilities (not implemented or validated)

- On-device message analysis without uploading message contents.
- English, Hindi, and Telugu support.
- Offline operation.
- Screenshot text extraction (OCR).
- Clear, uncertainty-aware explanations and safe next steps.
- Optional local-language explanations.

These are product goals only. The current feasibility spike does not provide these user-facing capabilities.

## Current implementation

- Flutter Android feasibility application.
- ONNX Runtime session creation and fixed-input runtime measurements.
- A generated ONNX artifact based on a generic multilingual DistilBERT checkpoint.
- No verified scam-specific fine-tuning, production tokenizer pipeline, class labels, calibrated verdicts, or end-to-end detection evaluation.

The benchmark's fixed synthetic token IDs are not representative user messages. A runtime pass means only that the measured runtime thresholds were met on that device; it does not mean the scam detector works or is ready for release.

## Current verification status

- CI/APK build: pending successful run on the current commit.
- Physical-device measurements: pending.
- Scam detection quality: not implemented / not evaluated.
- Dataset provenance and consent: not established.
- Privacy/offline behavior: not independently verified.
- OCR and multilingual quality: not implemented / not evaluated.
- Production readiness: **NOT READY**.

## Development

See [the latest engineering report](./reports/latest.md) for the current task, known limitations, and next verification steps. The Android build workflow is in the [workflow file](./.github/workflows/build-apk.yml).

Do not publish performance, privacy, language, or detection-quality claims until the relevant criteria have been tested and documented with reproducible evidence.
