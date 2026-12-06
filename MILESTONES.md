# Implementation Milestones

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

### Definition of Done
User can paste English text → gets verdict + explanation in ~2s with:
- Scam Precision ≥90%
- Scam Recall ≥85%
- False Positive Rate ≤2%

### Tasks
- [ ] Project scaffolding (PWA + TWA setup)
- [ ] ONNX Runtime Web integration (WASM)
- [ ] ONNX model export & quantization pipeline
- [ ] Basic UI (text input, verdict display)
- [ ] Rules engine for obvious patterns
- [ ] ML classifier integration (DistilBERT INT8)
- [ ] Template explanation generator (English)
- [ ] Human-written test set evaluation
- [ ] Measure RAM on Galaxy A12 emulator

---

## Phase 2: Multilingual Support (4-5 days)

**Goal**: Hindi and Telugu support with auto-detection

### Definition of Done
App correctly identifies language and provides localized explanations with:
- Hindi Accuracy ≥80%
- Telugu Accuracy ≥78%

### Tasks
- [ ] Language detection integration
- [ ] Hindi text normalization (Devanagari)
- [ ] Telugu script handling
- [ ] Multilingual explanation templates
- [ ] **NO synthetic test data** - use human-written messages only
- [ ] Collect human-written Hindi messages from contacts
- [ ] Collect human-written Telugu messages from contacts
- [ ] Model evaluation on all 3 languages

---

## Phase 3: Screenshot Support (3 days)

**Goal**: Analyze WhatsApp screenshots via Tesseract.js OCR

### Definition of Done
User can upload screenshot → app detects text → provides verdict

### Tasks
- [ ] Tesseract.js integration (WASM)
- [ ] Hindi/Telugu language packs for OCR
- [ ] Image preprocessing pipeline
- [ ] Screenshot UI flow
- [ ] OCR + model pipeline optimization
- [ ] Test with real WhatsApp screenshots

---

## Phase 4: Polish & Deployment (2 days)

**Goal**: Production-ready APK with documentation

### Definition of Done
APK under 150MB, privacy policy complete, beta tested

### Tasks
- [ ] UI/UX refinements for elderly users (large text, high contrast)
- [ ] Offline-first design (all models bundled)
- [ ] Privacy policy screen
- [ ] APK build with TWA wrapper
- [ ] Beta testing on 3-5 Indian devices
- [ ] Documentation: README, demo script

---

## Phase 5: Validation & Metrics Report (2 days)

**Goal**: Published metrics with human-written test set results

### Definition of Done
All metrics verified on human-written test set, case study published

### Tasks
- [ ] Run benchmark suite on all target devices
- [ ] Calculate precision, recall, FPR, F1
- [ ] Verify metrics: Scam P≥90%, R≥85%, Safe FPR≤2%
- [ ] Create portfolio case study document
- [ ] Record demo video (screen + voiceover)

---

## Phase 6: Optional Qwen 0.5B Explainer (On-demand)

**Goal**: Better explanations via optional downloadable LLM

### Definition of Done
User can enable "Detailed Explanations" for LLM-powered reasoning

### Tasks
- [ ] Qwen 0.5B model converted to ONNX
- [ ] Download-on-demand mechanism (300MB)
- [ ] Integration with existing classifier pipeline
- [ ] Toggle in settings: "Detailed Explanations"
- [ ] Only used when user enables (privacy by default)
- [ ] Test on 4GB RAM device (may need to reduce model)

---

## Success Criteria Checklist

| Criteria | Target | Measurement |
|----------|--------|-------------|
| ☐ Overall Accuracy | ≥85% | Human-written test set |
| ☐ Scam Precision | ≥90% | Minimize false alarms |
| ☐ Scam Recall | ≥85% | Catch real scams |
| ☐ Safe FPR | ≤2% | Avoid legit OTPs |
| ☐ Model Size | ≤150MB | ONNX INT8 quantized |
| ☐ RAM Usage | ≤600MB | WASM heap |
| ☐ Latency (warm) | ≤2s | Text → Verdict |
| ☐ APK Size | ≤200MB | Including all assets |
| ☐ Test Set | Human-written only | No synthetic data |

---

## Daily Checkpoints (Sprint Format)

**Day 1 Morning**: "Feasibility spike complete - WASM loads in 650ms, 420MB RAM peak"
**Day 2 Evening**: "English MVP working - 89% precision, 87% recall on 50 sample messages"
**Day 4 Afternoon**: "Hindi support added - auto-detection working"
**Day 6 Evening**: "Telugu support added - 78% accuracy verified"
**Day 8 Morning**: "Screenshot OCR working - Tesseract.js + model pipeline at 1.8s"
**Day 10 Evening**: "APK built (148MB), beta testers onboarded"
**Day 12 Morning**: "Metrics verified - precision 91%, FPR 1.8%, all targets met"
**Day 14 Evening**: "Case study published, demo video recorded, portfolio ready"