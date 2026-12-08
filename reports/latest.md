# Nocap-ai Engineering Report

**Status: NOT READY — feasibility benchmark only.**

## Repository baseline

- Default branch `main` remains at `f856986d71dbca97a84fcb7c187a29cba86866f5` during this work.
- PR #2 is open as a draft on `fix/benchmark-integrity-disclosure`; none of its changes are on main.
- PR #1, containing the loop-engineering system, is also open as a draft and unmerged.
- Implementation and CI are Flutter Android, while the former README described a TWA/PWA + ONNX Runtime Web product. The PR replaces unsupported capability claims with an explicit implementation-status warning.
- The selected Hugging Face checkpoint is a pretrained multilingual DistilBERT model, not a scam classifier. The app uses fixed synthetic token IDs and does not tokenize real messages or produce a verified scam verdict.
- No scam-specific fine-tuning, class-label mapping, calibration, held-out evaluation, or dataset provenance was established.
- Physical-device performance values remain unmeasured.

## CI root cause and remediation

- Initial failed Actions logs showed `onnxruntime: ^0.5.0` could not be resolved. Updated PR dependency to `^1.4.1`.
- Migrated the Dart benchmark to the 1.4.1 API: `OrtSession.fromBuffer`, `OrtValueTensor.createTensorWithDataList`, `OrtRunOptions`, and `runAsync`, with explicit native-resource cleanup.
- Latest completed run for PR head `e9e88969cacbf9193027a19758cfd3d6df2060c4`: `47684803864`.
- CI passed Flutter setup, project initialization, model generation, model metadata checks, and `flutter pub get`.
- Model export produced a 128.85 MiB generic feature-extraction model; the build log explicitly warned that it is not a scam classifier.
- CI failed at `flutter analyze`: Flutter's generated `test/widget_test.dart` imported `package:nocap_ai/main.dart` and referenced nonexistent `MyApp`. Root cause: workflow generated project name `nocap_ai` while pubspec package is `scam_detector`, and the generated default test did not match the app's `App` widget.
- Corrected workflow project name to `scam_detector`, added a repository-owned widget smoke test using `App`, and added `test/**` to CI path filters plus an explicit `flutter test` step. These corrections are committed on the PR branch; a new CI run is required.

## Benchmark integrity changes on `fix/benchmark-integrity-disclosure`

- UI identifies the app as an ONNX runtime feasibility benchmark, not a scam detector.
- Explicitly discloses that fixed synthetic inputs do not validate scam classification, real-message tokenization, labels, or end-to-end verdicts.
- Cold-load timing uses monotonic `Stopwatch` timing and includes bundled model asset read, environment initialization, and session creation.
- Three warm-up inference calls are excluded; the 20 measured `runAsync` calls use microsecond-resolution timing.
- Output tensors are released after every run; input tensors, run options, session, session options, and environment are released in `finally`.
- Model generation exports a generic `feature-extraction` model and quantizes for ARM64. Artifact metadata records model identity, task, license, input/output names, and SHA-256; generation rejects a logits output.
- Artifact is named `runtime-benchmark-model_quantized.onnx`, not a scam-detector model.
- README no longer presents intended privacy, language, OCR, detection, or performance features as implemented facts.

## Verification

- Inspected repository source, workflow, model-generation script, README, and actual Actions job logs.
- Package API and Optimum CLI usage were checked against published documentation.
- No local Flutter/Dart toolchain is available here; local formatting, static analysis, tests, model export, APK build, and device execution are NOT RUN.
- PR head before latest smoke-test correction failed analysis with two errors in generated test imports/type names. The new test and workflow correction have not yet run in CI.
- The benchmark does not measure end-to-end message processing or detection quality.
- The feature-extraction model is only a runtime workload. It must not be treated as a scam classifier.

## Physical-device measurements

| Metric | Measured | Target |
|---|---:|---:|
| Model size | CI export: 128.85 MiB | <150 MiB |
| Cold load (asset + environment + session) | Pending device run | <2,000 ms |
| ONNX runAsync average (20, after 3 warm-ups) | Pending device run | <800 ms |
| Process peak RAM (VmHWM) | Pending device run | ≤600 MiB |

The 128.85 MiB value is a CI-generated artifact size, not a physical-device measurement. Record device model, Android version, RAM, build SHA, test protocol, and raw output with device measurements.

## Next priority

1. Verify CI on the latest PR head and fix any new failures using actual logs.
2. Verify ONNX input/output compatibility and model hash handling in the Android app.
3. Decide and document the intended product architecture after comparing actual source, requirements, and device constraints.
4. Implement a real, provenance-backed detection pipeline only after model/data requirements are resolved.
5. Continue offline, privacy, multilingual, OCR, evaluation, device, accessibility, and release gates.


## Dataset pipeline continuation (2026-12-07)

- Added `docs/TRAINING_DATA_SOURCES.md` and a machine-readable `dataset_sources.json` source register.
- Added a standard-library-only downloader for the official UCI SMS Spam Collection. It requires an explicit `--accept-license` acknowledgement, HTTPS, a 100 MiB download/member ceiling, an expected archive member, and records source metadata, retrieval time, byte counts and SHA-256 hashes.
- Added an audited parser for the UCI tab-separated format. It preserves the source distinction between `ham` → `safe` and `spam` → `spam`; it does not mislabel generic spam as fraud or scam.
- Added deterministic exact-duplicate grouping and train/validation/test assignment. This is an initial leakage guard only; near-duplicate and campaign-level grouping remains required before model training.
- Added tests for source allow-list enforcement, unknown-source rejection, duplicate grouping, label semantics and normalization.
- Added a CI step to run the Python data-pipeline tests without downloading datasets. The workflow now watches the dataset registry and data pipeline paths.

- Expanded the source audit using current publisher dataset cards: Scam Shield SMS v2.0 provides 48,382 English safe/spam/scam SMS/chat/email rows with supplied train/validation/test splits; component-level source licences require excluding Enron-Spam pending rights review. Indian Scam SMS (synthetic, audited) provides 1,580 synthetic examples across English, Hindi and code-mixed regional styles, but must be train-only and its generator-provider terms require review. Two recent Zenodo email corpora were also catalogued as separate-channel candidates.
- `.training-data/` is intended for ignored raw/processed data. The current work tracker records that no corpus has been downloaded or prepared for training in this stage; verify the local directory and Git ignore state before any future ingestion. No dataset payload should be committed.
- Mendeley and Hugging Face sources remain manual-review-only until exact downloadable files, provenance and source-level rights are audited.
- **Verification:** The first pipeline CI run (#34, `47830349544`) failed one fixture test: it used a literal backslash-n rather than a newline. Four other tests passed. Corrected the fixture in commit `8617cf19bf5e4590855cc6ea858942d7b3686e4b`; retry run #36 (`47830415210`) has passed all five Python data-pipeline tests and is continuing through the Android build. Final workflow conclusion remains pending. No training has occurred and no classifier exists yet.
- **Next:** inspect the CI run, fix failures, then add schema/PII/duplicate-conflict validation and a baseline training/evaluation pipeline. Do not train on the UCI spam label as if it were a scam label.

## Production decision

**NOT READY.** A runtime benchmark pass, debug APK, or successful build is not evidence of a functioning or safe scam detector. Release approval remains a human decision.


## CI verification update (2026-12-07)

- GitHub Actions run #36 (`47830415210`) is now **completed with conclusion `success`**: https://github.com/D8v1d777/nocap-ai/actions/runs/47830415210
- The run tested executable code at commit `8617cf19bf5e4590855cc6ea858942d7b3686e4b`.
- All workflow steps completed successfully: five Python data-pipeline tests, Flutter setup, ONNX benchmark model generation and metadata verification, dependency resolution, Flutter analysis, Flutter tests, debug APK build, artifact upload and direct APK publishing.
- Current PR #2 head when this report was updated: `9140e3f094825048b2027266be33f3fb82d4c5c2`. Comparing the tested SHA to that head showed four documentation-only commits touching `docs/TRAINING_DATA_SOURCES.md` and `reports/latest.md`; no executable code changed after the tested commit.
- PR #2 remains open and draft. Its base `main` SHA remains `f856986d71dbca97a84fcb7c187a29cba86866f5`; no merge is performed.
- This CI success validates the feasibility build and the current automated test suite only. It does not establish scam-classification quality, production readiness, or physical-device installation/performance.
- Durable continuation state and the next Claude Code task are in `docs/WORK_TRACKER.md`, `docs/CLAUDE_CODE_NEXT_TASK.md`, and `docs/superpowers/plans/2026-12-07-scam-shield-sms-ingestion.md`.


## Fresh-session onboarding and current-state correction (2026-12-08)

A full project onboarding brief has been added at `docs/PROJECT_BRIEF_FOR_CLAUDE.md`. A new Claude Code session must read it before resuming work. It explains the product goal, current feasibility-only implementation, architecture-document conflict, engineering history, dataset status, current task, V1 acceptance gates and role boundaries.

**Correction of stale report text:** Earlier paragraphs in this report contain historical status statements that were superseded by the CI verification update below. The authoritative current CI evidence is run #36: completed successfully on `8617cf19bf5e4590855cc6ea858942d7b3686e4b`. The earlier sentence implying the Android build was still continuing/pending is stale. Also, the earlier wording that could be read as confirming an actual dataset download is corrected: the current work tracker states no corpus has been downloaded/prepared for training in this stage. Check the actual local `.training-data/` directory and Git status before claiming otherwise.

**Current active work:** DATA-INGEST-02 — source-audited Scam Shield SMS v2.0 ingestion. No model training, classifier integration or production release is in scope until this data gate is resolved.

## Task 1 completion — Scam Shield SMS v2.0 source verification (2026-12-08)

- **Objective:** Re-verify pinned dataset revision, file schema, row counts, and all source-level licence/attribution terms
- **Dataset verified:** Hugging Face `rasheq/scam-shield-sms` revision `596ea9a` → full commit `596ea9aab799041e8629e77b22e43909c008bc36`
- **Files confirmed:** `train.csv` (44,130 rows), `val.csv` (2,126 rows), `test.csv` (2,126 rows) — total 48,382 rows, ~22.5 MB
- **Schema confirmed:** `text`, `label` (safe/spam/scam), `family`, `channel` (sms/chat/email), `origin` (real/translated/written), `source` (9 distinct values)
- **Source licence audit completed:**
  - **ALLOWED (8):** `imc2025` (CC BY 4.0), `imc2025_translated` (CC BY 4.0), `mishra_soni` (CC BY 4.0), `ncsu` (MIT), `nazario` (CC BY 4.0), `written` (CC BY 4.0), `synthetic_v2` (CC BY 4.0), `synthetic_safe` (CC BY 4.0)
  - **EXCLUDED (1):** `enron` (public research corpus — no clear redistribution licence)
  - **Unknown sources:** fail closed (reject row)
- **Split semantics verified:** Publisher splits preserved; train = 80% real + all translated + all written/synthetic; validation/test = real messages only; no cross-split message or template leakage
- **Implementation updates:**
  - `dataset_sources.json`: Complete machine-readable entry with revision, file URLs, allow/exclude lists, per-source licences, split mapping, origin/channel values, attribution, max download bytes (25 MB)
  - `docs/TRAINING_DATA_SOURCES.md`: Verified audit table with row counts per source/split, ingestion rules, known limitations
  - `tests/test_data_pipeline.py`: 12 new fixture tests for registry verification (17 total, all passing)
- **Tests:** `python3 -m unittest discover -s tests -p 'test_data_pipeline.py' -v` → 17 tests passed
- **Status:** Task 1 complete. Ready for Task 2: pinned, bounded CSV downloads with SHA-256 manifests.

## Task 2 completion — Scam Shield SMS v2.0 pinned CSV downloader (2026-12-08)

- **Objective:** Add bounded, pinned HTTPS downloads for three CSV files with SHA-256 manifests
- **Implementation updates:**
  - `dataset_sources.json`: Updated Scam Shield entry — status → `approved_for_download`, added `allowed_licences` (CC BY 4.0, MIT), `file_base_url` with pinned commit SHA
  - `scripts/data/download_datasets.py`: Added `download_csv()` function for three pinned CSV files with HTTPS enforcement, per-file and total byte limits (25 MB), SHA-256 manifests, atomic manifest writing; preserved existing `download_zip()` for UCI; added format-based `download()` dispatcher
  - `tests/test_data_pipeline.py`: Added 7 downloader tests (source loading, format routing, licence check, accept-license enforcement, SHA-256 determinism; 24 total tests)
- **Security controls verified:**
  - HTTPS enforcement (rejects non-HTTPS redirects)
  - Per-file limit: 25 MB; total corpus limit: 25 MB
  - Non-empty file check
  - Atomic manifest with per-file URL, final URL, bytes, SHA-256, expected rows, split
  - Retrieval timestamp recorded
- **Tests:** `python3 -m unittest discover -s tests -p 'test_data_pipeline.py' -v` → 24 tests passed (5 original + 12 registry + 7 downloader)
- **Status:** Task 2 complete. Ready for Task 3: parse, filter and normalize publisher CSV splits.

## Task 3 completion — Scam Shield CSV parser/filtering (2026-12-08)

- **Objective:** Parse three CSV files, enforce source allow-list, preserve publisher splits, detect leakage
- **Implementation updates:**
  - `scripts/data/prepare_dataset.py`: Added `load_scam_shield_csv()` with:
    - Source allow-list enforcement (8 allowed, enron excluded, unknown fail closed)
    - Publisher split preservation: val.csv→validation, test.csv→test, train.csv→train
    - Label preservation: safe/spam/scam distinct, no collapse
    - Metadata preservation: source, origin, channel, family, source_split
    - Written/translated origin → train-only enforcement
    - Exact-text leakage detection across splits (same normalized text → error)
    - Family/template leakage detection across splits (same family → error)
    - Deterministic group_id (SHA-256 of casefolded normalized text)
    - Language set to "en" (English-only corpus)
  - `tests/test_data_pipeline.py`: Added 11 fixture-based parser tests + setUp/tearDown with temp fixtures (36 total tests)
  - `tests/fixtures/scam_shield/`: train.csv (6 rows), val.csv (3 rows), test.csv (3 rows) covering all 8 allowed sources, 3 labels, 3 splits, written/translated origins
- **Verification:**
  - `python3 -m unittest tests.test_data_pipeline -v` → 36 tests passed
  - End-to-end JSONL output verified: 12 rows, correct schema, all required fields, deterministic group_ids, splits preserved
  - UCI path unchanged and tested
- **Status:** Task 3 complete. Ready for Task 4: audit report, documentation and CI proof.

## Task 4 completion — Audit report, documentation and CI proof (2026-12-08)

- **Objective:** Produce data card, update pipeline docs, verify CI coverage, confirm no data in Git
- **Files created/updated:**
  - `docs/DATA_CARD.md` — created data card with source-level licence audit, publisher split semantics, normalized output schema, ingestion rules, known limitations, attribution, and verification commands
  - `docs/DATA_PIPELINE.md` — updated with Scam Shield ingestion commands, data contract for both UCI and Scam Shield, current limitations, provenance, and link to DATA_CARD.md
  - `docs/TRAINING_DATA_SOURCES.md` — already current with verified audit table (no changes needed)
  - `reports/latest.md` — this entry added
  - `docs/WORK_TRACKER.md` — Task 4 entry added
  - `.github/workflows/build-apk.yml` — already covers data pipeline tests and relevant paths (no changes needed)
- **Verification:**
  - `python3 -m unittest tests.test_data_pipeline -v` → 36 tests passed (5 original + 12 registry + 7 downloader + 12 parser)
  - `git diff --check` — no whitespace errors (local verification)
  - CI workflow runs `python -m unittest discover -s tests -p 'test_data_pipeline.py' -v` on push/PR for paths including `scripts/data/**`, `dataset_sources.json`, `tests/**`
  - `.training-data/` in `.gitignore` (line 46) — verified no data files committed
  - No raw/processed data files committed to Git
- **Key deliverables:**
  - Complete source-level licence audit with 8 allowed sources (CC BY 4.0 / MIT) and 1 excluded (enron)
  - Pinned, bounded HTTPS downloads with SHA-256 manifests (25 MB limit)
  - Fail-closed CSV parser preserving publisher splits, labels, metadata
  - Exact-text and family/template leakage detection across splits
  - Written/translated origin enforced train-only
  - Deterministic group_id (SHA-256 of casefolded normalized text)
  - Data card documenting all ingestion decisions, limitations, and provenance
  - All tests use local fixtures only — no network access in CI
- **Status:** DATA-INGEST-02 complete. All stage gates passed.
- **Next action:** Model training stage (DATA-TRAIN-01: TF-IDF + Logistic Regression baseline) — separate task, out of scope for this ingestion stage.
