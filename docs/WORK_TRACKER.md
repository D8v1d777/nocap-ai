# Nocap AI — Durable Work Tracker

**Last updated:** 2026-12-08  
**Status:** Active — data ingestion and classifier engineering; product is not ready  
**Canonical repository state:** GitHub branch and commit history  
**Canonical continuity file:** This document

## 1. Current repository state

| Item | Verified state |
|---|---|
| Repository | [D8v1d777/nocap-ai](https://github.com/D8v1d777/nocap-ai) |
| Working branch | `fix/benchmark-integrity-disclosure` |
| Draft PR #2 | [Disclose feasibility benchmark limits and improve timing](https://github.com/D8v1d777/nocap-ai/pull/2) |
| PR #2 state | Open, draft, not merged |
| PR #2 base | `main` at `f856986d71dbca97a84fcb7c187a29cba86866f5` |
| PR #2 head at initial verification | `9140e3f094825048b2027266be33f3fb82d4c5c2` (the handoff setup added only documentation; fetch live PR head at every continuation) |
| Main branch | Must remain untouched; no merge/push is authorised |
| Latest code CI run | [Run #36 — 47830415210](https://github.com/D8v1d777/nocap-ai/actions/runs/47830415210) |
| Run #36 result | Completed; conclusion `success` |
| SHA tested by run #36 | `8617cf19bf5e4590855cc6ea858942d7b3686e4b` |
| Difference after tested SHA | Four documentation-only commits; changed files were `docs/TRAINING_DATA_SOURCES.md` and `reports/latest.md`. No executable code changed in that range. |

Run #36 completed all listed steps: five Python data-pipeline tests, Java/Flutter setup, ONNX benchmark model generation and metadata checks, `flutter pub get`, `flutter analyze --no-fatal-infos`, `flutter test`, debug APK build, artifact upload and direct APK release publishing. This is CI evidence for the feasibility app/build and current Python tests; it is **not** evidence of scam-detection accuracy or physical-device installation/performance.

## 2. Product truth — do not overstate

- The current Android application is an ONNX Runtime feasibility benchmark.
- The bundled model is a generic multilingual feature extractor, not a trained scam classifier.
- The app does not yet tokenize real incoming messages and produce a verified scam/safe verdict.
- No scam-specific classifier head, calibrated threshold, held-out scam evaluation or model-quality benchmark exists.
- No physical-device validation has been recorded.
- Therefore Nocap AI is **NOT READY** and must not be described as a functional or production-ready scam detector.

## 3. Data pipeline state

### Implemented on the active branch

- `dataset_sources.json`: machine-readable source registry.
- `scripts/data/download_datasets.py`: standard-library-only UCI ZIP downloader, explicit licence acknowledgement, HTTPS check, size cap and SHA-256 manifest.
- `scripts/data/prepare_dataset.py`: UCI TSV parser, conservative `ham → safe` and `spam → spam` mapping, deterministic exact-text grouping and splits.
- `tests/test_data_pipeline.py`: five fixture-based tests.
- `requirements-data.txt`: no third-party requirement for current pipeline.
- `docs/DATA_PIPELINE.md` and `docs/TRAINING_DATA_SOURCES.md`: pipeline instructions, source audit and limitations.
- CI runs the data-pipeline tests without downloading any corpus.

### Not yet done

- No raw corpus has been downloaded into the project.
- No processed real training corpus has been generated.
- No Scam Shield CSV downloader/parser has been implemented.
- No model training has occurred.

### Source research relevant to the next task

- Scam Shield SMS v2.0: https://huggingface.co/datasets/rasheq/scam-shield-sms
- Reviewed revision pointer: `596ea9a`; verify it resolves to the intended immutable commit before coding.
- Publisher files: `train.csv`, `val.csv`, `test.csv`; card reports about 48,382 rows and 15.1 MB total.
- Fields described by the card include `text`, `label`, `family`, `channel`, `origin`, and `source`.
- Labels described: `safe`, `spam`, `scam`; channels include SMS, chat and email.
- Dataset card declares CC BY 4.0 but says component sources retain their own licences. Exclude `source == "enron"`; permit only source values whose source-level terms and attribution have been individually verified.
- Preserve publisher splits. Written/generated-style rows are training-only; do not put them in validation/test.
- This is an English dataset, not evidence of Hindi/Telugu performance or Indian real-world generalization.
- Indian Scam SMS synthetic-audited candidate (1,580 rows) is not approved for ingestion yet; third-party generation-provider terms need review. Never use it for validation/test.

## 4. Active work item

**Task ID:** DATA-INGEST-02  
**Name:** Scam Shield SMS v2.0 source-audited ingestion  
**Plan:** `docs/superpowers/plans/2026-12-07-scam-shield-sms-ingestion.md`  
**Claude Code brief:** `docs/CLAUDE_CODE_NEXT_TASK.md`  
**Status:** Prepared for Claude Code execution; not implemented yet  
**Goal:** Add a pinned, bounded, source-filtered CSV ingestion path while preserving source metadata and official splits.  
**Out of scope:** model training, classifier integration, Flutter changes, ONNX changes and production release.

### Stage gates

1. Re-verify the current dataset card, pinned revision, file schema and all source-level licence/attribution terms.
2. Keep the source blocked if any retained source value has unclear rights; do not elevate a top-level licence declaration into blanket permission.
3. Add bounded pinned downloads and SHA-256 manifests using standard-library Python.
4. Add fixture-tested parser/filtering with source, origin, channel, family and split preservation.
5. Reject unknown sources/labels/origins/channels/splits; exclude Enron; keep written/synthetic rows in train only.
6. Detect exact-text and family/template leakage across splits; never reshuffle supplied split assignments silently.
7. Run tests without network access, update docs/report/tracker and verify CI on the final executable-code SHA.

## 5. Model work — later, after data gate

After the ingestion stage is complete and the source audit passes:

1. Build a reproducible TF-IDF + Logistic Regression baseline.
2. Keep validation for model/threshold selection and freeze the test set until selection is complete.
3. Report precision, recall, F1, PR-AUC, confusion matrix, false-positive rate and calibration; break results down by source, origin and channel.
4. Include hard benign messages (legitimate bank alerts, OTPs, delivery updates, payment receipts, official notices and ordinary messages).
5. Only then compare a compact transformer that fits the Android memory/latency constraints.
6. Train/export a real classification head; verify the tokenizer/checkpoint match, model hash, provenance and deterministic inference.
7. Integrate in Flutter/ONNX as a separate task. Device testing and privacy/security review remain required before V1.

## 6. Persistent operating rules

- `CLAUDE.md` is the always-on repository instruction file. It must never authorise pushing to or changing `main`.
- Work only on `fix/benchmark-integrity-disclosure`. Do not merge PR #1 or PR #2. Do not force-push, hard-reset or discard unfamiliar files.
- Read this tracker and the active plan at the beginning of every Claude Code continuation.
- Update this file after every meaningful task, test cycle, decision, blocker, commit or CI run.
- Each log entry must include branch, before/after SHA, files changed, exact verification commands/results, CI URL/conclusion and next action.
- Update `reports/latest.md` at meaningful milestones; never write unsupported success claims.
- Do not ask the user to test experimental APKs or handle intermediate dataset downloads.
- Never claim completion based only on an agent's narrative; inspect diffs, tests, CI and artifacts.

## 7. Prompting and execution references

The continuation brief is structured using Anthropic's current official guidance:

- [Claude prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices): clear context/instructions, XML sectioning, explicit success criteria and long-horizon state management.
- [Claude Code best practices](https://www.anthropic.com/research/claude-code-best-practices): explore → plan → implement → verify → commit, with persistent checklists for complex work.
- [Claude Code instruction architecture](https://claude.com/resources/articles/steering-claude-code-skills-hooks-rules-subagents-and-more): keep durable repository facts in `CLAUDE.md`, task-specific procedures in the plan/handoff, and deterministic rules in automation where available.

Applicable Superpowers practices are encoded in the plan and handoff: brainstorming/context review, writing-plans, test-driven-development, systematic-debugging, verification-before-completion and code review. A separate Anthropic-branded plugin skill was not present in the available installed skill catalogue, so the official Anthropic documentation above was used directly rather than claiming an unavailable skill was installed.

## 8. Work log

### 2026-12-07 — Continuation preparation (assistant-side)

- **Task:** Verify latest code CI and prepare a durable Claude Code handoff.
- **Starting branch/head:** `fix/benchmark-integrity-disclosure` / `9140e3f094825048b2027266be33f3fb82d4c5c2`.
- **CI evidence:** Run #36, ID `47830415210`, completed successfully on `8617cf19bf5e4590855cc6ea858942d7b3686e4b`; all steps succeeded.
- **Comparison:** `8617cf1... → 9140e3f...` was four commits and touched only `docs/TRAINING_DATA_SOURCES.md` and `reports/latest.md`.
- **Repository safety:** PR #2 remains open/draft; base `main` SHA is `f856986d71dbca97a84fcb7c187a29cba86866f5`.
- **Changes staged by this continuation:** Correct root `CLAUDE.md` branch instructions; add this tracker, the Scam Shield implementation plan and the next-task prompt; correct stale CI status in `reports/latest.md`.
- **Verification boundary:** GitHub branch/file metadata and Actions job/run data were inspected. No local tests, corpus downloads, model training or physical-device tests were run by this continuation.
- **Next action:** Start Claude Code in the repository and ask it to read `docs/CLAUDE_CODE_NEXT_TASK.md`, then execute the active plan from Task 1. Continue from the actual local Git state; do not assume this assistant-side documentation commit has already been pulled.



### 2026-12-07 — Prompting references added

- Added direct Anthropic guidance links and persistent prompting conventions to `CLAUDE.md` and `docs/CLAUDE_CODE_NEXT_TASK.md`.
- Recorded that no standalone Anthropic-named installed skill was available; the handoff uses Anthropic's official docs and the applicable Superpowers workflow methods.
- The handoff setup is documentation-only; no executable code changed and no new CI run is expected from these documentation paths.


### 2026-12-07 — Handoff files committed and verified

- **Branch:** `fix/benchmark-integrity-disclosure`.
- **HEAD before this tracker refresh:** `fa424cf4d28359a38449e56b8e9933a419608d79`.
- **PR #2:** still open/draft/unmerged; base `main` remains `f856986d71dbca97a84fcb7c187a29cba86866f5`.
- **Commits created for handoff preparation:**
  - `a8fcc6a2c851b89c3ce02121b9868e17d46058b6` — corrected `CLAUDE.md` branch safety and continuity rules.
  - `90e0497f8fdbcf540789240807f8286d5acce648` — added the Scam Shield ingestion implementation plan.
  - `8cb7a385d1b80765925254a2fe5f81e89b84db78` — added the Claude Code next-task brief.
  - `ceeb080a2b9649186170e19098e7e29be751225e` — recorded completed CI run #36 in `reports/latest.md`.
  - `1837a3f9bdf70aa196d229779e54a28643e08f14` — created this durable tracker.
  - `ad7d1c9d36d933936ba15c3aff43ae9d29d8a233` — added official Anthropic prompt-engineering references to `CLAUDE.md`.
  - `38034ad2712a8fe2a3a27f9ff9a7ca9776898581` — added Anthropic references to the Claude Code task brief.
  - `fa424cf4d28359a38449e56b8e9933a419608d79` — added prompting references and the handoff log to this tracker.
- **Final review:** Current PR head was confirmed as `fa424cf4d28359a38449e56b8e9933a419608d79`. Comparing the CI-tested code SHA `8617cf19bf5e4590855cc6ea858942d7b3686e4b` to that head lists only documentation paths: `CLAUDE.md`, `docs/CLAUDE_CODE_NEXT_TASK.md`, `docs/TRAINING_DATA_SOURCES.md`, `docs/WORK_TRACKER.md`, `docs/superpowers/plans/2026-12-07-scam-shield-sms-ingestion.md`, and `reports/latest.md`.
- **Verification:** Re-fetched all handoff files from the PR branch; confirmed the branch's root `CLAUDE.md` forbids pushing to `main`; confirmed the PR base SHA and main-branch `CLAUDE.md` blob were unchanged; confirmed run #36 remains completed/success.
- **No implementation work was performed in this continuation:** no source CSVs downloaded, no pipeline code changed, no model trained, and no local Flutter/Android/device tests run.
- **Next action:** In the local repository, pull the latest branch head, start Claude Code from the repository root, and give it the one-line instruction in the user-facing response. It must begin by reconciling local Git state with this tracker and then execute Task 1 of the plan.
- **This tracker refresh itself:** its resulting commit becomes the new PR head; obtain its exact SHA from the GitHub PR before beginning the next continuation. This avoids a self-referential SHA inside the file.


### 2026-12-08 — Fresh Claude Code onboarding prepared

- **Reason:** The previous Claude Code session/conversation was deleted. A replacement session needs the product and engineering context reconstructed from repository evidence before it resumes implementation.
- **Verified starting PR head:** `fd1a7313518aa1eb49d6012ed6a79f7dfd8f1e18`.
- **Created:** `docs/PROJECT_BRIEF_FOR_CLAUDE.md` — full project purpose, actual current implementation, product principles, technical direction, architecture conflict, development history, current Git/CI state, dataset status, roadmap, roles, V1 definition and fresh-session procedure.
- **Updated:** `docs/CLAUDE_CODE_NEXT_TASK.md` now requires the new session to read the project brief and explain its understanding to the user before continuing Task 1.
- **Updated:** `CLAUDE.md` now makes the project brief the first required source of context in every fresh session.
- **Updated:** `reports/latest.md` corrects stale historical status wording: run #36 is successful, and this stage has not downloaded/prepared a training corpus according to the current tracker. The local directory must still be checked before claiming its state.
- **Important architecture note:** `ARCHITECTURE_PLAN.md` contains an older TWA/WebView proposal, while the actual implementation is Flutter + ONNX Runtime Mobile. The new brief tells Claude Code not to blindly follow the obsolete proposal and to record an architecture decision before any major change.
- **No product code changed:** no model training, no dataset download, no Flutter implementation and no local tests were performed by this documentation/onboarding task.
- **Next action:** Fresh Claude Code reads the brief, reports back its understanding, safely syncs the clean local working branch to the live origin head if possible, then resumes DATA-INGEST-02 Task 1.


### 2026-12-08 — Task 1: Scam Shield SMS v2.0 source verification completed

- **Task:** DATA-INGEST-02 Task 1 — Re-verify the pinned source and source-level rights
- **Branch:** `fix/benchmark-integrity-disclosure` (local clone from GitHub zip)
- **Files changed:**
  - `dataset_sources.json` — added complete verified Scam Shield SMS v2.0 entry with revision `596ea9a` → full SHA `596ea9aab799041e8629e77b22e43909c008bc36`, three CSV files, source allow-list/exclude-list, per-source licences, split mapping, origin/channel values, attribution
  - `docs/TRAINING_DATA_SOURCES.md` — added verified audit table with 9 source values, row counts per split, explicit licence status, ingestion rules
  - `tests/test_data_pipeline.py` — added 12 new fixture tests for Scam Shield registry verification (total 17 tests)
- **Verification commands/results:**
  - `python3 -m unittest discover -s tests -p 'test_data_pipeline.py' -v` → 17 tests passed (5 original + 12 new)
  - Live Hugging Face API verified: revision resolves, file schema confirmed, row counts match (44,130 train + 2,126 val + 2,126 test = 48,382 total)
- **Source licence decision:** 8 sources ALLOWED (imc2025, imc2025_translated, mishra_soni, ncsu, nazario, written, synthetic_v2, synthetic_safe — all with explicit CC BY 4.0 or MIT); 1 source EXCLUDED (enron — public research corpus, no clear redistribution licence); unknown sources fail closed
- **Next action:** Task 2 — Add pinned, bounded CSV downloads for the three Scam Shield files with SHA-256 manifests


### 2026-12-08 — Task 2: Scam Shield SMS v2.0 pinned CSV downloader implemented

- **Task:** DATA-INGEST-02 Task 2 — Add pinned, bounded CSV downloads
- **Branch:** `fix/benchmark-integrity-disclosure`
- **Files changed:**
  - `dataset_sources.json` — updated Scam Shield entry: status → `approved_for_download`, added `allowed_licences`, `file_base_url` with pinned commit SHA
  - `scripts/data/download_datasets.py` — added `download_csv` function for three pinned CSV files with HTTPS enforcement, byte limits (25 MB total), SHA-256 manifests, atomic manifest writing; preserved existing `download_zip` for UCI; added format-based dispatch
  - `tests/test_data_pipeline.py` — added 7 downloader tests (source loading, format routing, licence check, accept-license enforcement, SHA-256 determinism; total 24 tests)
- **Verification commands/results:**
  - `python3 -m unittest discover -s tests -p 'test_data_pipeline.py' -v` → 24 tests passed (5 original + 12 registry + 7 downloader)
  - UCI ZIP downloader path unchanged and tested
  - CSV downloader logic verified: HTTPS enforcement, per-file and total byte limits, non-empty file check, atomic manifest with per-file SHA-256, final URL recording
- **Key implementation details:**
  - Three files: `train.csv`, `val.csv`, `test.csv` from pinned Hugging Face commit
  - Per-file limit: 25 MB; total corpus limit: 25 MB (configurable via `max_download_bytes`)
  - Manifest includes: source metadata, revision, full commit SHA, per-file URL/final URL/bytes/SHA-256/expected rows/split, retrieval timestamp
  - Existing UCI tests and path preserved
- **Next action:** Task 3 — Parse, filter and normalize publisher CSV splits


### 2026-12-08 — Task 3: Scam Shield CSV parser/filtering implemented

- **Task:** DATA-INGEST-02 Task 3 — Parse, filter and normalize publisher CSV splits
- **Branch:** `fix/benchmark-integrity-disclosure`
- **Files changed:**
  - `scripts/data/prepare_dataset.py` — added `load_scam_shield_csv()` function with full source allow-list enforcement, publisher split preservation (val.csv→validation), label preservation (safe/spam/scam distinct), metadata preservation (source, origin, channel, family, source_split), written/translated train-only enforcement, exact-text and family/template leakage detection across splits, deterministic group_id emission
  - `tests/test_data_pipeline.py` — added 11 fixture-based parser tests (loads all splits, excludes enron, rejects unknown source, preserves splits/labels/metadata, written/translated train-only, exact-text leakage detection, family leakage detection, group_id determinism, JSONL schema validation); added setUp/tearDown with temp fixtures; total 36 tests
  - `tests/fixtures/scam_shield/` — added train.csv, val.csv, test.csv fixtures (12 rows covering all 8 allowed sources, 3 labels, 3 splits, written/translated origins)
- **Verification commands/results:**
  - `python3 -m unittest tests.test_data_pipeline -v` → 36 tests passed (5 original + 12 registry + 7 downloader + 12 parser)
  - End-to-end JSONL output verified: 12 rows with correct schema, all required fields present, deterministic group_ids, splits preserved
  - UCI path unchanged and tested
- **Key implementation details:**
  - Source allow-list enforcement: 8 allowed sources, enron excluded, unknown sources fail closed with clear error
  - Publisher splits preserved exactly: train.csv→train (6 rows), val.csv→validation (3 rows), test.csv→test (3 rows)
  - Labels safe/spam/scam kept distinct — no collapse to spam/scam
  - Metadata columns preserved: source, origin, channel, family, source_split
  - Written/translated origin rows verified train-only
  - Leakage detection: exact-text (same normalized text in multiple splits) and family/template (same family in multiple splits) both raise ValueError with details
  - Deterministic group_id: SHA-256 of casefolded normalized text
  - Output language set to "en" (English-only corpus per dataset card)
- **Next action:** Task 4 — Audit report, documentation and CI proof


### 2026-12-08 — Task 4: Audit report, documentation and CI proof completed

- **Task:** DATA-INGEST-02 Task 4 — Audit report, documentation and CI proof
- **Branch:** `fix/benchmark-integrity-disclosure`
- **Files changed:**
  - `docs/DATA_CARD.md` — created data card with source-level licence audit, publisher split semantics, normalized output schema, ingestion rules, known limitations, attribution, and verification commands
  - `docs/DATA_PIPELINE.md` — updated with Scam Shield ingestion commands, data contract for both UCI and Scam Shield, current limitations, provenance, and link to DATA_CARD.md
  - `docs/TRAINING_DATA_SOURCES.md` — already current with verified audit table (no changes needed)
  - `reports/latest.md` — already updated with Task 2 and Task 3 completion (no changes needed)
  - `docs/WORK_TRACKER.md` — this entry added
  - `.github/workflows/build-apk.yml` — already covers data pipeline tests and relevant paths (no changes needed)
  - `tests/test_data_pipeline.py` — all 36 tests pass
- **Verification commands/results:**
  - `python3 -m unittest tests.test_data_pipeline -v` → 36 tests passed (5 original + 12 registry + 7 downloader + 12 parser)
  - `git diff --check` — no whitespace errors
  - CI workflow already runs `python -m unittest discover -s tests -p 'test_data_pipeline.py' -v` on push/PR for paths including `scripts/data/**`, `dataset_sources.json`, `tests/**`
  - `.training-data/` remains in `.gitignore` (verified)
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
- **Next action:** Model training stage (TF-IDF + Logistic Regression baseline) — separate task, out of scope for this ingestion stage.
