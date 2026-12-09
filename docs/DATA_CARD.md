# Nocap AI — Data Card: Scam Shield SMS v2.0 (Ingested)

**Generated:** 2026-12-08  
**Pipeline version:** `fix/benchmark-integrity-disclosure`  
**Source dataset:** [rasheq/scam-shield-sms](https://huggingface.co/datasets/rasheq/scam-shield-sms)  
**Pinned revision:** `596ea9a` → full commit `596ea9aab799041e8629e77b22e43909c008bc36` (2026-12-01T04:14:34Z)  
**Ingestion status:** Source-level audit complete; automated ingestion enabled with allow-list enforcement.

---

## 1. Dataset Overview

| Field | Value |
|---|---|
| **Source ID** | `scam_shield_sms` |
| **Publisher** | Hugging Face dataset publisher (rasheq) |
| **Landing page** | https://huggingface.co/datasets/rasheq/scam-shield-sms |
| **Total rows (publisher)** | 48,382 |
| **Total size (publisher)** | ~22.5 MB |
| **Language** | English only |
| **Channels** | SMS, chat, email |
| **Labels** | `safe`, `spam`, `scam` (three distinct labels) |
| **Origins** | `real`, `translated`, `written` |
| **Families** | 128 unique template groupings |

---

## 2. Source-Level Licence Audit

| Source | Publisher Split Rows (train/val/test) | Channel | Licence | Status |
|---|---|---|---|---|
| `imc2025` | 9,331 / 737 / 738 | SMS | CC BY 4.0 | **ALLOWED** |
| `imc2025_translated` | 5,228 / 0 / 0 | SMS | CC BY 4.0 | **ALLOWED** (train only) |
| `mishra_soni` | 5,092 / 431 / 431 | SMS | CC BY 4.0 | **ALLOWED** |
| `ncsu` | 1,150 / 92 / 92 | SMS | MIT | **ALLOWED** |
| `nazario` | 1,894 / 150 / 150 | email | CC BY 4.0 | **ALLOWED** |
| `enron` | 3,788 / 716 / 715 | email | public research corpus | **EXCLUDED** |
| `written` | 13,046 / 0 / 0 | SMS, chat, email | CC BY 4.0 | **ALLOWED** (train only) |
| `synthetic_v2` | 3,941 / 0 / 0 | SMS, chat | CC BY 4.0 (project-generated) | **ALLOWED** (train only) |
| `synthetic_safe` | 4,912 / 0 / 0 | SMS | CC BY 4.0 (project-generated) | **ALLOWED** (train only) |

**Policy:** Unknown source values fail closed (row rejected). Only sources with explicit licence/attribution evidence are allowed.

---

## 3. Publisher Split Semantics (Verified)

| Split | Rows | Composition |
|---|---|---|
| `train` | 44,130 | 80% of real messages + ALL translated + ALL written/synthetic |
| `val` | 2,126 | Real messages only (SMS + email) |
| `test` | 2,126 | Real messages only (SMS + email) |

**Verified properties:**
- No message appears in more than one split
- **FAMILY-LEVEL LEAKAGE CONFIRMED:** 25/128 families cross publisher splits (train/val/test). Jaccard similarity between val/test and train within same family reaches 0.32–0.94. Any model evaluated on publisher splits will have significant family-level leakage.
- No real chat messages in validation/test (chat only in train via `written`)
- Safe SMS in validation/test mostly personal chats (Mishra & Soni, ~2010–2012)
- Safe emails (Enron, 2000–2002) older than phishing emails (2015–2025)
- IMC links always masked as `<URL>`

---

## 4. Ingestion Rules (Enforced in Pipeline)

1. **EXCLUDE** every row with `source == "enron"` (no clear redistribution licence)
2. **ALLOW** only sources in explicit allow-list: `imc2025`, `imc2025_translated`, `mishra_soni`, `ncsu`, `nazario`, `written`, `synthetic_v2`, `synthetic_safe`
3. Unknown source values **fail closed** (reject row with error)
4. Preserve publisher splits exactly (`val.csv` → normalized split `validation`)
5. Keep `origin == "written"` and `origin == "translated"` in train only (already enforced by publisher)
6. Preserve `safe`, `spam`, `scam` as distinct labels — **do not collapse**
7. Preserve `source`, `origin`, `channel`, `family`, `source_split` metadata
8. Detect exact-text and family/template leakage across splits; reject on collision
7. Emit deterministic `group_id` (SHA-256 of casefolded normalized text)
8. Language set to `en` (English-only corpus per dataset card)

---

## 5. Normalized Output Schema

Each row in `.training-data/processed/scam_shield_sms.jsonl`:

| Field | Type | Description |
|---|---|---|
| `text` | string | Normalized message text (BOM removed, whitespace collapsed) |
| `label` | string | One of: `safe`, `spam`, `scam` |
| `language` | string | `en` |
| `channel` | string | One of: `sms`, `chat`, `email` |
| `source_id` | string | `scam_shield_sms` |
| `source_label` | string | Original label from CSV (`safe`, `spam`, `scam`) |
| `source` | string | Component source (e.g., `imc2025`, `mishra_soni`, `ncsu`, ...) |
| `origin` | string | One of: `real`, `translated`, `written` |
| `family` | string | Template grouping identifier (128 unique values) |
| `source_split` | string | Original publisher split: `train`, `validation`, `test` |
| `split` | string | Normalized split: `train`, `validation`, `test` |
| `group_id` | string | SHA-256 hex (64 chars) of casefolded normalized text |

---

## 6. Known Limitations (from Dataset Card)

- English-only corpus; not an India-specific or Hindi/Telugu real-world evaluation corpus
- No real chat messages in validation/test
- Safe SMS in validation/test mostly personal chats (Mishra & Soni, ~2010–2012)
- Safe emails (Enron, 2000–2002) older than phishing emails (2015–2025)
- Some IMC reports are real bank/phone messages reported due to scammer involvement
- IMC links always masked as `<URL>`
- Not a substitute for independently collected real-world evaluation
- **CRITICAL: Publisher splits are NOT family-isolated.** 25/128 template families cross train/val/test boundaries. Near-duplicate Jaccard similarity (0.32–0.94) between val/test and train within same family means any model evaluated on these splits has optimistically biased generalization metrics. An independent external evaluation corpus with family-level isolation is required for defensible claims.

---

## 7. Attribution

> Agarwal, S., Papasavva, A., Suarez-Tangil, G., Vasek, M. (2025). Fishing for Smishing: Understanding SMS Phishing Infrastructure and Strategies by Mining Public User Reports. ACM IMC '25. DOI: 10.1145/3730567.3764431.
> 
> Mishra, S. & Soni, D. (2022). SMS Phishing Dataset. Mendeley Data. DOI: 10.17632/f45bkkt8pr.1.
> 
> Nahapetyan, A. et al. (2024). On SMS Phishing Tactics and Infrastructure. IEEE S&P.
> 
> Nazario, J. Phishing corpus. https://monkey.org/~jose/phishing/.
> 
> Written messages generated for this project with AI models.

---

## 8. Ingestion Commands

```bash
# 1. Download (requires explicit licence acknowledgement)
python scripts/data/download_datasets.py --source scam_shield_sms --accept-license

# 2. Parse, filter and normalize
python scripts/data/prepare_dataset.py --source scam_shield_sms

# Output:
# - .training-data/raw/scam_shield_sms/train.csv
# - .training-data/raw/scam_shield_sms/val.csv
# - .training-data/raw/scam_shield_sms/test.csv
# - .training-data/raw/scam_shield_sms/download_manifest.json
# - .training-data/processed/scam_shield_sms.jsonl
# - .training-data/processed/scam_shield_sms.summary.json
```

---

## 9. Verification

- All fixture tests pass: `python3 -m unittest tests.test_data_pipeline -v` (36 tests)
- No raw or processed data committed to Git (`.training-data/` is git-ignored)
- CI runs tests without network access or corpus downloads
- Manifest records: retrieval timestamp, per-file SHA-256, byte counts, final HTTPS URLs, publisher revision/commit SHA

---

**Important:** This data card documents the ingestion of a research dataset for building a scam classifier. The current Nocap AI app is an ONNX Runtime feasibility benchmark with a generic feature-extraction model — **not a trained scam classifier**. No model training or detection-quality evaluation has been completed.