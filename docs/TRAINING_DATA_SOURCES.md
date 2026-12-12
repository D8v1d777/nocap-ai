# Nocap AI — Training Data Source Register

**Purpose:** Give Claude Code and maintainers a reproducible, licence-aware starting point for building the real scam-message classifier. This is a source register and training specification, not a claim that any model has been trained.

**Status:** Research shortlist; source terms checked 2026-12-07. Re-check the original source page and licence before every new download or redistribution.

## 1. Approved starting sources

| Source | Content and labels | Licence / access | Recommended use |
|---|---|---|---|
| [Mishra & Soni — SMS Phishing Dataset (Mendeley, DOI 10.17632/f45bkkt8pr.1)](https://data.mendeley.com/datasets/f45bkkt8pr/1) | 5,971 SMS: 4,844 ham, 489 spam, 638 smishing. Includes raw text and URL/email/phone indicators. | CC BY 4.0 on the original record. Attribute authors and cite DOI. | **Primary SMS source.** Preserve original 3 labels; do not silently collapse spam and smishing. |
| [UCI SMS Spam Collection (DOI 10.24432/C5CC84)](https://archive.ics.uci.edu/dataset/228/sms+spam+collection) | 5,574 SMS labelled ham/spam. | CC BY 4.0 as identified by UCI. Attribute Almeida & Hidalgo and cite UCI DOI. | **Primary baseline source.** Useful for benign-vs-unsolicited-spam coverage; spam is not automatically phishing. |
| [Scam Shield SMS — Hugging Face](https://huggingface.co/datasets/rasheq/scam-shield-sms) | English SMS, chat and email; labels safe, spam, scam; source/channel/origin metadata and pre-defined splits. Dataset card reports real, translated and written samples. | Dataset card declares CC BY 4.0. Its component sources have their own terms; retain the card and inspect source-level attribution before using or redistributing any derived rows. | **Secondary candidate.** Use only after auditing source-level rights, generated-vs-real provenance and split lineage. Do not treat generated text as real-world evidence. |
| [ScamShield multilingual corpus](https://huggingface.co/datasets/sidzzz07/scamshield-dataset) | Dataset card reports 85,680+ English, Hindi and romanized Hinglish samples for smishing/social engineering. | Dataset card declares MIT. Inspect its full card, data provenance and annotation methodology before use. | **Candidate for Hindi/Hinglish coverage**, not a substitute for independently collected real-world evaluation. |


## 1A. Higher-value sources found in the expanded search

### Scam Shield SMS v2.0 — priority candidate

[Dataset card and files](https://huggingface.co/datasets/rasheq/scam-shield-sms)

- The current card identifies 48,382 rows across `train.csv`, `val.csv`, and `test.csv` (15.1 MB total), with `safe`, `spam`, and `scam` labels.
- Fields include text, family, channel, origin, and source. Channels include SMS, chat and email.
- The publisher reports 44,130 training rows and real-message-only validation/test splits (2,126 rows each), with duplicate/template grouping across splits.
- The card declares CC BY 4.0 for the dataset, but explicitly says each component retains its own source licence. Sources include CC BY 4.0, MIT, and Enron-Spam described only as a public research corpus.
- **Ingestion rule:** exclude every row whose `source` is `enron` until its redistribution/training rights are independently established. Preserve the supplied split and `origin`; keep written/synthetic-style samples out of evaluation. Validate the source column against the card and retain source-level attribution.
- The card notes limitations: English-only corpus, no real chat messages, mostly older personal-chat safe SMS in evaluation, and some ambiguous public user reports.

This is currently the strongest candidate for a real labelled safe/spam/scam baseline, subject to filtering and source-level licence checks. It is not an India-specific or Hindi/Telugu real-world evaluation corpus.

### Indian Scam SMS (synthetic, audited)

[Dataset card](https://huggingface.co/datasets/Ridham115/indian-scam-sms-synthetic-audited)

- 1,580 rows, CC BY 4.0 declared by the dataset card; languages/styles include English, Hindi, Hinglish and Roman-script code-mixed Tamil, Telugu, Bengali and Marathi.
- Every message is synthetic. The card explicitly says not to use it to estimate real-world accuracy.
- The card reports that most rows were not individually reviewed; the author discloses AI-assisted label review and warns about template/language correlations.
- Provider terms for the third-party model outputs may impose additional restrictions even where the dataset card declares CC BY 4.0. Check those terms before use.
- **Ingestion rule:** keep as a separately tagged synthetic augmentation source, train-only; never mix it into validation/test or present it as real scam traffic.

### Additional email-only research sources

- [Phishing-Email-Detection-Dataset, Zenodo DOI 10.5281/zenodo.17314806](https://doi.org/10.5281/zenodo.17314806): CC BY 4.0 declared; merged and balanced CSV files total about 750 MB and combine nine public corpora. Audit component provenance and duplication before use; email is a separate channel.
- [Phishing validation emails dataset v3, Zenodo DOI 10.5281/zenodo.23954793](https://doi.org/10.5281/zenodo.23954793): CC BY 4.0 declared; 2,000 English email bodies, but 95% are synthetic. Its authors describe it as a held-out validation set, not a training corpus. Use only after inspecting metadata and keeping template groups intact.
- [MeAJOR corpus](https://doi.org/10.5281/zenodo.18471483): candidate CC BY 4.0 email corpus, but a public implementation audit reports a discrepancy between paper-described sources and the actual released source column. Do not ingest until reconciled.

## 2. Research-only / gated sources

| Source | What is available | Restriction / decision |
|---|---|---|
| [NCSU SMS Phishing Dataset](https://github.com/wspr-ncsu/sms-phishing) | Research release of phishing messages and campaigns, described in the IEEE S&P 2024 paper. | The repository page does not state a clear dataset redistribution licence. Do not download into the training corpus or redistribute until the authors' terms/permission are confirmed. |
| [PhishTank developer data](https://phishtank.net/developer_info.php) and [Terms of Use](https://phishtank.org/terms.php) | Community-verified phishing URL feeds; downloadable database access is described by the provider. | Provider terms distinguish Data from other Content; automated downloads require an application key and acceptable API usage. Use only the provider's permitted Data/API path, retain retrieval timestamps, and obtain a legal review before packaging or commercial redistribution. URL labels are not message-text labels. |
| [MeAJOR email corpus, Zenodo DOI 10.5281/zenodo.18471483](https://doi.org/10.5281/zenodo.18471483) | A recent CC BY 4.0 email phishing corpus is described in public dataset documentation. | Candidate only. Verify the live Zenodo record, version, exact files, source-level attribution and any discrepancy between paper and published rows before ingestion. Email data is a separate modality and should not be mixed blindly with SMS. |

## 3. Explicit exclusions until rights are clear

- **SpamAssassin Public Corpus:** useful historical ham/spam research material, but the corpus documentation does not establish a blanket redistribution licence for every sender's message. Do not bundle it or assume public download means unrestricted training rights.
- **Raw Enron email:** do not ingest by default. Email can contain personal or confidential information; require a documented privacy, provenance and rights review and use a properly licensed, appropriately anonymized derivative if approved.
- **Unattributed Kaggle/GitHub mirrors and merged mega-datasets:** do not use merely because a mirror says “open source.” Trace every component to its original publisher and licence first.
- **Synthetic/LLM-generated samples:** may be used as a separately tagged augmentation set after review, never represented as real incident reports and never allowed to dominate validation/test metrics.

## 4. Non-negotiable data engineering rules

1. Download from the original publisher or an explicitly authorised official mirror. Store source URL, DOI, version, retrieval timestamp, declared licence, attribution, SHA-256, row count and source file name in a machine-readable manifest.
2. Keep raw source files under `.training-data/raw/` (git-ignored). Keep normalized, derived files under `.training-data/processed/` (git-ignored). Never commit raw corpora, user messages, secrets, or downloaded model weights to Git.
3. Include a small, redistributable sample only when its licence clearly permits it and attribution is included. Prefer scripts that fetch data on demand.
4. Preserve original labels and source identifiers. Map labels through an explicit, version-controlled mapping table. Distinguish at least:
   - `benign`: ordinary legitimate communication;
   - `spam`: unsolicited advertising/junk, not necessarily fraud;
   - `phishing`: credential, payment or personal-data theft attempt;
   - `scam`: deceptive attempt to obtain money, access or sensitive information;
   - `uncertain`: insufficient evidence to label safely.
5. Do not equate every spam message with a scam. Do not infer maliciousness from the mere presence of a URL, phone number, urgency, or brand name.
6. Deduplicate exact and near-duplicate messages across all sources before splitting. Group by normalized template/campaign/source where possible to prevent leakage.
7. Make train/validation/test splits by message family or campaign, not random row alone. Freeze test sets; never train or tune on them.
8. Keep real, translated, synthetic and expert-annotated samples separately identifiable. Report metrics separately by origin, language, channel and source.
9. Inspect for PII, credentials, live phone numbers, live malicious URLs and accidental secrets. Redact or safely transform sensitive values without destroying useful linguistic cues. Never open malicious URLs during preprocessing.
10. Produce a data card and audit report: source inventory, licence evidence, class counts, duplicates removed, PII handling, split method, label uncertainty, known bias and SHA-256 hashes.

## 5. Required repository implementation

Claude Code should implement the following as a separate data-engineering task before model training:

- `scripts/data/download_datasets.py`: explicit allow-list of approved sources; no scraping or bypassing provider controls; resumable downloads; SHA-256 verification; clear failure when terms/URLs change.
- `scripts/data/validate_dataset.py`: schema, encoding, empty rows, label vocabulary, duplicate, PII-pattern and source-provenance checks.
- `scripts/data/prepare_dataset.py`: deterministic normalization, conservative label mapping, family-aware splitting and reproducible output.
- `dataset_sources.json`: machine-readable source metadata and licence status.
- `docs/DATA_CARD.md`: generated counts, provenance, limitations, split details and known biases.
- Unit tests with tiny synthetic fixtures; tests must not require downloading the full corpora.

Training must not begin until the data audit passes. The pipeline must fail closed for unknown licences, missing attribution, unexpected schemas, duplicate leakage, or test-set contamination.

## 6. Model and evaluation requirements

- Build a real text-classification model with a trained classification head; the current ONNX feature-extractor benchmark is not a classifier.
- Use a tokenizer that matches the exact pretrained checkpoint and save its revision and tokenizer files with model metadata.
- Start with a reproducible baseline (TF-IDF + Logistic Regression) as a sanity check, then compare a compact multilingual transformer suitable for the target Android device.
- Evaluate precision, recall, F1, PR-AUC, confusion matrix, false-positive rate and calibration. Report per-class and per-language metrics; accuracy alone is insufficient.
- Include hard benign negatives: legitimate bank alerts, OTPs, delivery updates, payment receipts, government notices and ordinary personal messages.
- Keep the final test set untouched until model selection is complete. Record model hash, dataset manifest hash, code commit, hyperparameters, random seed and evaluation output.
- Do not claim production readiness from dataset size or a successful APK build. Require independent review and physical-device performance/privacy testing.

## 7. Source references

- Mishra, S. & Soni, D. (2022). *SMS PHISHING DATASET FOR MACHINE LEARNING AND PATTERN RECOGNITION*, Mendeley Data, V1. DOI: [10.17632/f45bkkt8pr.1](https://doi.org/10.17632/f45bkkt8pr.1).
- Almeida, T. & Hidalgo, J. (2011). *SMS Spam Collection*, UCI Machine Learning Repository. DOI: [10.24432/C5CC84](https://doi.org/10.24432/C5CC84).
- PhishTank [Developer Information](https://phishtank.net/developer_info.php) and [Terms of Use](https://phishtank.org/terms.php).
- NCSU SMS Phishing research release: [wspr-ncsu/sms-phishing](https://github.com/wspr-ncsu/sms-phishing).

**Important:** This register is an engineering starting point, not legal advice or proof that every downstream use is permitted. Re-check original terms and retain evidence before each ingestion or release.
