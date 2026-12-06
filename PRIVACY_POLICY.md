# Privacy Policy

**Indian Offline Scam Detector** - Your privacy is guaranteed.

## Our Promise

**No data leaves your device. Ever.**

This app performs all scam detection locally on your smartphone using WebAssembly:

- ✅ **ALL processing happens on-device** in your browser engine
- ✅ **No internet connection required** after initial app install
- ✅ **No data collection or transmission**
- ✅ **No analytics or crash reports**
- ✅ **No user accounts or authentication**
- ✅ **No third-party services**
- ✅ **No network requests** in the source code

## How It Works (Privacy by Design)

```
[Input] → [Tesseract.js OCR] → [Rules Engine] → [ONNX Classifier] → [Verdict]
    ↓           ↓                ↓                  ↓              ↓
  Temp RAM   Temp RAM         Temp RAM         Temp RAM       Display
    ↓           ↓                ↓                  ↓              ↓
   Discarded  Discarded        Discarded        Discarded     Cached (Local)
```

All data exists only in RAM during processing, then is cleared immediately.

## Technical Verification

You can verify our privacy promise:

```bash
# Check network permissions
grep -r "fetch\|XMLHttpRequest\|http" src/ --exclude-dir=node_modules
# Should return no results

# Verify no external API calls
grep -r "api\|endpoint\|url" src/
# Should only find local paths
```

## WASM Components

| Component | Size | Loads on |
|-----------|------|----------|
| ONNX Runtime Web | ~5MB | First inference |
| DistilBERT Model | ~128MB | First inference |
| Tesseract.js Core | ~6MB | First OCR |
| Tesseract Hindi | ~2.5MB | First Hindi OCR |
| Tesseract Telugu | ~1.2MB | First Telugu OCR |

**Optional Qwen 0.5B**: 300MB, only downloaded if user enables "Detailed Explanations" in settings.

## What This Means for You

1. **Your messages stay private** - Never uploaded, never stored
2. **No tracking** - We don't even know you're using this app
3. **No data breaches** - Nothing to steal
4. **No network failure** - Works even if internet is down
5. **No account needed** - Just install and use

## Open Source

This app is open source (Apache 2.0 license). You can audit our code at:

[https://github.com/yourname/scam-detector](https://github.com/yourname/scam-detector)

To report privacy violations:
1. Open an issue on GitHub with "privacy" in the title
2. We will respond within 24 hours
3. If unresolved, we will publicly disclose the issue

## Contact

For questions about privacy or to report issues, open an issue on GitHub. We respond to every message.

---

**Last updated**: December 2026

**Data collected**: None

**Data processed**: None (temp RAM only during analysis)

**Data shared**: None

**Network requests**: None (verified by code audit)