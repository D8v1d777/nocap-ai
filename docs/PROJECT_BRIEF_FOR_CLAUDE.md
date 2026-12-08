# Nocap AI — Project Onboarding Brief for a Fresh Claude Code Session

**Audience:** A new Claude Code session with no access to the previous Claude conversation.  
**Purpose:** Reconstruct the product, engineering history, actual repository state, working rules and next task from durable evidence.  
**Last verified:** 2026-12-08. Re-fetch live GitHub state before relying on any SHA/status below.

---

## 1. What we are building

Nocap AI is intended to become a **privacy-first, offline Android scam-message assessment app for Indian users**.

The product goal is to help a user inspect a suspicious SMS, WhatsApp message/forward or message screenshot and understand whether it appears:

- **Scam:** strong evidence of deception or an attempt to steal money, credentials or sensitive information.
- **Suspicious:** risk indicators exist, but evidence is insufficient for a confident scam verdict.
- **Safe / likely legitimate:** no strong risk indicators were found. This must never be presented as a guarantee that a message is safe.

The intended user experience is:
1. The user pastes text, shares a message into the app, or supplies a screenshot.
2. Screenshot input is passed through on-device OCR.
3. Text is normalized and language/script is identified.
4. A transparent lightweight rules layer checks concrete signals (for example suspicious URL patterns, impersonation and credential/OTP requests) without declaring a scam from one keyword alone.
5. A trained text classifier estimates risk using a provenance-backed dataset.
6. A calibrated decision layer produces Scam / Suspicious / Likely safe, including an explicit uncertainty/abstention path.
7. The app explains the concrete signals in plain language and gives safe next steps. It must not click links, call numbers, send messages or contact banks automatically.

### Product principles

- **Offline-first and privacy-first:** message text and screenshots should be processed on-device. Do not transmit message content to a server or external LLM. Any future optional network feature needs a separate, explicit user decision and privacy review.
- **Indian scam context:** prioritize UPI/payment fraud, fake KYC/account-block messages, OTP/PIN/credential theft, courier/delivery fraud, job/loan scams, impersonation and digital-arrest threats. Do not hard-code brittle stereotypes or claim coverage without evidence.
- **Multilingual ambition:** English, Hindi and Telugu, including common Romanized/code-mixed forms where feasible. This is a target, not a currently verified capability. Evaluate each language and script separately.
- **Uncertainty over false confidence:** distinguish spam from scams; don't label legitimate bank alerts, OTPs, delivery updates or government notices as scams merely because they contain URLs, urgency or numbers. Provide an uncertainty state.
- **Small-device engineering:** target modest Android phones, CPU inference and a practical APK/model footprint. Treat the existing size, RAM and latency targets as requirements to measure—not achieved results.
- **No unsupported claims:** a build, model load, feature extraction pass or benchmark is not scam detection.

## 2. What exists today — actual state, not the aspiration

The current repository is a **Flutter Android feasibility spike / ONNX Runtime benchmark shell**, not the finished detector.

Verified implementation facts from the current branch files:
- Flutter Android app; `pubspec.yaml` package name is still `scam_detector`. The CI workflow sets the launcher display label to **Nocap AI**.
- ONNX Runtime is used to load a generated, quantized model and measure runtime behavior.
- `scripts/make_model.py` generates a generic multilingual DistilBERT-based ONNX feature-extraction benchmark artifact.
- The model metadata explicitly says `"classification_head": false`.
- The benchmark uses fixed synthetic token IDs. It does not represent a real incoming user message.
- There is no production tokenizer-to-classifier pipeline, no trained scam-specific classification head, no calibrated Scam/Suspicious/Safe verdict and no validated end-to-end detection quality.
- OCR, share-sheet ingestion, real SMS/WhatsApp ingestion, multilingual verdict quality, local explanations, and privacy behavior have not been implemented/validated as product features.
- Physical-device installation, inference latency and peak RAM are not yet verified. CI-generated measurements/artifact sizes must not be described as real-device measurements.

**Current product status: NOT READY.** Do not tell users to trust this app with real messages or make safety decisions from its current output.

## 3. Existing codebase and technical direction

Current code/CI evidence points to Flutter + ONNX Runtime Mobile. The key files include:

- `lib/main.dart` — feasibility app UI.
- `lib/measurement.dart` — ONNX session/runtime measurement path.
- `scripts/make_model.py` — benchmark model generation.
- `assets/models/` — model artifact/metadata generated by CI; verify tracked/ignored status and exact files locally.
- `pubspec.yaml` — Flutter dependencies.
- `.github/workflows/build-apk.yml` — Python tests, Flutter analysis/tests, APK build and debug release publishing.
- `scripts/data/` — dataset download and preparation scripts.
- `dataset_sources.json` — source allow-list/status register.
- `tests/test_data_pipeline.py` — fixture-based Python tests.
- `docs/TRAINING_DATA_SOURCES.md` and `docs/DATA_PIPELINE.md` — source research and pipeline contract.
- `reports/latest.md` — engineering report.

### Architecture conflict to resolve deliberately

`ARCHITECTURE_PLAN.md` contains an older WebView/TWA + ONNX Runtime Web proposal and many future-looking targets. The actual implementation and CI are Flutter + native ONNX Runtime. Do not blindly implement the old TWA plan or silently rewrite architecture.

Before model/mobile integration, compare:
- actual Flutter implementation and package support;
- Android ONNX Runtime Mobile compatibility;
- tokenizer/model export compatibility;
- low-end device RAM, latency, APK/model size and offline behavior;
- OCR and language support;
- long-term maintainability.

Record an explicit architecture decision (ADR) based on evidence before any large architecture change. Until then, treat Flutter + ONNX Runtime Mobile as the current implementation, not an irrevocable final architecture.

## 4. Development history and why the current work matters

The project intentionally started with a feasibility spike instead of pretending the complete detector already existed. It established a CI-built Android shell and measured whether ONNX Runtime/model loading could work in the intended mobile environment.

Then the work moved to data provenance because a classifier is only useful if its training/evaluation labels are trustworthy:
- UCI SMS Spam Collection was added as the first explicit, downloadable baseline source. It has `ham` and `spam`; map `ham → safe`, `spam → spam`. Spam is not equivalent to scam/phishing.
- A source register was created so unknown or weakly licensed data is not silently ingested.
- A standard-library-only downloader and parser, SHA-256 manifest, deterministic preparation logic and five fixture tests were added.
- Broader research found Scam Shield SMS v2.0 as a higher-value candidate with `safe`, `spam`, `scam` labels and publisher-supplied splits, but it combines component sources with separate licence/provenance terms. The top-level dataset card licence is not blanket permission for every row.
- Enron-derived rows are explicitly excluded pending a separate rights review. Unknown source values must fail closed.
- A synthetic Indian multilingual dataset was identified, but it is not approved for ingestion until the generation-provider terms and provenance are resolved. Synthetic samples must never be used as real-world validation/test evidence.

The immediate work is therefore **finish the auditable dataset ingestion foundation before training**. Training a classifier before provenance, split integrity and leakage controls are settled would create misleading metrics.

## 5. Verified GitHub state at last check

- Repository: https://github.com/D8v1d777/nocap-ai
- Active branch: `fix/benchmark-integrity-disclosure`
- Draft PR #2: https://github.com/D8v1d777/nocap-ai/pull/2
- Last verified PR head: `fd1a7313518aa1eb49d6012ed6a79f7dfd8f1e18` (re-fetch live head)
- PR base/main SHA: `f856986d71dbca97a84fcb7c187a29cba86866f5` (re-fetch)
- PR #2 is open and draft, not merged.
- PR #1 and PR #2 must not be merged without the user's explicit approval.
- No push, commit or merge to `main` is authorised.
- CI run #36: https://github.com/D8v1d777/nocap-ai/actions/runs/47830415210
- Run #36 completed successfully on executable-code SHA `8617cf19bf5e4590855cc6ea858942d7b3686e4b`. It passed five Python data-pipeline tests, Flutter analysis/tests, debug APK build and artifact/release publishing. Later commits through the last verified PR head were documentation-only. Re-check the latest run for the current PR head before relying on CI.
- A CI debug APK is a feasibility build, not a production detector release. Do not ask the user to install every intermediate build.

## 6. Data pipeline state and immediate next work

### Already implemented

- `dataset_sources.json`: UCI source approved; other candidates are manual-review-only.
- `scripts/data/download_datasets.py`: UCI ZIP download with explicit `--accept-license`, HTTPS checks, byte limit, expected archive member and SHA-256 manifest.
- `scripts/data/prepare_dataset.py`: UCI TSV parsing, label semantics and deterministic exact-duplicate grouping/splitting.
- `tests/test_data_pipeline.py`: five local fixture tests; CI runs them without downloading corpora.
- `docs/DATA_PIPELINE.md`: usage and current limitations.
- `.training-data/` is intended for ignored raw/processed corpora; verify `.gitignore` locally before writing data.

### Not yet completed

- No verified full corpus has been downloaded and prepared for training as part of this current stage.
- No Scam Shield CSV ingestion implementation exists yet.
- No model has been trained.
- No scam classifier or model-quality evaluation exists.

### Current task: DATA-INGEST-02 — Scam Shield SMS v2.0

Active detailed plan:
`docs/superpowers/plans/2026-12-07-scam-shield-sms-ingestion.md`

Execution brief:
`docs/CLAUDE_CODE_NEXT_TASK.md`

Required sequence:
1. Verify the live dataset card, pinned revision, exact CSV files/headers, split semantics, row-level source values and source-level licence/attribution.
2. Keep any source with unresolved rights excluded. Do not enable the whole corpus merely because the card says CC BY 4.0. Exclude `source == "enron"`; unknown sources fail closed.
3. Implement bounded HTTPS downloads for pinned `train.csv`, `val.csv`, `test.csv` with byte limits and per-file SHA-256 manifests.
4. Parse with Python's CSV module; preserve label, source, origin, channel, family and publisher split.
5. Preserve `safe`, `spam`, `scam` as distinct labels. Do not collapse spam into scam.
6. Keep written/synthetic-origin messages in train only; never evaluation.
7. Reject exact-text and family/template leakage across splits. Never silently reshuffle publisher splits.
8. Add small local fixtures for all behavior; tests must not download the full dataset.
9. Preserve the existing UCI path and tests.
10. Update the work tracker/report with evidence, run tests, inspect diff and verify CI on the final executable-code SHA.

Do not begin classifier training in this task. If the rights audit cannot approve a defensible subset, record the exact blocker and leave automated ingestion disabled.

## 7. Roadmap after data ingestion

These are future stages, not current capabilities:

### Stage A — Data trust and reproducibility
- Finish DATA-INGEST-02.
- Produce source-aware data card, class/source/channel/origin/split counts, licence attribution and hash manifests.
- Add PII/sensitive-content review, near-duplicate/campaign grouping, split leakage checks and dataset versioning.
- Obtain real, lawfully usable Indian-language samples. Do not use synthetic-only data to claim real-world performance.

### Stage B — Honest baseline classifier
- Train a simple TF-IDF + Logistic Regression baseline first.
- Preserve validation and a frozen test set; use validation for model/threshold selection only.
- Report precision, recall, F1, PR-AUC, confusion matrix, false-positive rate and calibration; break down by source, language, origin and channel.
- Include hard benign examples (realistic OTPs, bank alerts, UPI receipts, delivery messages, government notices and personal messages).
- Treat the UCI ham/spam dataset as a spam baseline, not scam ground truth.

### Stage C — Model selection and mobile packaging
- Compare a compact multilingual transformer only if it materially improves held-out results and fits target-device limits.
- Train a real classification head, save matching tokenizer/config/model revision and record hashes, seeds, hyperparameters and dataset manifest.
- Export to ONNX; verify numerical parity against the reference model and test edge cases, Unicode and long/short inputs.
- Quantize only after a measured quality/latency/size comparison.

### Stage D — App integration
- Build the actual message input pipeline and tokenizer.
- Integrate the trained classifier into Flutter/ONNX only after model contract and architecture are clear.
- Add paste/share input, safe screenshot OCR, local explanation templates and uncertainty-aware verdicts.
- Keep all message processing local by default. Do not add telemetry/content upload.
- Test no-network behavior and verify no sensitive content appears in logs/crash reports.

### Stage E — Validation and release
- Test on a low-end physical Android device: install/upgrade/uninstall, cold start, model load, representative inference, OCR, memory, storage, latency, thermal/battery behavior and offline operation.
- Measure peak RAM, APK/model footprint and latency on device, not CI.
- Security/privacy review, accessibility, multilingual review and adversarial false-positive/false-negative analysis.
- Release only after acceptance criteria pass and the user explicitly approves release/merge.

## 8. Roles and collaboration

### Claude Code — implementation engineer
- Work in the repository environment: inspect source, edit code, run Python/Flutter/Android commands, train/evaluate models when the stage allows, profile and debug.
- Follow test-first engineering and report exact commands/output, not just claims.
- Update `docs/WORK_TRACKER.md` after every meaningful action, test, decision, blocker and commit.
- Leave a clean, reviewable branch and a complete checkpoint before ending/context limits.

### ChatGPT — planning/research/repository oversight
- Maintain the project roadmap and work tracker; research sources/licences; review implementation diffs and CI evidence; prepare bounded tasks; identify unsupported claims and regressions.
- Independently verify repository state and results where connected tools permit.
- Do not pretend to have executed local device commands or tests that only Claude Code can run.

### User
- Makes product/architecture and consequential release decisions.
- Should not be burdened with repetitive downloads or experimental QA. Ask for device interaction only when a physical-device check cannot be replaced by automation and the result is necessary for release acceptance.
- No merge to `main` or production release without explicit approval.

## 9. Mandatory continuity protocol for this fresh session

1. Read `CLAUDE.md`, this brief, `docs/WORK_TRACKER.md`, the active plan and `docs/CLAUDE_CODE_NEXT_TASK.md`.
2. Inspect local repository root, branch, worktree and latest commits. Run `git fetch origin` only if network access is available.
3. If the local branch is already `fix/benchmark-integrity-disclosure` and the worktree is clean, compare with `origin/fix/benchmark-integrity-disclosure` and fast-forward only (`git pull --ff-only`). Never reset or force-push. If the branch/worktree differs or has uncommitted changes, stop and explain the exact safe recovery commands; do not discard user work.
4. Re-fetch the live PR head and compare it with the local branch. Do not rely on the historical SHA in this brief.
5. First, explain back to the user (briefly) the product goal, what exists today, what is not built, the current branch/task, and what you will do next. This is a comprehension check, not a request for the user to repeat context.
6. Then resume DATA-INGEST-02 from Task 1 of the active plan. Do not restart completed UCI work or invent progress. Do not begin classifier training.
7. Keep the tracker and report current throughout execution.

## 10. Definition of Version 1

V1 is not "an APK that builds". V1 requires all of the following, demonstrated with evidence:

- A genuine trained scam-risk classifier with traceable lawful training/evaluation data.
- Reliable, calibrated Scam / Suspicious / Likely-safe decisions with a meaningful uncertainty state.
- Held-out evaluation that measures false positives and false negatives across relevant languages and message categories.
- A real on-device input-to-verdict path (paste/share and screenshot OCR only if each is actually implemented and validated).
- Offline inference and local processing verified by network inspection/tests.
- Clear explanations and safe next steps that do not create a false guarantee.
- Acceptable performance, memory, storage and install/upgrade behavior on target low-end Android hardware.
- Privacy/security, accessibility and language-quality checks.
- Reproducible build, signed release process, model/data provenance, release notes and rollback path.
- Explicit user approval before merge/release.

Until those gates are met, describe the project as a feasibility spike or development build, not a completed scam detector.
