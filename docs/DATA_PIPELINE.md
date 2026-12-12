# Dataset ingestion pipeline

This pipeline starts with the UCI SMS Spam Collection because its published archive format and attribution are explicit in the source register. Scam Shield SMS v2.0 is now approved for automated ingestion with source-level audit enforcement. Bengali SMS Smishing is approved as an independent evaluation corpus. Other registered sources remain blocked until their exact files, schema, provenance and current licence are reviewed.

## Run

From the repository root:

```bash
# Run tests (no network access)
python -m unittest discover -s tests -p 'test_*.py' -v

# UCI SMS Spam Collection (ZIP archive)
python scripts/data/download_datasets.py --source uci_sms_spam_collection --accept-license
python scripts/data/prepare_dataset.py --source uci_sms_spam_collection

# Scam Shield SMS v2.0 (pinned CSV files from Hugging Face)
python scripts/data/download_datasets.py --source scam_shield_sms --accept-license
python scripts/data/prepare_dataset.py --source scam_shield_sms

# Bengali SMS Smishing evaluation corpus (pinned parquet files from Hugging Face)
python scripts/data/download_datasets.py --source bengali_sms_smishing_eval --accept-license
python scripts/data/prepare_dataset.py --source bengali_sms_smishing_eval

# Validate data acceptance gates
python scripts/data/validate_dataset.py --source scam_shield_sms          # 7 training gates
python scripts/data/validate_dataset.py --source bengali_sms_smishing_eval --eval  # 4 evaluation gates (E1-E4)
```

The download commands fetch over HTTPS with byte limits and write only to `.training-data/raw/`. The prepare commands create normalized JSONL and summaries under `.training-data/processed/`. Neither directory is committed to Git.

## Data contract

Each normalized row contains `text`, `label`, `language`, `channel`, `source_id`, `source_label`, `source`, `origin`, `family`, `source_split`, `split`, and `group_id`.

### UCI SMS Spam Collection
- Source labels map to `safe` and `spam`
- **Spam is not automatically phishing or scam.** This dataset is a baseline for benign-vs-unsolicited-spam discrimination, not sufficient evidence for a scam detector.
- Splits: deterministic hash-based (80/10/10 train/validation/test)
- Language: `unknown`

### Scam Shield SMS v2.0
- Labels: `safe`, `spam`, `scam` (three distinct labels preserved — **do not collapse**)
- Splits: publisher-provided (`train.csv`→`train`, `val.csv`→`validation`, `test.csv`→`test`)
- Language: `en` (English-only corpus)
- Metadata preserved: `source` (component origin), `origin` (real/translated/written), `channel` (sms/chat/email), `family` (template grouping), `source_split` (original publisher split)
- Written/translated origin rows train-only
- Leakage detection: exact-text and family/template overlap across splits rejected (known publisher defect: 23 families cross splits — documented)

### Bengali SMS Smishing (Evaluation Corpus)
- Labels: `safe`, `spam`, `scam` (mapped from normal→safe, promo→spam, smish→scam)
- Splits: publisher-provided (train/validation/test)
- Languages: `bn` (Bengali), `en` (English), `bn_en` (Banglish/Code-mixed)
- Family field: language style (Banglish, Bengali, CodeMix, English)
- Evaluation gates E1-E4: family isolation from training, label balance, language coverage, split existence
- **Independent from Scam Shield** — zero exact-text overlap verified (Gate E1)

## Model Training Commands

### TF-IDF + Logistic Regression Baseline (DATA-TRAIN-01)
```bash
# Train on Scam Shield SMS train split
python scripts/training/train_tfidf_lr.py --source scam_shield_sms --max-features 10000 --ngram-max 2

# Evaluate on validation (model selection)
python scripts/training/evaluate_tfidf_lr.py --source scam_shield_sms --split validation

# Evaluate on test (RUN EXACTLY ONCE — final evaluation)
python scripts/training/evaluate_tfidf_lr.py --source scam_shield_sms --split test
```

### Multilingual DistilBERT Transformer (DATA-TRAIN-02)
```bash
# Fine-tune on combined Scam Shield + Bengali train splits (requires GPU)
python scripts/training/train_transformer.py \
  --train-data .training-data/processed/scam_shield_sms.jsonl \
  --val-data .training-data/processed/scam_shield_sms.jsonl \
  --test-data .training-data/processed/bengali_sms_smishing_eval.jsonl \
  --output-dir .training-data/models/transformer \
  --base-model distilbert-base-multilingual-cased \
  --epochs 5 --batch-size 16 --learning-rate 2e-5 --max-length 512

# Export to ONNX with dynamic axes
python scripts/export_onnx.py \
  --model-path .training-data/models/transformer \
  --output-dir .training-data/models/transformer/onnx \
  --max-length 512 --opset-version 17

# Dynamic INT8 quantization
python scripts/quantize_onnx.py \
  --model-path .training-data/models/transformer/onnx/model.onnx \
  --output-dir .training-data/models/transformer/onnx \
  --test-data .training-data/processed/bengali_sms_smishing_eval.jsonl \
  --calibration-data .training-data/processed/scam_shield_sms.jsonl \
  --max-length 512 --weight-type QInt8 --skip-static

# Final evaluation on Bengali test split (RUN EXACTLY ONCE)
python scripts/training/evaluate_transformer.py \
  --model-path .training-data/models/transformer/onnx/model_dynamic_int8.onnx \
  --test-data .training-data/processed/bengali_sms_smishing_eval.jsonl \
  --output-dir .training-data/models/transformer/onnx \
  --max-length 512 --split test
```

## Flutter App Integration (Phase 3)

### Build and Run
```bash
# Get dependencies
flutter pub get

# Run on connected device/emulator
flutter run

# Build debug APK
flutter build apk --debug

# Build release APK
flutter build apk --release
```

### Model Asset Placement
After Phase 2 transformer training completes, place these files in `assets/`:
- `assets/models/model.onnx` — Quantized INT8 ONNX model
- `assets/tokenizer/vocab.json` — DistilBERT vocabulary
- `assets/tokenizer/merges.txt` — BPE merge rules

### App Architecture
- `lib/main.dart` — Home page with text input, share sheet, screenshot OCR entry points
- `lib/tokenizer.dart` — BPE tokenizer (loads vocab.json + merges.txt from assets)
- `lib/classifier_service.dart` — ONNX Runtime session management + inference
- `lib/calibration.dart` — Temperature scaling / isotonic regression from validation ECE
- `lib/input_pipeline.dart` — Paste, share intent, OCR with language detection
- `lib/verdict_page.dart` — Scam/Suspicious/Safe verdict with explanations
- `lib/explanations.dart` — Multilingual templates + SignalDetector (12 patterns)
- `lib/privacy.dart` — Offline enforcement, PII sanitization, secure logging

### Android Permissions (in android/app/src/main/AndroidManifest.xml)
```xml
<!-- Required for share sheet and screenshot OCR -->
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.MEDIA_PROJECTION" />

<!-- NO INTERNET PERMISSION — privacy by design -->
```

### Share Sheet Integration
Add to `android/app/src/main/AndroidManifest.xml` in `<activity>`:
```xml
<intent-filter>
    <action android:name="android.intent.action.SEND" />
    <category android:name="android.intent.category.DEFAULT" />
    <data android:mimeType="text/plain" />
</intent-filter>
```
Then handle in `MainActivity.kt` via `MethodChannel('nocap_ai/input')`.

### OCR Implementation (ML Kit)
Add to `android/app/build.gradle.kts`:
```kotlin
dependencies {
    implementation("com.google.mlkit:text-recognition:16.0.0")
    implementation("com.google.mlkit:text-recognition-devanagari:16.0.0")
    implementation("com.google.mlkit:text-recognition-telugu:16.0.0")
}
```
Implement `MethodChannel('nocap_ai/ocr')` in `MainActivity.kt` for `extractText`.

## Current limitations

- No data is bundled in this repository.
- UCI, Scam Shield, and Bengali SMS Smishing sources have automated downloader/parsers.
- Mendeley and other Hugging Face candidates remain blocked pending source-file, provenance and schema review.
- This pipeline does not train a model and does not establish detection quality.
- Downloaded data must be reviewed for personal information and sensitive content before model use or redistribution.
- Scam Shield is English-only; not an India-specific or multilingual real-world evaluation corpus.
- Bengali SMS Smishing provides independent evaluation but is Bengali-focused; no Hindi/Telugu real-world data yet.

## Provenance

A per-download manifest records the source URL, landing page, DOI, declared licence, attribution, UTC retrieval time, byte counts and SHA-256 hashes. A checksum generated after download records what was received; it is not a publisher-signed authenticity guarantee.

For Scam Shield: manifest includes publisher revision, full commit SHA, per-file URL/final URL/bytes/SHA-256/expected rows/split.
For Bengali SMS Smishing: manifest includes pinned revision, full commit SHA, per-file SHA-256, row counts per split.

## Data Cards

- `docs/DATA_CARD.md` — Scam Shield SMS v2.0 ingestion data card with source-level licence audit, split semantics, normalized schema, and known limitations (including family leakage).
- `docs/MODEL_CARD_TFIDF_LR.md` — TF-IDF baseline model card with metrics and leakage caveats.
- `docs/MODEL_CARD_TRANSFORMER.md` — Transformer model card (template; to be completed after training).
