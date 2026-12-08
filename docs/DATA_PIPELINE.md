# Dataset ingestion pipeline

This pipeline starts with the UCI SMS Spam Collection because its published archive format and attribution are explicit in the source register. Scam Shield SMS v2.0 is now approved for automated ingestion with source-level audit enforcement. Other registered sources remain blocked until their exact files, schema, provenance and current licence are reviewed.

## Run

From the repository root:

```bash
# Run tests (no network access)
python -m unittest discover -s tests -p 'test_data_pipeline.py' -v

# UCI SMS Spam Collection (ZIP archive)
python scripts/data/download_datasets.py --source uci_sms_spam_collection --accept-license
python scripts/data/prepare_dataset.py --source uci_sms_spam_collection

# Scam Shield SMS v2.0 (pinned CSV files from Hugging Face)
python scripts/data/download_datasets.py --source scam_shield_sms --accept-license
python scripts/data/prepare_dataset.py --source scam_shield_sms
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
- Leakage detection: exact-text and family/template overlap across splits rejected

## Current limitations

- No data is bundled in this repository.
- UCI and Scam Shield sources have automated downloader/parsers.
- Mendeley and other Hugging Face candidates remain blocked pending source-file, provenance and schema review.
- This pipeline does not train a model and does not establish detection quality.
- Downloaded data must be reviewed for personal information and sensitive content before model use or redistribution.
- Scam Shield is English-only; not an India-specific or multilingual real-world evaluation corpus.

## Provenance

A per-download manifest records the source URL, landing page, DOI, declared licence, attribution, UTC retrieval time, byte counts and SHA-256 hashes. A checksum generated after download records what was received; it is not a publisher-signed authenticity guarantee.

For Scam Shield: manifest includes publisher revision, full commit SHA, per-file URL/final URL/bytes/SHA-256/expected rows/split.

## Data Card

See `docs/DATA_CARD.md` for the Scam Shield SMS v2.0 ingestion data card with source-level licence audit, split semantics, normalized schema, and known limitations.
