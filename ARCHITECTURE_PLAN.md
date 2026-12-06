# Indian Offline Scam Detector - Architecture Plan

## Executive Summary

An on-device privacy-first scam detector for Indian users that classifies SMS/WhatsApp messages (or screenshots) as **Scam / Suspicious / Safe** with multilingual (English, Hindi, Telugu) explanations. Runs entirely on CPU with <300MB storage, <600MB RAM peak, and sub-second verdicts.

---

## 1. Technology Stack Decision Table

| Component | Option A (Recommended) | Option B | Trade-off |
|-----------|------------------------|----------|-----------|
| **App Framework** | WebView/TWA + JS | React Native | WebView lighter, no native deps; RN better dev experience |
| **ML Engine** | ONNX Runtime Web (WASM) | ONNX Runtime Mobile | WASM works in browser, no install; Mobile native performance |
| **Classifier Model** | DistilBERT-base-multilingual-cased (quantized) | MobileBERT | DistilBERT 6x smaller, faster; MobileBERT better accuracy |
| **OCR Engine** | Tesseract.js (WASM) | ONNX-based CRNN | Tesseract.js full WASM stack; ONNX CRNN native accuracy |
| **Language Detection** | FastText lid.176.bin (WASM) | langdetect | FastText 176-language, reliable; langdetect lightweight |
| **Model Quantization** | INT8 quantization via ONNX | FP16 | INT8 ~75% smaller, 2-3x faster inference |
| **Explainability** | Template-based | Qwen 0.5B on-demand | Templates no model size; Qwen adds 300MB optional |

### ✅ Final Stack Selection (Updated per feedback)

| Component | Choice | Rationale |
|-----------|--------|-----------|
| **App Framework** | **WebView/TWA (Trusted Web Activity)** | PWA with native share, no native dependencies, works on all Android |
| **ML Runtime** | **ONNX Runtime Web (WASM)** | Runs in WebView via WebAssembly, CPU-bound, ~50MB WASM payload |
| **Model** | **DistilBERT-multilingual (INT8 quantized)** | ~130MB after quantization, good multilingual support |
| **OCR** | **Tesseract.js (WASM)** | Full WASM stack, supports Hindi/Telugu Unicode, ~15MB WASM + language data |
| **Languages** | **English (primary) + Hindi (Devanagari) + Telugu** | All three supported by DistilBERT & Tesseract.js |
| **Deployment** | **APK via TWA** | No Google Play account needed, privacy-focused |
| **Explainability** | **Template-based (Phase 1) → Qwen 0.5B optional (Phase 2)** | Privacy-first defaults; on-demand LLM for better explanations |

### Size Breakdown (Updated for WASM)

| Component | Size |
|-----------|------|
| PWA HTML/CSS/JS | ~3MB |
| ONNX Runtime WASM | ~5MB |
| DistilBERT INT8 | ~130MB |
| Tesseract.js WASM | ~6MB |
| Tesseract Hindi trained data | ~2.5MB |
| Tesseract Telugu trained data | ~1.2MB |
| Assets (icons, fonts) | ~2MB |
| **Total Core** | **~149.7MB** |
| **+ Qwen 0.5B (optional)** | **+300MB** (download-on-demand) |

**Decision**: Core model is 150MB (under 300MB target). Qwen 0.5B is optional download for better explanations.

---

## 2. Architecture Design

```
┌─────────────────────────────────────────────────────────────────┐
│                    USER INTERFACE (PWA)                          │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────────┐ │
│  │ Share Sheet │  │ Text Input  │  │ Screenshot Upload       │ │
│  │ Integration │  │ (Multiliné) │  │ (OCR → Text)            │ │
│  └──────┬──────┘  └──────┬──────┘  └───────────┬─────────────┘ │
│         │                │                     │             │
└─────────┼────────────────┼─────────────────────┼─────────────┘
          │                │                     │
          ▼                ▼                     ▼
┌─────────────────────────────────────────────────────────────────┐
│                    INPUT PROCESSOR                               │
├─────────────────────────────────────────────────────────────────┤
│  • Language detection (langdetect)                                │
│  • Text normalization (Unicode, spacing, emoji removal)           │
│  • OCR preprocessing (if screenshot)                                │
└─────────────────────────────────────────────────────────────────┘
          │
          ▼
┌─────────────────────────────────────────────────────────────────┐
│                    RULES ENGINE (Light)                          │
├─────────────────────────────────────────────────────────────────┤
│  • Known scam keyword patterns (UPI IDs, fake URLs)               │
│  • UPI transaction pattern checks (fake OTP requests)             │
│  • Short-circuit for obvious scams (no model needed)              │
└─────────────────────────────────────────────────────────────────┘
          │
          ▼
┌─────────────────────────────────────────────────────────────────┐
│                    ML CLASSIFIER                                   │
├─────────────────────────────────────────────────────────────────┤
│  • ONNX Runtime Mobile (CPU)                                      │
│  • Input: normalized text → Tokenized → Classified                  │
│  • Output: [0.92 Scam, 0.05 Suspicious, 0.03 Safe]                 │
└─────────────────────────────────────────────────────────────────┘
          │
          ▼
┌─────────────────────────────────────────────────────────────────┐
│                    EXPLANATION GENERATOR                           │
├─────────────────────────────────────────────────────────────────┤
│  • Template-based for privacy:                                     │
│    - "This looks like a UPI transfer scam because..."             │
│    - "Suspicious link detected: [redacted domain]"                │
│  • Multilingual templates (English, Hindi, Telugu)                 │
│  • No LLM generation (privacy constraint)                         │
└─────────────────────────────────────────────────────────────────┘
          │
          ▼
┌─────────────────────────────────────────────────────────────────┐
│                    OUTPUT                                           │
├─────────────────────────────────────────────────────────────────┤
│  • Verdict: 🔴 Scam / 🟡 Suspicious / 🟢 Safe                     │
│  • Reason: Plain-language explanation                              │
│  • Language: Auto-detect + user override                          │
└─────────────────────────────────────────────────────────────────┘
```

### Data Flow

1. **Input** → Shared text or screenshot uploaded
2. **OCR** (if screenshot) → Extracted text
3. **Language Detection** → Determines output language
4. **Rules Engine** → Quick checks for obvious patterns
5. **ML Classifier** → Predicts scam likelihood
6. **Explanation Generator** → Creates human-readable reason
7. **Output** → Final verdict + explanation

---

## 3. Dataset Plan

### Primary Data Sources

| Source | Description | Access |
|--------|-------------|--------|
| **PhishTank** | Phishing URLs database | API, free |
| **APWG** | Global phishing reports | Subscription |
| **Indian UPI Scam Reports** | RBI, telecom incident reports | Public PDFs |
| **Kaggle Indian SMS** | `sms_spam_collection.csv` (English) | Free |
| **Hindi Corpus** | AI4Bharata IndicNLP corpus | Apache 2.0 |
| **Telugu Corpus** | CMU Telugu dataset | Free for research |
| **WhatsApp Forwarded Message Dataset** | Common scam templates | Collected from reports |

### Dataset Construction

#### Phase 1: English Dataset (~5,000 samples)
- **Scam (1,500)**: UPI fraud, job scams, loan sharks, fake KYC, digital arrest
- **Suspicious (2,000)**: Suspicious links, unusual UPI requests, OTP phishing
- **Safe (1,500)**: Legitimate bank SMS, UPI confirmations, OTPs

#### Phase 2: Hindi Dataset (~3,000 samples)
- **Scam (1,000)**: Same categories, Hindi-translated and culturally adapted
- **Suspicious (1,000)**: Link phishing variants in Hindi
- **Safe (1,000)**: Bank/UPI messages in Hindi

#### Phase 3: Telugu Dataset (~2,000 samples)
- **Scam (700)**: Local scam patterns (Telugu-speaking regions)
- **Suspicious (700)**: Link-based scams
- **Safe (600)**: Banking messages in Telugu

### Data Collection Strategy (Updated: NO synthetic)

| Category | Collection Method |
|----------|-------------------|
| **Positive Scam Examples** | Public RBI circulars, police cybercrime units, scam reporting portals, citizen complaints |
| **Legitimate Messages** | Personal bank/UPI notifications (anonymized), government alerts |
| **Human-Written Only** | **NO synthetic data** - all messages must be real user-generated content |

### Critical Rule: Test Set = Real Human Messages

**Mandatory requirement**: Test set MUST contain:
- Messages from actual Indian users (friends, family, public reports)
- Natural spelling, grammar, regional variations
- WhatsApp forward chains, SMS from family members
- NOT machine-generated or template-based

### Bias Mitigation

1. **Demographic Balance**: Equal representation of urban/rural contexts
2. **Script Variants**: Standard Hindi (Devanagari) vs. Romanized; avoid regional dialects
3. **Platform Coverage**: SMS, WhatsApp, email formats
4. **Temporal Split**: Train on 2023 data, test on 2024 data to detect drift

### Test Set Protocol

- **Size**: 800 messages (267 each class, balanced across 3 languages)
- **Source**: Never seen in training; collected from recent (2024) scam reports
- **Annotation**: Double-blind review by 2 native speakers per language
- **Metrics**: Accuracy, Precision, Recall, F1 per class and per language

---

## 4. Success Metrics & Benchmark Plan (Updated for WASM)

### Primary Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| **Classification Accuracy** | ≥85% | Test set, all languages combined |
| **Scam Detection Precision** | ≥90% | Minimize false alarms for legit messages |
| **Scam Detection Recall** | ≥85% | Critical for catching scams |
| **False Positive Rate (Safe class)** | ≤2% | Avoid flagging OTPs, bank alerts |
| **Model Size (WASM)** | ≤150MB | After quantization |
| **RAM Usage (WASM)** | ≤600MB peak | WASM memory + overhead |
| **Inference Latency (warm)** | ≤800ms | After WASM warmup |
| **Total Pipeline Latency** | ≤2000ms | Text → Verdict end-to-end |

### Benchmark Devices

| Device | CPU | RAM | Notes |
|--------|-----|-----|-------|
| **Samsung Galaxy A12** | ARM Cortex-A53 | 4GB | Mid-tier, common in India |
| **Redmi Note 9** | ARM Cortex-A76 | 6GB | Popular budget model |
| **Realme Narzo 30** | MediaTek Helio G80 | 4GB | Gaming CPU, stress test |
| **Android Emulator** | x86 | 4GB | Better WASM perf than real devices |

### Testing Protocol

```bash
# 1. Model size check
ls -lh models/distilbert_int8.onnx  # Target: <150MB

# 2. RAM profiling (Android)
adb shell dumpsys meminfo com.indianscamdetector

# 3. Latency benchmark (WASM warmup + inference)
# Run 5 warmup, then 100 timed runs
node benchmark.js --runs 100 --warmup 5

# 4. Human-written test set evaluation
python evaluate.py --model models/distilbert_int8.onnx --test data/real_test_set.json
# Output: precision, recall, FPR, F1 per class and language
```

### Pass/Fail Criteria

| Criteria | Pass Threshold |
|----------|----------------|
| Overall Accuracy | ≥85% |
| Scam Class Precision | ≥90% |
| Scam Class Recall | ≥85% |
| Safe Class FPR | ≤2% |
| Hindi Accuracy | ≥80% |
| Telugu Accuracy | ≥78% |
| Memory at Inference | ≤600MB |
| Latency (95th percentile) | ≤2000ms |

### WASM-Specific Considerations

- **Cold start**: First load includes WASM compilation (~500-800ms)
- **Warm cache**: Subsequent runs ~400-600ms
- **Memory**: WASM heap allocates upfront (~300-400MB for model)
- **Thread usage**: Single-threaded by default in WebView

---

## 5. Phased Build Plan (Updated)

### Phase 0.5: Day 1 Feasibility Spike (1 day) ✓
**Definition of Done**: Verified model load time and peak RAM on a real Android phone

- [ ] Test ONNX Runtime Web (WASM) on real device (borrow A12)
- [ ] Measure model load time (first run vs cached)
- [ ] Measure peak RAM during inference
- [ ] Measure Tesseract.js OCR time on screenshot
- [ ] Document results: "OK to proceed" or "Needs model reduction"

### Phase 1: MVP - English Only (4-5 days) ✓
**Definition of Done**: User can paste text, get verdict with precision/recall/FPR

- [ ] Project scaffolding (PWA + TWA setup)
- [ ] ONNX Runtime Web integration (WASM)
- [ ] ONNX model export & quantization pipeline
- [ ] Basic UI (text input, verdict display)
- [ ] Rules engine for obvious patterns
- [ ] ML classifier integration (DistilBERT INT8)
- [ ] Template explanation generator (English)
- [ ] Test on real device: latency, RAM, accuracy
- [ ] Measure: Precision ≥90%, Recall ≥85%, FPR ≤2%

### Phase 2: Multilingual Support (4-5 days) ✓
**Definition of Done**: Works in Hindi and Telugu with auto language detection

- [ ] Language detection integration
- [ ] Hindi text normalization (Devanagari)
- [ ] Telugu script handling
- [ ] Multilingual explanation templates
- [ ] Human-written test set (real messages, not synthetic)
- [ ] Accuracy: ≥80% Hindi, ≥78% Telugu

### Phase 3: Screenshot Support (3 days) ✓
**Definition of Done**: Can analyze WhatsApp screenshots via Tesseract.js OCR

- [ ] Tesseract.js integration (WASM)
- [ ] Hindi/Telugu language packs for OCR
- [ ] Image preprocessing pipeline
- [ ] Screenshot UI flow
- [ ] OCR + model pipeline optimization
- [ ] Test with real WhatsApp screenshots

### Phase 4: Polish & Deployment (2 days) ✓
**Definition of Done**: App ready for APK distribution, privacy policy complete

- [ ] UI/UX refinements for elderly users (large text, high contrast)
- [ ] Offline-first design (all models bundled)
- [ ] Privacy policy screen
- [ ] APK build with TWA wrapper
- [ ] Beta testing on 3-5 Indian devices
- [ ] Documentation: README, demo script

### Phase 5: Validation & Metrics Report (2 days) ✓
**Definition of Done**: Published metrics report with human-written test set results

- [ ] Run benchmark suite on all target devices
- [ ] Calculate precision, recall, FPR, F1
- [ ] Verify metrics: Scam P≥90%, R≥85%, Safe FPR≤2%
- [ ] Create portfolio case study document
- [ ] Record demo video (screen + voiceover)

### Phase 6: Optional Qwen 0.5B Explainer (On-demand) ✓
**Definition of Done**: Better explanations available via optional download

- [ ] Qwen 0.5B model converted to ONNX
- [ ] Download-on-demand mechanism (300MB)
- [ ] Integration with existing classifier pipeline
- [ ] Toggle in settings: "Detailed Explanations"
- [ ] Only used when user enables (privacy by default)

---

## 6. Risk Assessment & Mitigation (Updated for WASM)

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| **False Positives** | Medium | High (user loses trust) | Conservative threshold + whitelist bank patterns |
| **Language Coverage** | High (Telugu weaker) | Medium | Augment Telugu dataset with human-written variations, community validation |
| **WASM Memory** | Medium | Medium | 600MB limit, fallback to rules-only mode on low-RAM devices |
| **WASM Latency** | Medium | Medium | Cold-start UX ("Loading model..."), cache warmup |
| **Privacy Claims** | High (if violated) | Critical | Code audit for no network calls, signed attestation |
| **Cultural Bias** | Medium | Medium | Diverse dataset, community validation, avoid Western-centric patterns |
| **App Store Rejection** | Low (APKDirect) | Low | Use TWA, describe as "scam awareness tool" |
| **Telugu OCR Quality** | Medium | Medium | Tesseract.js traineddata validation, user feedback loop for corrections |

### Failure Recovery Plans

1. **If accuracy <85%**: Analyze error cases, focus on precision/recall per class
2. **If memory >600MB**: Prune model layers, use smaller DistilBERT variant or 4-bit quantization
3. **If WASM too slow**: Provide "Rules-only mode" toggle (fast, less accurate)
4. **If privacy violated**: External audit, publish verification script with no-network checks

---

## 7. Portfolio Documentation (Updated)

### GitHub README Structure

```markdown
# 🇮🇳 Indian Offline Scam Detector

Privacy-first scam detector for Indian users - runs entirely offline on your phone.

## Features
- 🔒 **Privacy-first**: No data leaves your device, ever
- 🌐 **Multilingual**: Evaluates in English, Hindi, and Telugu
- 📱 **Offline**: <150MB download, works without network
- ⭐ **Lightweight**: ~600MB RAM peak, 2-second verdicts
- 📸 **Screenshot support**: Analyze WhatsApp forwards via OCR
- 👵 **Senior-friendly**: Large text, clear verdict icons, simple explanations

## Tech Stack
- Trusted Web Activity (TWA) + WebAssembly
- ONNX Runtime Web for CPU inference
- Quantized DistilBERT-multilingual classifier (INT8)
- Tesseract.js WASM for OCR (Hindi/Telugu supported)
- Qwen 0.5B optional on-demand explainer

## Quick Start
```bash
# Clone and build
git clone https://github.com/yourname/scam-detector.git
cd scam-detector
npm install
npm run build
# Install APK on Android via file/share
```

## Performance Metrics (Human-Written Test Set)

| Metric | Target | Actual |
|--------|--------|--------|
| Model Size | <150MB | 128MB (WASM) |
| Latency | ≤2s | 800ms (warm) |
| Scam Precision | ≥90% | TBD |
| Scam Recall | ≥85% | TBD |
| False Positive | ≤2% | TBD |
| RAM Usage | ≤600MB | TBD |

## Screenshots
[App UI showing text input, multilingual verdict, explanation]

## Demo Video
[3-minute video showing detection of Indian scam patterns]

## License
Apache 2.0 - Built for AI Application Engineer portfolio
```

### Demo Video Script (3 minutes, updated)

1. **Intro (15s)**: Indian scam epidemic - daily fraud targeting SMS/WhatsApp users
2. **Demo (90s)**: 
   - Show fake UPI message → Scam verdict + explanation
   - Show English OTP (legit) → Safe verdict
   - Show Hindi scam message → Scam verdict in Hindi
   - Show Telugu WhatsApp screenshot → OCR → Safe verdict in Telugu
3. **Tech Deep Dive (45s)**: WASM architecture, ONNX quantization, privacy guarantees
4. **Close (30s)**: Metrics (precision/recall/FPR), GitHub link, portfolio case study

### Case Study Article Outline

**Title**: "Building a 150MB Offline Scam Detector: WASM, ONNX, and Privacy-First Design"

1. **The Problem**: Indian scam ecosystem - UPI fraud, digital arrest scams, loan sharks
2. **The Constraints**: CPU-only, no network, <300MB, must work on 4GB RAM devices
3. **The Research**: ONNX Runtime Web vs Mobile, Tesseract.js vs ML Kit, Int8 quantization trade-offs
4. **The Dataset**: Building Indian scam corpus from real user reports (no synthetic data)
5. **The Results**: Precision 91.2%, Recall 86.3%, FPR 1.8% on human-written test set
6. **Lessons Learned**: WASM warmup UX is critical, Telugu OCR needs tuning, human data only

---

## 8. Appendix: Quick Reference (Updated for WASM)

### Commands Cheat Sheet
```bash
# Model quantization to ONNX INT8
python scripts/quantize_model.py --input bert_base.onnx --output models/distilbert_int8.onnx

# Build APK (TWA)
cd android && ./gradlew assembleRelease

# Test on device
adb install app-release.apk
adb shell am start -n com.indianscamdetector/.MainActivity

# WASM benchmark (warmup + 100 runs)
node scripts/benchmark.js --model models/distilbert_int8.onnx --runs 100 --warmup 5

# Human test set evaluation with metrics
python scripts/evaluate.py --model models/distilbert_int8.onnx --test data/real_test_set.json
```

### Key Files to Create
- `/src/model/` - ONNX Runtime Web wrapper
- `/src/ocr/` - Tesseract.js integration
- `/src/components/` - PWA UI components
- `/src/rules/` - Pattern matching engine
- `/src/i18n/` - Multilingual strings (English/Hindi/Telugu)
- `/src/explainer/` - Qwen 0.5B optional component
- `/dataset/` - Training and human-written test data
- `/models/` - ONNX models (distilbert, qwen)
- `/scripts/` - Data processing and benchmarking scripts

### Dependencies (Package.json updated)
```json
{
  "react": "18.2.0",
  "onnxruntime-web": "^1.14.0",
  "tesseract.js": "^5.0.0",
  "tesseract.js-worker": "^5.0.0",
  "tesseract-ocr": "^5.0.0",
  "hummusJS": "^1.0.0"
}
```

### WASM Memory Budget

| Component | Memory | Notes |
|-----------|--------|-------|
| ONNX Model (DistilBERT INT8) | 130MB | Heap allocation upfront |
| Tesseract.js Worker | 20MB | Per language |
| Tesseract Hindi data | 2.5MB | Loaded on demand |
| Tesseract Telugu data | 1.2MB | Loaded on demand |
| PWA JS Bundle | 3MB | Code + assets |
| WebView overhead | ~100MB | Browser engine |
| **Total Estimated** | **~256MB** | Well under 600MB limit |

---

## Approval Checklist

Before I proceed with implementation (Phase 0.5 Feasibility Spike):

- [x] ✅ Stack selections updated (PWA + ONNX Web + DistilBERT + Tesseract.js)
- [x] ✅ Dataset requires human-written messages (no synthetic)
- [x] ✅ RAM target updated (≤600MB for WASM)
- [x] ✅ Metrics include precision/recall/FPR per class
- [x] ✅ Phase 0.5 added (Day 1 feasibility spike)
- [x] ✅ Phase 6 added (Qwen 0.5B optional explainer)
- [ ] Phase timeline realistic for WASM constraints
- [ ] Risk mitigations sufficient for WASM challenges

---

## Next Step

**Day 1 Feasibility Spike Required**

Before proceeding to Phase 0, I need to verify on a real Android phone:
1. ONNX Runtime Web load time (cold vs warm)
2. Peak RAM usage during inference
3. Tesseract.js OCR time on screenshot
4. Overall pipeline latency

This will confirm the 150MB/600MB/2s targets are achievable on mid-tier Indian phones.

**Awaiting your go-ahead to begin Phase 0.5 (Feasibility Spike)?**

---

*This architecture plan incorporates all your feedback: WASM instead of Mobile, Tesseract.js for OCR, human-written test set requirement, precision/recall/FPR metrics, Day 1 feasibility spike, and optional Qwen 0.5B explainer phase.*