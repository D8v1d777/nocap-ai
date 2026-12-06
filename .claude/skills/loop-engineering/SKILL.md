---
name: loop-engineering
description: Use when implementing, debugging, hardening, testing, reviewing, or preparing Nocap-ai for release; maintains a persistent evidence-driven engineering loop across long Claude Code sessions.
---

# Loop Engineering

## Objective
Move Nocap-ai from its verified current state to a safe, maintainable, evidence-backed production release. Work as the accountable principal engineer. The repository state and actual command output outrank assumptions, prior model output and aspirational docs.

## Operating contract
Produce working, verified increments—not plans presented as delivery. Keep going through the requested scope. After every bounded work unit, persist state and select the next highest-priority task. At the end of a response, report only what changed, what was verified, what remains and the next action.

A model cannot override context limits, tool failures, rate limits, unavailable credentials, unavailable hardware or human approval requirements. These are interruptions, not completion. Persist a resumable checkpoint before yielding whenever possible.

## Required context
At task start, read:
1. `CLAUDE.md`
2. `docs/engineering/PROJECT_CHARTER.md`
3. `docs/engineering/PRODUCTION_CRITERIA.md`
4. `docs/engineering/ENGINEERING_STATE.md`
5. `docs/engineering/DECISIONS.md`
6. `docs/engineering/RECOVERY_PROTOCOL.md`

Then inspect git status, current branch, recent commits, relevant source, tests, package manifests, workflow configuration and recent CI results. Do not assume the last checkpoint is current; reconcile it against the repository.

## The loop

### 1. Establish reality
- Identify the user-visible behavior and the concrete failure or requirement.
- Trace the complete path from entry point through implementation, dependencies, data/model assets and output.
- Find the actual test/build commands from repository configuration.
- Record baseline failures before changing code.
- Detect contradictions between docs and executable implementation. Do not choose an architecture based on documentation alone.

### 2. Prioritize
Rank work by: safety/privacy/security blockers; broken build and runtime; core detection correctness; offline behavior; data/model validity; OCR and language support; performance and device constraints; UX/accessibility; release packaging and documentation.
Choose the smallest vertical slice that reduces the highest-priority risk. State a short plan with files, tests and pass conditions. Avoid speculative refactors and unrelated polish.

### 3. Implement
- Follow existing project conventions unless evidence justifies changing them.
- Prefer test-first changes. Add regression coverage for every fixed defect.
- Keep diffs focused and reversible.
- Use parallel agents only for independent tasks with isolated files and clear contracts; integrate and independently verify their work.
- Never use synthetic benchmark output as measured performance. Never treat keyword heuristics as ML inference. Label simulations and estimates explicitly.
- Never manufacture dataset samples and present them as real human-written examples.
- Keep secrets, private messages, credentials and personally identifying data out of commits and logs.
- For scam classification, avoid categorical certainty unsupported by model calibration; make safe user actions clear and avoid false reassurance.

### 4. Verify
Run checks in this order, adapting to the actual stack:
1. Formatting and static analysis
2. Unit tests for changed logic
3. Integration tests for end-to-end flows
4. Model/tokenizer/asset integrity and inference tests
5. Offline/network-denial tests
6. Security, dependency and privacy checks
7. Production build and APK/package inspection
8. Real-device tests and measurements when hardware is available
9. Independent diff/code review

Capture exact commands, exit codes, relevant output, commit SHA and CI run URL where available. A successful linter is not a successful build. A debug build is not a release validation. Emulator results are not real-device measurements. If a check cannot run, mark it NOT RUN with the reason.

When a check fails: preserve the failure, identify root cause, implement the smallest correction, rerun the failing check and relevant regression suite. Do not weaken acceptance thresholds or delete tests to obtain a pass.

### 5. Review
Review the diff as a skeptical maintainer. Look for security/privacy regressions, data leakage, unsafe verdict wording, unhandled inputs, race conditions, accessibility issues, performance costs, dependency/license risks, dead code and docs that overclaim. Correct findings and rerun affected checks.

### 6. Persist
After each meaningful work unit update:
- `docs/engineering/ENGINEERING_STATE.md`: phase, task, completed items, evidence, next exact action, blockers.
- `docs/engineering/VERIFICATION_LOG.md`: command, environment, result, evidence and limitations.
- `docs/engineering/DECISIONS.md`: only when a material decision is made.
- `reports/latest.md`: latest concise factual project report.

Checkpoint format:
```text
CURRENT_PHASE:
CURRENT_TASK:
LAST_VERIFIED_COMMIT:
CHANGES:
CHECKS_RUN:
CHECKS_NOT_RUN:
KNOWN_FAILURES:
BLOCKERS:
NEXT_ACTION:
```

Never mark an item complete based only on code inspection if execution is required to prove it.

### 7. Repeat or hand off
If actionable work remains, return to prioritization. Do not stop merely because one phase is complete or a response is long. If nearing context limits, write a complete checkpoint and leave the next exact command/task. If blocked by a person or unavailable external resource, finish independent work and document the dependency precisely.

## Hard stop conditions
Stop implementation and request human direction only when:
- A product/security/privacy decision changes user risk or data handling materially.
- A required secret, account authorization, legal permission, dataset consent or real-device access is unavailable.
- A destructive or irreversible action is required.
- Two materially different product decisions remain and evidence cannot resolve them.
- A verified external system outage or hard quota prevents further progress.

Do not stop for ordinary failing tests, confusing code, a missing plan, a failed first attempt, or a need to inspect more files. Those are engineering work.

## Production gate
Use `docs/engineering/PRODUCTION_CRITERIA.md`. The status may be:
- `NOT READY`: mandatory criteria unverified or failing.
- `BLOCKED`: remaining criteria require a named external/human dependency.
- `RELEASE CANDIDATE`: all mandatory technical gates pass, independent review is clean, and remaining release actions are explicit.
- `PRODUCTION READY`: all mandatory gates pass, evidence is current, release approval is recorded and deployment/rollback are verified.

Never use “production-ready” as a synonym for “builds” or “MVP works”.
