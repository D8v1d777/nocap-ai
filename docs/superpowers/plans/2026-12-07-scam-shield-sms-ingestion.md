# Scam Shield SMS Ingestion Implementation Plan

> **For agentic workers:** Implement this plan task-by-task using the repository's test-first workflow. If the `superpowers:executing-plans` and `superpowers:test-driven-development` skills are installed in the Claude Code environment, invoke them. Steps use checkbox syntax for tracking.

**Goal:** Add a reproducible, licence-aware ingestion path for the pinned Scam Shield SMS v2.0 corpus while preserving publisher splits and excluding rows whose source-level rights are unclear.

**Architecture:** Extend the existing standard-library Python data pipeline with a pinned three-file Hugging Face downloader and a fail-closed CSV parser. Keep UCI ingestion working unchanged. Filter rows using a source-level provenance allow-list, preserve the publisher's train/validation/test assignments and origin/channel/family metadata, and emit source hashes plus an audit summary. The raw and processed corpora remain local and git-ignored.

**Tech Stack:** Python 3.11 standard library; `unittest`; GitHub Actions. Do not add dependencies for this task.

**Spec:** `docs/TRAINING_DATA_SOURCES.md`, `dataset_sources.json`, `docs/DATA_PIPELINE.md`, and `docs/WORK_TRACKER.md`.

## Global Constraints

- Work only on `fix/benchmark-integrity-disclosure`; do not modify or push `main`, merge either PR, or force-push.
- Preserve the current UCI SMS downloader/parser behavior and all existing tests.
- Scam Shield source revision is pinned to `596ea9a` pending verification that it resolves to the intended immutable commit.
- Expected files are `train.csv`, `val.csv`, and `test.csv`; the previously audited dataset card reports approximately 48,382 rows and 15.1 MB total. Verify live metadata before relying on these figures.
- Dataset card declares CC BY 4.0, but source components retain their individual terms. Exclude `source == "enron"`; allow only source values whose source-level terms and attribution are explicitly verified from the dataset card/source references. Unknown sources fail closed.
- Preserve publisher-provided split assignments. Do not randomly reshuffle this corpus.
- Keep any `origin == "written"` or otherwise confirmed synthetic/written material in training only. Do not put synthetic samples in validation or test.
- Preserve `safe`, `spam` and `scam` as distinct labels. Do not map `spam` to `scam`.
- Preserve source, origin, channel, family and original split metadata in normalized output.
- Do not commit raw/processed dataset content or model weights. Do not train or tune a classifier in this task.
- CI tests must use small local fixtures and must never download the full corpus.
- Do not expand into Flutter UI, ONNX integration, model selection, or unrelated refactoring.

## Review Focus

- A dataset card's umbrella licence must not be treated as overriding component-source licences; the row-level source allow-list must be explicit and fail closed.
- Redirects and downloads must remain HTTPS, pinned to the reviewed dataset revision, bounded by byte limits, and recorded with SHA-256 hashes.
- CSV schema drift, malformed rows, unknown label/source/origin/channel/split values and empty message text must fail clearly.
- Publisher splits and family/template groupings must not leak across train, validation and test.
- Written or synthetic-style samples must never enter evaluation splits.
- The existing UCI pipeline must remain compatible and its source-label semantics must not change.
- No full-corpus network dependency may enter unit tests or the regular CI pipeline.

---

### Task 1: Re-verify the pinned source and source-level rights

**Files:**
- Inspect: `docs/TRAINING_DATA_SOURCES.md`
- Inspect: `https://huggingface.co/datasets/rasheq/scam-shield-sms`
- Inspect: pinned repository tree and CSV headers at revision `596ea9a`
- Modify: `dataset_sources.json`
- Modify: `docs/TRAINING_DATA_SOURCES.md`
- Test: `tests/test_data_pipeline.py`

**Interfaces:**
- Produce one machine-readable source entry describing immutable revision, three file URLs, expected schema, source-level licence allow-list, excluded source values, split mapping, attribution, maximum download bytes and provenance references.
- Keep `status: manual_review_required` unless every source value that will be retained is backed by explicit source-level licence/attribution evidence. Do not mark the source approved based on the dataset card's top-level CC BY 4.0 statement alone.

- [ ] Verify the dataset card version and resolve `596ea9a` to its full commit SHA where available.
- [ ] Verify exact CSV filenames, headers, encodings, row counts, file sizes and current dataset-card text.
- [ ] Enumerate every distinct `source`, `origin`, `channel`, `label` and split value from source metadata or a controlled sample; do not guess enum values.
- [ ] Build a source-to-licence/attribution table. Explicitly exclude Enron. Do not infer that a source is licensed merely because it appears in a merged dataset.
- [ ] Verify whether `family` is populated and whether it is a stable leakage-group identifier.
- [ ] If rights or provenance remain ambiguous, record the exact ambiguity and leave automated ingestion blocked. Do not work around it.

**Verification:** Include URLs and dated evidence in the source register. Unit-test the machine-readable registry and its fail-closed rules. No corpus download is required for this task.

### Task 2: Add pinned, bounded CSV downloads

**Files:**
- Modify: `scripts/data/download_datasets.py`
- Modify: `dataset_sources.json`
- Test: `tests/test_data_pipeline.py`

**Interfaces:**
- Keep the existing UCI `download(source, accept_license)` path working.
- Add a format-aware path for the three pinned CSV files; use small focused helpers with explicit inputs/outputs.
- Write downloads under `.training-data/raw/scam_shield_sms/`.
- Write a manifest containing publisher, dataset revision/full commit, source page, licence evidence, attribution, per-file URL, byte count, SHA-256, retrieval timestamp and the final redirected HTTPS URL.

- [ ] Add tests first for an approved pinned source, changed/unpinned URL rejection, unknown source rejection, missing licence acknowledgement, size-limit rejection and successful manifest creation using mocked/local responses.
- [ ] Run the focused tests and confirm the new tests fail for the expected reasons.
- [ ] Implement bounded streaming downloads. Use a total corpus ceiling of 20 MiB unless verified current file sizes require a documented lower ceiling; reject oversized individual files and total payloads.
- [ ] Require HTTPS for both requested and final URLs. Reject unexpected hosts or revision/path changes.
- [ ] Verify the three expected file names and non-empty contents. Do not extract archives for this source.
- [ ] Calculate SHA-256 from received bytes and write the manifest atomically.
- [ ] Re-run focused tests and the complete Python data-pipeline test suite.

**Verification:** No test contacts Hugging Face or downloads real data. The downloader must retain the existing UCI behavior.

### Task 3: Parse, filter and normalize publisher CSV splits

**Files:**
- Modify: `scripts/data/prepare_dataset.py`
- Modify: `dataset_sources.json`
- Test: `tests/test_data_pipeline.py`

**Interfaces:**
- Add a source-specific parser that consumes the three raw CSV files and the audited registry entry.
- Emit normalized JSONL under `.training-data/processed/scam_shield_sms/`, with at least: `text`, `label`, `source_id`, `source`, `origin`, `channel`, `family`, `source_split`, `split` and a deterministic `group_id`.
- Standardize the publisher's validation file name `val.csv` to normalized split `validation`, while preserving the original file/split value in `source_split`.

- [ ] Add fixture-based tests before implementation for: required-column validation; empty text; allowed labels; source allow-list filtering; Enron exclusion; unknown-source rejection; metadata preservation; train/validation/test preservation; written-origin train-only enforcement; duplicate text across splits; family leakage across splits.
- [ ] Verify each new test fails for the expected reason.
- [ ] Parse using Python's `csv` module with strict encoding/error handling. Do not use ad-hoc comma splitting.
- [ ] Filter excluded source rows before output. Record excluded row counts and reasons; do not silently discard them.
- [ ] Fail closed on missing columns, unknown label/source/origin/channel/split values, missing required provenance fields or malformed CSV rows.
- [ ] Preserve labels without collapsing `spam` into `scam`. Preserve channel and origin exactly (with documented normalization only where required).
- [ ] Keep supplied split assignments. Reject exact-message or family/template-group overlap across splits; do not silently reassign rows to conceal leakage.
- [ ] Keep `written` and any separately verified synthetic origin in `train` only.
- [ ] Produce a deterministic summary with accepted/excluded counts, counts by label/source/origin/channel/split, exact duplicates and family-leakage checks.

**Verification:** All fixture tests pass; current UCI tests still pass; output is deterministic for identical input files and registry.

### Task 4: Audit report, documentation and CI proof

**Files:**
- Create or modify: `docs/DATA_CARD.md` (only if it can be generated from the manifest/summary without inventing values)
- Modify: `docs/DATA_PIPELINE.md`
- Modify: `docs/TRAINING_DATA_SOURCES.md`
- Modify: `reports/latest.md`
- Modify: `docs/WORK_TRACKER.md`
- Modify: `.github/workflows/build-apk.yml` only if a specific required test path is not already covered
- Test: `tests/test_data_pipeline.py`

- [ ] Add an automated report generator or deterministic summary output. Clearly separate reported card statistics from locally downloaded/accepted row counts.
- [ ] Document the exact command to fetch and prepare Scam Shield, including the licence acknowledgement flag.
- [ ] Confirm `.training-data/` remains ignored and no data files enter Git.
- [ ] Confirm CI runs the tests without fetching datasets.
- [ ] Run `python -m unittest discover -s tests -p 'test_data_pipeline.py' -v`.
- [ ] Run the complete available Python test suite and `git diff --check`.
- [ ] Inspect the full diff, verify no unrelated files changed, and update the tracker/report with exact results.
- [ ] Commit the completed stage on `origin/fix/benchmark-integrity-disclosure` only after verification. Do not merge PR #2.

**Verification:** CI for the updated branch must conclude success. State exactly which SHA was tested and whether any later commits changed executable code. Do not claim physical-device validation or detector quality.

## Out of scope

- Training TF-IDF, Logistic Regression or transformer classifiers.
- Model calibration, thresholds, model export, ONNX integration or Flutter changes.
- Using the Indian synthetic dataset before its third-party generator terms are reviewed.
- Mixing email/chat/SMS metrics into one undifferentiated result.
- Any claim that the app is already a scam detector or production-ready.

## Completion criteria

This stage is complete only when the source review is documented, the allow-list is defensible, downloads are pinned and bounded, CSV parsing and filtering are covered by fixture tests, publisher splits are preserved, leakage checks pass, the UCI path remains green, no dataset payload is committed, and CI passes on the final executable-code SHA. If the legal/source audit fails, the stage must end with an explicit blocked status rather than weakening the gate.
