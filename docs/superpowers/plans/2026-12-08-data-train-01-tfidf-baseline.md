# DATA-TRAIN-01: TF-IDF + Logistic Regression Baseline with Leakage-Safe Evaluation

> **For agentic workers:** Implement this plan task-by-task using the repository's test-first workflow. If the `superpowers:executing-plans` and `superpowers:test-driven-development` skills are installed in the Claude Code environment, invoke them.

**Goal:** Train a reproducible TF-IDF + Logistic Regression baseline on the Scam Shield SMS v2.0 corpus, evaluate with leakage-safe methodology, and produce a provenance-tracked model artifact. This is the first model training task after DATA-INGEST-02 data gate completion.

**Prerequisite:** DATA-INGEST-02 must be complete and committed (commit `97a304b` or later). The Scam Shield corpus must pass all data acceptance gates before training begins.

**Architecture:** Standard-library Python + scikit-learn (add to `requirements-data.txt`). No deep learning frameworks, no ONNX export, no Flutter integration in this task.

**Tech Stack:** Python 3.11, scikit-learn, numpy, scipy (add to requirements), `unittest`; GitHub Actions CI.

**Spec:** `docs/DATA_CARD.md`, `docs/DATA_PIPELINE.md`, `dataset_sources.json`, `docs/TRAINING_DATA_SOURCES.md`.

---

## Global Constraints

- Work only on `fix/benchmark-integrity-disclosure`; do not modify or push `main`, merge either PR, or force-push.
- DATA-INGEST-02 corpus must pass all acceptance gates before any training (see Data Acceptance Gates below).
- Train on `train` split only. Validate on `validation` split. Test on `test` split only once, after model selection is complete.
- Preserve label semantics: `safe`, `spam`, `scam` as three distinct classes. Do not collapse.
- Report per-class metrics and breakdowns by `source`, `origin`, `channel`.
- Keep model artifacts under `.training-data/models/` (git-ignored). Never commit model weights.
- CI tests must use local fixtures only; no network access, no corpus downloads in CI.
- Do not expand into transformer training, ONNX export, Flutter UI, or unrelated refactoring.

---

## Review Focus

- Data acceptance gates enforced before training starts (fail if any gate fails).
- No leakage: train/validation/test splits strictly separated; no feature fitting on validation/test.
- Per-class precision/recall/F1 for all three labels; confusion matrix; false-positive/false-negative analysis.
- Breakdowns by `source`, `origin` (real/translated/written), `channel` (sms/chat/email).
- Model artifact provenance: training commit, dataset manifest hash, vectorizer config, hyperparameters, random seed.
- Calibration assessment (reliability diagrams, ECE).
- Stop conditions documented and enforced.

---

## Data Acceptance Gates (Must Pass Before Training)

Run these checks on the downloaded/prepared corpus (`.training-data/processed/scam_shield_sms.jsonl` and `.summary.json`):

1. **Licence exclusion gate:** Enron rows excluded (0 rows with `source == "enron"` in processed output).
2. **Source provenance gate:** Only 8 allowed sources present (`imc2025`, `imc2025_translated`, `mishra_soni`, `ncsu`, `nazario`, `written`, `synthetic_v2`, `synthetic_safe`).
3. **Split integrity gate:** Publisher splits preserved exactly (no cross-split contamination verified by `group_id` and `family` checks in prepare step).
4. **Label integrity gate:** Three labels present (`safe`, `spam`, `scam`); no `phishing` or `uncertain` labels.
5. **Written/translated train-only gate:** `origin` in `["written", "translated"]` appears only in `split == "train"`.
6. **Class balance gate:** Report class counts per split; flag if any class < 5% in train or validation.
7. **Leakage gate:** Zero exact-text (`group_id`) or family collisions across splits (already enforced in prepare step; re-verify).

**Implementation:** Add a script `scripts/data/validate_dataset.py` that loads the processed JSONL and summary, runs all gates, exits non-zero on failure with clear message. Add fixture tests.

---

## Task 1: Add scikit-learn Dependency and Validation Script

**Files:**
- Create: `requirements-data.txt` (add `scikit-learn`, `numpy`, `scipy`)
- Create: `scripts/data/validate_dataset.py`
- Test: `tests/test_data_pipeline.py` (add validation tests)

**Steps:**

- [ ] Add `scikit-learn>=1.3.0`, `numpy>=1.24.0`, `scipy>=1.10.0` to `requirements-data.txt`.
- [ ] Implement `validate_dataset.py` with `DataGate` class that:
  - Loads processed JSONL and summary JSON
  - Runs all 7 acceptance gates above
  - Prints gate results (PASS/FAIL) with details
  - Exits 0 if all pass, 1 if any fail
- [ ] Add fixture tests for validation script (mock processed data with gate violations).
- [ ] Run tests: `python3 -m unittest discover -s tests -p 'test_*.py' -v`.

---

## Task 2: TF-IDF + Logistic Regression Training Script

**Files:**
- Create: `scripts/training/train_tfidf_lr.py`
- Create: `scripts/training/evaluate.py` (shared evaluation utilities)
- Test: `tests/test_training.py` (new test file)

**Steps:**

- [ ] Implement training script that:
  - Loads processed train split from `.training-data/processed/scam_shield_sms.jsonl`
  - Fits TF-IDF vectorizer on train texts only (configurable: n-gram range, max_features, min_df)
  - Trains Logistic Regression with multinomial loss (configurable: C, max_iter, class_weight, random_state)
  - Saves vectorizer and model to `.training-data/models/tfidf_lr/` with provenance metadata JSON
- [ ] Provenance metadata includes:
  - `training_commit`: git SHA of training code
  - `dataset_manifest_sha256`: SHA-256 of `.training-data/processed/scam_shield_sms.jsonl`
  - `dataset_summary_sha256`: SHA-256 of `.training-data/processed/scam_shield_sms.summary.json`
  - `vectorizer_config`: all TF-IDF parameters
  - `model_config`: all Logistic Regression parameters
  - `random_seed`: used for reproducibility
  - `train_timestamp_utc`: ISO timestamp
  - `labels`: list of class labels in model order
- [ ] Add fixture tests with tiny synthetic dataset (fixtures in `tests/fixtures/training/`).
- [ ] Run tests.

---

## Task 3: Leakage-Safe Evaluation with Per-Class Metrics

**Files:**
- Extend: `scripts/training/evaluate.py`
- Create: `scripts/training/evaluate_tfidf_lr.py` (evaluation entry point)
- Test: `tests/test_training.py`

**Steps:**

- [ ] Implement evaluation that:
  - Loads trained vectorizer + model from `.training-data/models/tfidf_lr/`
  - Loads validation and test splits from processed JSONL
  - Predicts on validation and test (separately)
  - Computes per-class precision, recall, F1, support for `safe`, `spam`, `scam`
  - Computes macro/micro/weighted averages
  - Computes confusion matrix (3x3)
  - Computes PR-AUC per class (one-vs-rest)
  - Computes calibration: reliability diagrams, Expected Calibration Error (ECE)
  - Breaks down metrics by `source`, `origin`, `channel` (subset evaluation)
  - Outputs structured JSON report to `.training-data/models/tfidf_lr/evaluation_report.json`
- [ ] False-positive/false-negative analysis:
  - List top false positives (safe→spam, safe→scam) with text snippets
  - List top false negatives (scam→safe, spam→safe) with text snippets
  - Flag any systematic patterns by source/origin/channel
- [ ] Add fixture tests with known predictions.
- [ ] Run tests.

---

## Task 4: Model Selection and Final Test Evaluation

**Files:**
- Extend: `scripts/training/evaluate_tfidf_lr.py`
- Modify: `scripts/training/train_tfidf_lr.py` (add hyperparameter search)

**Steps:**

- [ ] Add hyperparameter search (grid or random) over:
  - TF-IDF: `max_features` [5000, 10000, 20000], `ngram_range` [(1,1), (1,2)], `min_df` [1, 2, 5]
  - LR: `C` [0.1, 1.0, 10.0], `class_weight` [None, 'balanced']
- [ ] Select best model on validation split using macro F1.
- [ ] Re-train best config on train+validation combined (optional, document decision).
- [ ] **Final test evaluation:** Run best model on test split **exactly once**. Record all metrics.
- [ ] Save final model with `selected_on_validation: true`, `test_evaluated: true` in provenance.
- [ ] Document: no further tuning after test evaluation.

---

## Task 5: Documentation and CI Integration

**Files:**
- Create: `docs/MODEL_CARD_TFIDF_LR.md` (model card for this baseline)
- Modify: `docs/DATA_PIPELINE.md` (add training commands)
- Modify: `.github/workflows/build-apk.yml` (add training test step if feasible, or document manual run)
- Modify: `docs/WORK_TRACKER.md` (completion entry)
- Modify: `reports/latest.md` (completion entry)

**Steps:**

- [ ] Create model card with:
  - Model identity: TF-IDF + Logistic Regression baseline
  - Training data: Scam Shield SMS v2.0 (with data card reference)
  - Data acceptance gates results
  - Hyperparameters and selection method
  - Per-class metrics on validation and test
  - Confusion matrix
  - Calibration results
  - False-positive/false-negative analysis
  - Known limitations (English-only, no Hindi/Hinglish, synthetic train-only, etc.)
  - Provenance metadata
- [ ] Update `DATA_PIPELINE.md` with training/evaluation commands.
- [ ] Update WORK_TRACKER and reports with final commit SHA, test results, metrics.
- [ ] Run full test suite: `python3 -m unittest discover -s tests -p 'test_*.py' -v`.
- [ ] Commit and push (no force-push).

---

## Out of Scope

- Transformer training, distillation, or comparison (separate task).
- ONNX export or Flutter/ONNX integration.
- Hindi/Hinglish/multilingual evaluation (requires separate data ingestion).
- Production release or device testing.
- Any claim that this baseline is production-ready.

---

## Completion Criteria

This stage is complete only when:

1. All 7 data acceptance gates pass on the downloaded corpus.
2. TF-IDF + Logistic Regression trains without error on train split.
3. Validation evaluation produces per-class metrics, confusion matrix, calibration, breakdowns.
4. False-positive/false-negative analysis completed with text examples.
5. Hyperparameter selection done on validation; final test evaluation run exactly once.
6. Model artifact saved with full provenance under `.training-data/models/tfidf_lr/`.
7. Model card (`docs/MODEL_CARD_TFIDF_LR.md`) documents all results and limitations.
8. All fixture tests pass; CI runs without network access.
9. No data or model weights committed to Git.
10. Commit pushed to `origin/fix/benchmark-integrity-disclosure` with CI green.

If any data acceptance gate fails, the stage must end with explicit blocked status — do not train on invalid data.