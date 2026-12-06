# Production Readiness Criteria

Status starts at **NOT READY**. Every mandatory criterion needs evidence tied to a commit and environment. A checkbox without evidence is not a pass.

## P0 — Build and runtime
- [ ] One architecture is selected and documented; README, CI, source tree and build instructions agree.
- [ ] Clean checkout can resolve dependencies and build the intended Android artifact in CI.
- [ ] App launches on supported Android versions; no crash, blank screen, hidden fatal error or placeholder-only core flow.
- [ ] Release artifact is generated, installable, versioned and inspected; debug build alone does not qualify.
- [ ] CI covers all relevant source/configuration paths and reports actionable failures.

## P0 — Detection correctness and user safety
- [ ] Actual inference path is connected end-to-end if ML is claimed; model, tokenizer, labels and preprocessing are versioned and integrity-checked.
- [ ] Rules-only fallback is explicitly identified as rules-only and never represented as model inference.
- [ ] Dataset provenance, license, consent, deduplication, label policy and language annotation are documented.
- [ ] Evaluation set is held out from training/tuning; no fabricated or synthetic samples are described as real human messages.
- [ ] Precision, recall, F1, confusion matrix and false-positive rate are reported per class and per language with sample counts and confidence intervals where appropriate.
- [ ] Thresholds are justified for the intended harm profile; unsafe false-safe outcomes are analyzed.
- [ ] User-facing copy explains uncertainty and gives safe verification steps; no guarantee of legitimacy or fraud-free status.

## P0 — Privacy and security
- [ ] Static and runtime review finds no message/screenshot transmission, telemetry or analytics in the core path.
- [ ] Offline behavior is verified with network disabled, including first-run behavior and all required assets.
- [ ] No secrets, private user messages or identifying test data are committed or logged.
- [ ] Dependencies, licenses, Android permissions, exported components, storage and backup behavior are reviewed.
- [ ] Privacy policy accurately describes actual data flows, retention, permissions and third-party components.

## P1 — Language and OCR
- [ ] English, Hindi and Telugu are independently evaluated on representative, human-reviewed samples.
- [ ] Script handling includes Unicode normalization, transliteration/code-mixing cases and malformed input.
- [ ] Screenshot OCR is integrated only with required language assets, error handling and per-language quality measurements.
- [ ] OCR uncertainty and extraction failures are visible; uncertain OCR must not silently produce a confident safe verdict.

## P1 — Performance and device compatibility
- [ ] Model/app/download sizes are measured from actual release artifacts.
- [ ] Cold/warm load, end-to-end inference latency and peak memory are measured on physical target devices.
- [ ] Low-memory, low-storage, thermal and long-message behavior are tested.
- [ ] Results include device model, Android version, RAM, build SHA, test protocol, sample count and raw output.
- [ ] No randomized or estimated benchmark values are reported as measurements.

## P1 — UX, accessibility and reliability
- [ ] Core flow is usable without network and without account creation.
- [ ] Accessibility review covers contrast, scaling, screen readers, focus order and touch target sizes.
- [ ] Empty, malformed, very long, mixed-language and unsupported inputs are handled safely.
- [ ] Loading, model unavailable, OCR failure and low-resource fallback states are explicit.
- [ ] Crash/error handling does not expose message contents or sensitive data.

## P2 — Release operations
- [ ] Versioning, signing, artifact provenance and release notes are documented.
- [ ] Installation/update/uninstall paths are tested.
- [ ] Known limitations and supported devices/languages are published accurately.
- [ ] Rollback/revocation plan exists for a defective release or model.
- [ ] Independent review findings are resolved or explicitly accepted by the human owner.
- [ ] Release approval is recorded by the human owner.

## Evidence format
For each item, record: criterion ID, PASS/FAIL/BLOCKED/NOT RUN, commit SHA, environment/device, exact command or procedure, result/artifact link, date, and limitations.

A release candidate requires all P0 and applicable P1 criteria to pass. Production-ready additionally requires P2 operational criteria and explicit human release approval. A blocked external requirement cannot be relabelled as passed.
