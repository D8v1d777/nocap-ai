# Engineering State

> Persistent checkpoint. Reconcile this file with current git state and fresh CI before relying on it.

## Overall status
**NOT READY — engineering system initialized; product remediation not yet started.**

## Known baseline (revalidate first)
- Repository has contradictory product architecture documentation: README/docs describe TWA + browser/WASM inference; Android source and CI are Flutter-based.
- Previous audit found CI dependency resolution failing on `onnxruntime: ^0.5.0`; check the latest workflow and package registry before changing the version.
- Previous audit found benchmark/evaluation code that may report simulated/randomized values rather than real model/device measurements. Inspect current scripts before trusting reports.
- Existing feasibility report explicitly labels several measurements as estimated/pending; preserve that distinction.
- No production-readiness claim is supported by this checkpoint.

## Current phase
Phase 0 — Repository truth and architecture reconciliation.

## Priority queue
1. Re-read current HEAD, git status, recent CI runs and dependency manifests. Confirm which findings remain current.
2. Reconcile Flutter vs TWA/PWA architecture with the actual user-facing app, build workflow, resource budget and existing code. Record one architecture decision before broad implementation.
3. Restore a reproducible clean CI build and installable Android artifact.
4. Trace and implement a real detection pipeline (preprocessing/tokenization → model inference and/or explicitly separated rules → calibrated verdict/explanation).
5. Replace simulated evaluation/benchmark paths with deterministic, honest measurements and held-out evaluation.
6. Establish dataset provenance, licensing, consent, annotation and multilingual validation.
7. Verify offline/privacy behavior and screenshot OCR only if in product scope.
8. Run device, accessibility, security, release and rollback validation.

## Latest checkpoint
- Work: Added persistent loop-engineering instructions and production gates on branch `chore/loop-engineering-system`.
- Files fetched successfully from the branch after writes: CLAUDE.md, loop-engineering skill, charter, production criteria, state, decisions, verification log, recovery protocol, implementation plan and latest report.
- Latest verified content commit before this checkpoint update: `5fae08abd404a89ac79e1403af2cdb9e24e7d15b`.
- Product implementation: Not started by this task.
- App tests/build: NOT RUN — documentation-only change.
- Skill runtime: NOT YET TESTED inside a live Claude Code Opus 5.5 session.

## Active task
Open a draft PR for the loop-engineering system and verify the PR head/files. Do not merge.

## Next exact action
Create a draft PR from `chore/loop-engineering-system` into `main`. Then inspect its changed-file list and latest commit. After review, begin Phase 0 repository-truth reconciliation using the new skill.

## Blockers
- Physical-device performance and offline tests require Android hardware.
- Dataset provenance/consent and language annotation may require human review.
- Public release/signing and production approval require the repository owner.
