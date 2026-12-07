# Dataset ingestion pipeline

This pipeline starts with the UCI SMS Spam Collection because its published archive format and attribution are explicit in the source register. Other registered sources remain blocked until their exact files, schema, provenance and current licence are reviewed.

## Run

From the repository root:

```bash
python -m unittest discover -s tests -p 'test_data_pipeline.py' -v
python scripts/data/download_datasets.py --source uci_sms_spam_collection --accept-license
python scripts/data/prepare_dataset.py --source uci_sms_spam_collection
```

The first command downloads the official UCI archive over HTTPS and writes it only to `.training-data/raw/`. The second creates normalized JSONL and a summary under `.training-data/processed/`. Neither directory is committed to Git.

## Data contract

Each normalized row contains `text`, `label`, `language`, `channel`, `source_id`, `source_label`, `origin`, `group_id` and `split`.

The UCI source labels map to `safe` and `spam`. **Spam is not automatically phishing or scam.** This dataset is a baseline for benign-vs-unsolicited-spam discrimination, not sufficient evidence for a scam detector.

Splits are deterministic and exact normalized duplicates share a split. This is an initial leakage guard; before model training, implement near-duplicate and campaign/template grouping and inspect split distributions. Never tune against the test split.

## Current limitations

- No data is bundled in this repository.
- Only the UCI source has an automated downloader/parser.
- Mendeley and Hugging Face candidates are intentionally blocked pending source-file, provenance and schema review.
- Language is marked `unknown`; do not infer language from the dataset name.
- This pipeline does not train a model and does not establish detection quality.
- Downloaded data must be reviewed for personal information and sensitive content before model use or redistribution.

## Provenance

A per-download manifest records the source URL, landing page, DOI, declared licence, attribution, UTC retrieval time, byte counts and SHA-256 hashes. A checksum generated after download records what was received; it is not a publisher-signed authenticity guarantee.
