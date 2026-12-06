# Loop Engineering Rollout Plan

## Goal
Establish durable Claude Code operating instructions, then use them to remediate Nocap-ai through small verified increments until every production gate is passed or a genuine external blocker is documented.

## Work packages
1. **Protocol foundation** — project instructions, skill, charter, production gates, state, decisions, recovery and verification log.
2. **Repository truth** — revalidate source tree, CI, dependencies, current failures and claims.
3. **Architecture decision** — compare current Flutter implementation with documented TWA/PWA plan; select based on constraints and evidence; update architecture docs consistently.
4. **Build recovery** — clean dependency resolution, static analysis, tests and repeatable Android artifact.
5. **Detection correctness** — implement/test real inference or explicitly scoped rules-only mode; no fake model loading or simulated predictions.
6. **Data and evaluation** — provenance, licensing, annotation, held-out test set, per-language metrics and reproducible scripts.
7. **Privacy/offline** — inspect all network paths, permissions, storage, logs and behavior with network disabled.
8. **Language/OCR** — validate language support independently; add screenshot OCR only with real quality and failure handling.
9. **Device/performance** — measure artifact size, latency, memory and stability on physical devices.
10. **Release readiness** — accessibility, security, signing, installation/update, release notes, rollback and human approval.

## Execution contract
- Each package has a short plan, testable acceptance criteria and a checkpoint.
- Work on a task branch and keep diffs reviewable.
- Do not mark a package complete while any required check is missing.
- Continue to the next package automatically when current acceptance criteria pass.
- Human-only tasks remain explicit blockers; finish independent tasks while awaiting them.
- The product must not be called production-ready until `PRODUCTION_CRITERIA.md` is fully satisfied.
