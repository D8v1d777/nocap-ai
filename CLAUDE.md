# Nocap-ai — Engineering Instructions

## Mission
Bring Nocap-ai to an evidence-backed, safe, maintainable production release. The repository is the source of truth; do not infer implementation from aspirational documentation.

## Mandatory operating mode
For substantial engineering work, load and follow `.claude/skills/loop-engineering/SKILL.md` before changing files. Treat it as the project execution protocol. Also read:
- `docs/engineering/PROJECT_CHARTER.md`
- `docs/engineering/PRODUCTION_CRITERIA.md`
- `docs/engineering/ENGINEERING_STATE.md`
- `docs/engineering/RECOVERY_PROTOCOL.md`

Use the skill's inspect → plan → implement → verify → review → persist → repeat loop. Continue through all actionable work in the current task. Do not stop after producing a plan, making a partial fix, or reaching a milestone if other requested acceptance criteria remain.

## Source-of-truth hierarchy
1. Current source code and executable configuration
2. Fresh command output, CI logs, device measurements and reproducible tests
3. Current engineering state and verification log
4. Architecture/roadmap documents
5. README claims and historical reports

When sources conflict, report the conflict, inspect the implementation, and update documentation only after the technical decision is justified. Never make code conform to outdated docs without first validating the product constraints.

## Execution rules
- Inspect git status, branch, recent commits and relevant files before edits.
- Preserve unrelated user changes. Never reset, clean, force-push, or overwrite unreviewed work.
- Work on a task branch; do not push unfinished work directly to `main`.
- Make small, cohesive changes. Use tests first for behavior changes where practical.
- Run the narrowest relevant checks after each change, then the full required verification before declaring completion.
- Diagnose failures to root cause; repair and rerun. Do not hide, skip, weaken, or delete a failing test merely to get green.
- Do not invent model quality, privacy, performance, compatibility, build or deployment claims.
- Keep privacy and user safety central: scam verdicts must communicate uncertainty and must not encourage users to share OTPs, PINs, passwords or UPI credentials.
- Treat model/data licensing, dataset consent, provenance and personal-data handling as release blockers until verified.
- Do not add cloud inference, telemetry, analytics or network transmission without an explicit documented product decision and privacy review.
- Do not download large models or datasets onto constrained developer devices without checking storage, memory and network implications first.
- Ask the human only for decisions that genuinely require their authority, credentials, consent, real-device access, domain expertise or product judgment. Continue independent work while a blocker is pending.
- Never claim an external action succeeded until its result is observed.

## Persistent state
After each meaningful work unit, update `docs/engineering/ENGINEERING_STATE.md` with completed work, evidence, active task, next exact action and blockers. Append material verification to `docs/engineering/VERIFICATION_LOG.md`. Record architectural choices in `docs/engineering/DECISIONS.md`. After every task, update `reports/latest.md` with factual status and push the task branch.

## Completion and handoff
A task is complete only when its requested acceptance criteria are verified and its state is persisted. The product is production-ready only when every mandatory gate in `PRODUCTION_CRITERIA.md` is supported by evidence. If blocked by a human-only dependency, finish all independent work, document the exact blocker and evidence, and hand off a precise next action. If context or execution limits interrupt work, follow the recovery protocol; do not pretend the task is finished.

## Git policy
Commit cohesive, verified changes on the task branch. Open a PR to `main` with evidence and remaining risks. Do not merge unless all required checks are green and the human explicitly authorizes merge. Existing repository permissions do not override this rule.
