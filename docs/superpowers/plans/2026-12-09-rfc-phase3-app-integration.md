# RFC: Phase 3 — Real App Features (Flutter + ONNX Runtime Mobile Integration)

**Status:** Planning  
**Branch:** `fix/benchmark-integrity-disclosure`  
**Prerequisites:** Phase 2 transformer training complete (ONNX model + tokenizer available)  
**Goal:** Build the actual scam detection app with message input, ONNX inference, calibrated verdicts, and explanations — all offline.

---

## Dependency Graph

```
Phase 2 Complete (Transformer ONNX Model)
    │
    ├── RFC-3.1: Dart BPE Tokenizer (depends on: exported vocab.json + merges.txt)
    ├── RFC-3.2: ONNX Classifier Service (depends on: model.onnx, tokenizer)
    ├── RFC-3.3: Calibration Layer (depends on: validation set ECE from Phase 2)
    ├── RFC-3.4: Input Pipeline (independent — paste, share, OCR)
    │       ├── RFC-3.4a: Paste/Text Input
    │       ├── RFC-3.4b: Share Sheet Integration
    │       └── RFC-3.4c: Screenshot OCR (ML Kit / TFLite)
    ├── RFC-3.5: Verdict UI (depends on: classifier, calibration)
    ├── RFC-3.6: Explanation Templates (multilingual)
    ├── RFC-3.7: Privacy Enforcement (no network, no logging)
    ├── RFC-3.8: Accessibility (TalkBack, contrast, touch targets)
    └── RFC-3.9: Integration Tests (end-to-end)
```

---

## Unit Specifications

### RFC-3.1: Dart BPE Tokenizer
- **ID:** RFC-3.1
- **Depends on:** Phase 2 tokenizer export (`vocab.json`, `merges.txt`)
- **Scope:** Implement BPE tokenization in Dart matching training tokenizer exactly
- **Files:** `lib/tokenizer.dart`, `lib/tokenizer_test.dart`, assets/vocab.json, assets/merges.txt
- **Acceptance Tests:**
  - Round-trip: encode → decode preserves text for EN, BN, code-mixed samples
  - Matches Python tokenizer output token-for-token on 100 test strings
  - Handles special tokens: [CLS], [SEP], [PAD], [UNK]
  - Truncation at max_length (512) matches training
- **Risk Level:** Medium (tokenizer mismatch = broken inference)
- **Rollback:** Use Python tokenizer via platform channel if Dart fails

### RFC-3.2: ONNX Classifier Service
- **ID:** RFC-3.2
- **Depends on:** RFC-3.1, Phase 2 model.onnx
- **Scope:** Load ONNX model, run inference, return logits/probabilities
- **Files:** `lib/classifier_service.dart`, `lib/classifier_service_test.dart`
- **Acceptance Tests:**
  - Model loads from assets without error
  - Inference on known test input matches Python ONNX Runtime output (max diff < 1e-4)
  - Handles variable batch sizes (1-8)
  - Memory usage < 600MB peak on low-end device
  - Cold start < 2000ms, warm inference < 800ms
- **Risk Level:** High (core inference path)
- **Rollback:** Fallback to TF-IDF model if ONNX fails

### RFC-3.3: Calibration Layer
- **ID:** RFC-3.3
- **Depends on:** Phase 2 validation ECE, reliability diagram
- **Scope:** Temperature scaling or isotonic regression from validation set
- **Files:** `lib/calibration.dart`, `lib/calibration_test.dart`
- **Acceptance Tests:**
  - Calibrated probabilities match validation set reliability diagram
  - ECE on validation set < 0.05 after calibration
  - No degradation on test set
- **Risk Level:** Medium
- **Rollback:** Use uncalibrated softmax with conservative thresholds

### RFC-3.4: Input Pipeline
- **ID:** RFC-3.4
- **Depends on:** None (parallelizable)
- **Scope:** Three input paths — paste, share sheet, screenshot OCR
- **Sub-units:**
  - **RFC-3.4a:** Paste/Text Input — multiline text field, language detection
  - **RFC-3.4b:** Share Sheet — Android intent filter, extract text from shared content
  - **RFC-3.4c:** Screenshot OCR — ML Kit Text Recognition (offline), Hindi/Telugu support
- **Files:** `lib/input_pipeline.dart`, `lib/ocr_service.dart`, `lib/language_detection.dart`
- **Acceptance Tests:**
  - Paste: handles 5000+ char input, auto-detects language
  - Share: receives SMS/WhatsApp/email text via intent
  - OCR: extracts text from test screenshots (EN, HI, TE), < 3s latency
- **Risk Level:** Medium (OCR accuracy varies)
- **Rollback:** OCR as optional feature; text input always works

### RFC-3.5: Verdict UI
- **ID:** RFC-3.5
- **Depends on:** RFC-3.2, RFC-3.3
- **Scope:** Scam / Suspicious / Likely Safe verdict with uncertainty state
- **Files:** `lib/verdict_page.dart`, `lib/verdict_page_test.dart`
- **Acceptance Tests:**
  - Three verdict states render correctly with icons/colors
  - Uncertainty state shown when confidence < threshold
  - Explanation text visible and readable
  - Language auto-detected + manual override
  - Large text / high contrast mode for elderly users
- **Risk Level:** Low
- **Rollback:** Simple text-based verdict if UI fails

### RFC-3.6: Explanation Templates
- **ID:** RFC-3.6
- **Depends on:** RFC-3.2 (feature attribution)
- **Scope:** Plain-language reasons for verdict (suspicious URL, OTP request, impersonation, etc.)
- **Files:** `lib/explanations.dart`, `lib/i18n/` (en, hi, te)
- **Acceptance Tests:**
  - Templates cover top 10 scam patterns (UPI, KYC, OTP, job, loan, delivery, etc.)
  - Hindi and Telugu translations reviewed by native speakers
  - No PII in explanations (URLs redacted)
  - Template selection matches classifier signals
- **Risk Level:** Low
- **Rollback:** Generic "suspicious pattern detected" fallback

### RFC-3.7: Privacy Enforcement
- **ID:** RFC-3.7
- **Depends on:** All above
- **Scope:** Verify no network calls, no message content in logs/crashes
- **Files:** `lib/privacy.dart`, network test script
- **Acceptance Tests:**
  - mitmproxy captures zero outbound requests during inference
  - Logcat contains no message text, tokens, or probabilities
  - Crash reports (if any) sanitized
  - All models/assets bundled in APK (no downloads)
- **Risk Level:** Critical (product principle)
- **Rollback:** N/A — must pass before release

### RFC-3.8: Accessibility
- **ID:** RFC-3.8
- **Depends on:** RFC-3.5
- **Scope:** TalkBack, switch access, contrast, font scaling
- **Files:** UI files (semantic labels, contrast ratios)
- **Acceptance Tests:**
  - TalkBack reads verdict, explanation, actions
  - Contrast ratio ≥ 4.5:1 for all text
  - Touch targets ≥ 48dp
  - Font scaling up to 200% works
- **Risk Level:** Low
- **Rollback:** Basic accessibility only

### RFC-3.9: Integration Tests
- **ID:** RFC-3.9
- **Depends on:** All above
- **Scope:** End-to-end: share sheet → OCR → tokenizer → classifier → verdict
- **Files:** `integration_test/app_test.dart`, `test/widget_test.dart`
- **Acceptance Tests:**
  - Paste "fake UPI message" → Scam verdict with explanation
  - Paste real OTP → Safe/Likely Safe
  - Screenshot of WhatsApp forward → OCR → verdict
  - Offline mode verified (airplane mode)
- **Risk Level:** Medium
- **Rollback:** Manual testing checklist

---

## Execution Order

1. **RFC-3.1** (tokenizer) — blocks RFC-3.2
2. **RFC-3.4** (input pipeline) — parallel, no deps
3. **RFC-3.2** (classifier) — after RFC-3.1
4. **RFC-3.3** (calibration) — after RFC-3.2, uses Phase 2 data
5. **RFC-3.5** (verdict UI) — after RFC-3.2, RFC-3.3
6. **RFC-3.6** (explanations) — after RFC-3.5
7. **RFC-3.7** (privacy) — after all features integrated
8. **RFC-3.8** (accessibility) — after RFC-3.5
9. **RFC-3.9** (integration tests) — last

---

## Phase 4: Device Validation & Release (Future)

Separate RFC after Phase 3 complete:
- RFC-4.1: Physical device matrix testing (A12, Redmi Note 9, Narzo 30, emulator)
- RFC-4.2: Security/privacy audit (network, logs, crashes)
- RFC-4.3: Accessibility audit
- RFC-4.4: Multilingual review (native HI/TE speakers)
- RFC-4.5: Adversarial testing (FP/FN analysis on real messages)
- RFC-4.6: Signed release (Play Console internal → closed → production)
- RFC-4.7: Documentation (user guide, privacy policy, model cards)