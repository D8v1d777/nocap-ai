# Claude Code — Next Continuation Brief

**Current task:** P0 model/tokenizer inference safety gate  
**Approved by owner:** 2026-12-09  
**Repository:** https://github.com/D8v1d777/nocap-ai  
**Required branch:** `fix/benchmark-integrity-disclosure`  
**Draft PR:** https://github.com/D8v1d777/nocap-ai/pull/2

## Product and safety context

Nocap AI is intended to become an offline scam-message assessment app for Indian users. The existing ONNX artifact is only a multilingual DistilBERT feature extractor. It has no scam-classification head and must not produce Scam / Suspicious / Safe verdicts. The current classifier path is therefore designed to fail closed until a genuine trained classifier is exported with matching metadata and tokenizer.

Read `CLAUDE.md`, `docs/PROJECT_BRIEF_FOR_CLAUDE.md`, `docs/WORK_TRACKER.md`, and `reports/CLAUDE_HANDOFF.md` before every continuation. Verify live branch/PR state and the latest Actions run; do not infer state from chat.

## P0 task

Complete and verify the owner-approved correction of the inference/model/tokenizer contract.

### Implemented on the current branch (verify live Git state)

- `lib/tokenizer.dart` now implements cased BERT WordPiece using line-ordered `vocab.txt`, not byte-level BPE.
- `ClassifierService` requires explicit text-classification metadata, ordered labels `safe, spam, scam`, exact input/output names, output shape [1,3], cased WordPiece declaration, and model/vocabulary SHA-256 hashes.
- The generic feature-extraction model is no longer aliased to `model.onnx`; the app points to a distinct future classifier artifact and clearly reports that a verified detector model is unavailable.
- `scripts/make_model.py` exports the actual upstream tokenizer vocabulary and produces Hugging Face token-ID/attention-mask reference fixtures for multilingual and code-mixed cases.
- Tests cover WordPiece basics, classifier-contract rejection, and the non-destructive protection decision policy.

### Acceptance criteria still required

1. Run `flutter analyze --no-fatal-infos --no-fatal-warnings` and `flutter test` on the current head.
2. The generated parity fixture comparison must run (not skip in CI) and match Hugging Face token IDs and attention masks for every fixture. Fix implementation differences based on test evidence; do not weaken or remove the parity assertions.
3. Confirm the benchmark model is rejected as a classifier and model/vocab hash mismatches fail closed.
4. Confirm app startup presents “verified detection model unavailable” rather than fabricated predictions when the real classifier artifact is absent.
5. Run the Android debug build. If Maven/Gradle dependency fetching fails with 429, document the external failure separately from source compilation.
6. Record exact CI run IDs/URLs, tested commit SHA, pass/fail counts and limitations in `docs/WORK_TRACKER.md`, `reports/latest.md` and this handoff ledger.

Do not claim that the new tokenizer is production-compatible until the upstream parity test passes.

## Background protection research and product decision

Owner also requested always-on message protection and asked for scientific research and false-positive safeguards. Research and design are documented in `docs/NOCAP_GUARD_BACKGROUND_RESEARCH.md`; tracking issue: https://github.com/D8v1d777/nocap-ai/issues/4.

Decision:
- Prefer optional, user-enabled Android `NotificationListenerService` event callbacks over polling every 15 minutes. WorkManager periodic work has a 15-minute minimum, but scheduling can be delayed by Doze and constraints.
- Notification access only exposes content Android makes available in notifications; it does not provide full SMS/WhatsApp databases or hidden/truncated previews.
- Do not become the default SMS app in the first background version; direct SMS Provider and privileged SMS delivery access require the default SMS role, with Google Play permission-policy restrictions.
- Use a Nocap-owned “shadow quarantine” / local review queue. Never delete, move, block, hide or auto-dismiss an original source SMS/chat/notification.
- Banking/payment, OTP/authentication, insurance, government, utilities, healthcare and essential-service alerts must remain in the source app. Suspicious content can still trigger a warning; these categories are not blanket safe allowlists.
- If classifier/calibration is unavailable, notification content is missing, or confidence is insufficient, use Not Assessed / Needs Review. Never say Safe by default.
- The current `lib/protection_policy.dart` is only a non-destructive decision model; it is not yet a persistent queue or native notification-listener implementation.
- Next background task after P0 is G1 native notification intake in observation-only mode, then a local review queue, then shadow evaluation and device/battery/privacy gates.

## Approval boundaries

- Owner explicitly approved P0 inference and tokenizer corrections and the research/design direction for background protection.
- **Not approved:** full-corpus downloads and training, hyperparameter tuning, final test-set evaluation, replacing the benchmark model with an unvalidated classifier, enabling irreversible source-message actions, or production release.
- No user message deletion, notification cancellation, sender blocking, call/link opening, or replies under any automatic path.
- Never claim 15-minute scheduling is exact or that Nocap scans every message on a device.

## Git and release constraints

- Work only on `fix/benchmark-integrity-disclosure`.
- Never modify or push to `main`; never merge PR #1 or PR #2; keep PR #2 in draft.
- Never force-push, reset hard, clean, delete unfamiliar files, or overwrite user work.
- Do not commit model weights, downloaded corpora, private messages or secrets.
- CI's existing Bengali evaluation-corpus download is part of the existing workflow; do not add new data downloads or training stages in this task.
- Update the tracker and handoff after each meaningful verification cycle. Distinguish CI success from device validation and model quality.
