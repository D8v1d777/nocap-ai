# Implementation Todo List

## Phase 0.5: Day 1 Feasibility Spike (1 day)

**Goal**: Verify WASM targets achievable on real device

- [ ] Borrow/test on Samsung Galaxy A12 (real device)
- [ ] Measure ONNX Runtime Web load time (cold start)
- [ ] Measure peak RAM during model inference
- [ ] Measure Tesseract.js OCR time on screenshot
- [ ] Measure total pipeline latency
- [ ] Document results: "OK to proceed" or "Needs model reduction"

**Definition of Done**: All measurements taken on real hardware, documented with pass/fail decision

---

## Phase 1: MVP - English Only (4-5 days)

**Goal**: Working English-only scam detector with precision/recall/FPR

- [ ] Project scaffolding (PWA + TWA setup)
- [ ] ONNX Runtime Web integration (WASM)
- [ ] ONNX model export & quantization pipeline
- [ ] Basic UI (text input, verdict display)
- [ ] Rules engine for obvious patterns
- [ ] ML classifier integration (DistilBERT INT8)
- [ ] Template explanation generator (English)
- [ ] Human-written test set evaluation
- [ ] **Metrics**: Precision ≥90%, Recall ≥85%, FPR ≤2%

---

## Phase 2: Multilingual Support (4-5 days)

**Goal**: Hindi and Telugu support with auto-detection

- [ ] Language detection integration
- [ ] Hindi text normalization (Devanagari)
- [ ] Telugu script handling
- [ ] Multilingual explanation templates
- [ ] **NO synthetic test data** - use human-written messages only
- [ ] Accuracy: ≥80% Hindi, ≥78% Telugu

---

## Phase 3: Screenshot Support (3 days)

**Goal**: Analyze WhatsApp screenshots via Tesseract.js OCR

- [ ] Tesseract.js integration (WASM)
- [ ] Hindi/Telugu language packs for OCR
- [ ] Image preprocessing pipeline
- [ ] Screenshot UI flow
- [ ] OCR + model pipeline optimization
- [ ] Test with real WhatsApp screenshots

---

## Phase 4: Polish & Deployment (2 days)

**Goal**: Production-ready APK with documentation

- [ ] UI/UX refinements for elderly users (large text, high contrast)
- [ ] Offline-first design (all models bundled)
- [ ] Privacy policy screen
- [ ] APK build with TWA wrapper
- [ ] Beta testing on 3-5 Indian devices
- [ ] Documentation: README, demo script

---

## Phase 5: Validation & Metrics Report (2 days)

**Goal**: Published metrics with human-written test set results

- [ ] Run benchmark suite on all target devices
- [ ] Calculate precision, recall, FPR, F1
- [ ] Verify metrics: Scam P≥90%, R≥85%, Safe FPR≤2%
- [ ] Create portfolio case study document
- [ ] Record demo video (screen + voiceover)

---

## Phase 6: Optional Qwen 0.5B Explainer (On-demand)

**Goal**: Better explanations via optional downloadable LLM

- [ ] Qwen 0.5B model converted to ONNX
- [ ] Download-on-demand mechanism (300MB)
- [ ] Integration with existing classifier pipeline
- [ ] Toggle in settings: "Detailed Explanations"
- [ ] Only used when user enables (privacy by default)

---

## Key Decisions Approved

1. ✅ **Framework**: TWA + WebAssembly (not PWA only, not React Native)
2. ✅ **ML Runtime**: ONNX Runtime Web (WASM) instead of Mobile
3. ✅ **OCR**: Tesseract.js (WASM) instead of Google ML Kit
4. ✅ **Model**: DistilBERT-multilingual INT8 quantized
5. ✅ **Explanations**: Template-based (Phase 1) → Qwen 0.5B optional (Phase 6)
6. ✅ **Test Set**: Human-written only (no synthetic data)
7. ✅ **Metrics**: Precision, Recall, FPR per class (not just accuracy)
8. ✅ **Memory Target**: ≤600MB (WASM allocation)
9. ✅ **Latency Target**: ≤2s (WASM compilation overhead)

---

## Risk Register (Updated)

| Risk | Mitigation | Owner |
|------|------------|-------|
| Low Telugu accuracy | Human validation, community feedback | Me |
| WASM memory too high | Fallback to rules-only mode | Me |
| OCR poor on Telugu | Tesseract.js traineddata validation | Me |
| Privacy violation | Code audit before release | Me |
| False positives on OTPs | Whitelist bank patterns | Me |
| Cold-start UX | Loading indicator, warmup | Me |