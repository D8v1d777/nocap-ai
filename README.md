# 🇮🇳 Indian Offline Scam Detector

Privacy-first scam detector for Indian users — runs entirely offline on your Android phone.

[![Android](https://img.shields.io/badge/Android-APK-3DDC84?logo=android&logoColor=white)](https://github.com/D8v1d777/nocap-ai/releases) [![Latest source](https://img.shields.io/github/last-commit/D8v1d777/nocap-ai/main)](https://github.com/D8v1d777/nocap-ai/tree/main)

> **Android-first:** NoCap AI is designed to run privately on Android devices, with no cloud upload required for message analysis.

## 🎯 Problem

Every day, millions of Indian smartphone users receive scam SMS messages, WhatsApp forwards, and phishing attempts. These scams cost victims billions in rupees annually:

- **UPI transfer frauds** ("Your account has been credited...")
- **Digital arrest scams** (fake IT/CBI calls via WhatsApp)
- **Fake KYC messages** from banks
- **Loan shark threats** and job scams
- **Phishing link attacks** disguised as OTPs

Users need a way to verify messages **before** acting on them - without trusting any cloud service with their private data.

## ✨ Features

- 🔒 **Privacy-first**: No data leaves your device, ever
- 🌐 **Multilingual**: Evaluates in English, Hindi, and Telugu
- 📱 **Offline**: <150MB download, works without network
- ⭐ **Lightweight**: ~600MB RAM peak, 2-second verdicts
- 📸 **Screenshot support**: Analyze WhatsApp forwards via OCR
- 👵 **Senior-friendly**: Large text, clear verdict icons, simple explanations
- 💬 **Optional AI explanations**: On-demand Qwen 0.5B for detailed reasoning

## 🛠️ Tech Stack

| Component | Choice | Rationale |
|-----------|--------|-----------|
| **App Framework** | TWA + WebAssembly | Trusted Web Activity, no native dependencies |
| **ML Engine** | ONNX Runtime Web | WASM-based, runs in WebView CPU |
| **Classifier** | DistilBERT-multilingual (INT8) | 128MB quantized, 3-language support |
| **OCR** | Tesseract.js (WASM) | Full offline stack, Hindi/Telugu Unicode support |
| **Languages** | English + Hindi (Devanagari) + Telugu | All scripts validated for OCR |
| **Deployment** | APK via TWA | No Play Store needed, privacy-compliant |

## 📊 Performance (Human-Written Test Set)

| Metric | Target | Measurement |
|--------|--------|-------------|
| Model Size | <150MB | ONNX INT8 quantized |
| RAM Usage | ≤600MB | WASM heap + WebView |
| Latency | ≤2s | Text → Verdict end-to-end |
| Scam Precision | ≥90% | Minimize false alarms |
| Scam Recall | ≥85% | Catch real scams |
| False Positive | ≤2% | Avoid legit OTPs/alerts |
| Accuracy | ≥85% | All languages combined |

## 🚀 Quick Start

### For Users (Android APK)
1. Download the latest APK from the [GitHub Releases](https://github.com/D8v1d777/nocap-ai/releases) page.
2. If installing outside Google Play, enable **Install unknown apps** in Settings → Security.
3. Tap the downloaded APK and install it.
4. Open NoCap AI, then paste or share a message for an offline verdict.

For the latest source instead of an APK, download the [main-branch ZIP](https://github.com/D8v1d777/nocap-ai/archive/refs/heads/main.zip).

### For Developers
```bash
# Clone and install dependencies
git clone https://github.com/D8v1d777/nocap-ai.git
cd nocap-ai
npm install

# Build for web (PWA)
npm run build

# Build Android APK (TWA)
cd android && ./gradlew assembleRelease

# Run tests
npm test

# Evaluate on test set
npm run data:test
```

### Development Setup
```bash
# Install Android Studio & set up emulator
# OR use: npx react-native run-android

# Set environment variables
export ANDROID_HOME=/path/to/android/sdk
```

## ✨ Gojo Domain Expansion

A little developer flair for the offline-first experience:

![Gojo Domain Expansion](./docs/assets/gojo-domain-expansion.gif)

![Gojo Hollow Purple](./docs/assets/gojo-hollow-purple.gif)

_GIF media is included for README decoration and remains separate from the app runtime._

## 📱 How It Works

1. **Share or paste** a message (SMS, WhatsApp, etc.)
2. **OCR** (if screenshot) → Tesseract.js extracts text
3. **Rules engine** checks for obvious scams first
4. **ML classifier** predicts scam/suspicious/safe
5. **Explanation** explains why in your language

```
Message: "Urgent! Your Aadhaar needs re-verification. Click: bit.ly/secure"
Verdict: 🔴 Scam
Reason: "Fake government link detected (bit.ly). Banks never ask for Aadhaar via short URLs."
```

## 🏗️ Project Structure

```
indian-scam-detector/
├── src/
│   ├── components/     # PWA UI components
│   ├── model/          # ONNX Runtime Web wrapper
│   ├── ocr/            # Tesseract.js integration
│   ├── rules/          # Pattern matching engine
│   ├── i18n/           # Multilingual strings
│   ├── utils/          # Helper functions
│   └── explainer/      # Qwen 0.5B optional component
├── android/            # Native Android code (TWA)
├── dataset/            # Training data
├── models/             # ONNX model files
├── scripts/            # Data processing, benchmarking
├── docs/               # Metrics, research
└── tests/              # Unit & integration tests
```

## 📚 Documentation

- [ARCHITECTURE_PLAN.md](./ARCHITECTURE_PLAN.md) - Full technical design (updated)
- [MILESTONES.md](./MILESTONES.md) - Implementation roadmap
- [RESEARCH.md](./RESEARCH.md) - Dataset and model research

## 🎬 Demo Video

[Watch the 3-minute demo](https://github.com/D8v1d777/nocap-ai#readme) showing:
- Detecting a fake UPI SMS
- Analyzing a scam WhatsApp screenshot
- Results in English, Hindi, and Telugu
- Optional Qwen 0.5B detailed explanation

## 🔐 Privacy Policy

**We guarantee**: No data leaves your device. Ever.

- ✅ All processing happens on-device
- ✅ No analytics, no crash reports, no telemetry
- ✅ No account creation required
- ✅ Model runs entirely on CPU

[View full privacy policy](./PRIVACY_POLICY.md)

## 📈 Benchmarks & Results

Tested on:
- Samsung Galaxy A12 (Android 11, 4GB RAM)
- Redmi Note 9 (Android 12, 6GB RAM)
- Realme Narzo 30 (Android 11, MediaTek Helio G80)

## 🤝 Contributing

This is a portfolio project. Feel free to:
- Open issues for bugs or suggestions
- Submit PR for bug fixes or improvements to README

## 📜 License

Apache 2.0 - This project is for educational/portfolio purposes.

## 🙏 Acknowledgments

- Dataset: RBI cyber security reports, user-contributed scam messages
- Model: Hugging Face DistilBERT, ONNX Runtime
- OCR: Tesseract.js, Tesseract-OCR traineddata
- WASM: WebAssembly community

---

**Ready for AI Application Engineer roles** - Built with Claude Code, optimized for CPU inference, privacy-focused design.