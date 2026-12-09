# Nocap AI — Claude Code Working Agreement

## Authority and scope

- Follow the user's latest direct instructions first, then this file, then the current work tracker and task plan.
- The current authorised work branch is `fix/benchmark-integrity-disclosure`, associated with draft PR #2: https://github.com/D8v1d777/nocap-ai/pull/2.
- The user has **not** authorised merging PRs or changing `main`.

## Git safety rules

- Work only on `fix/benchmark-integrity-disclosure`. At session start, run `git status --short --branch` and `git branch --show-current`.
- If the branch is not `fix/benchmark-integrity-disclosure`, or the working tree contains unfamiliar/uncommitted changes, stop and report the exact state. Do not silently switch branches or discard work.
- Never commit to or push to `main`. Never merge PR #1 or PR #2. Keep PR #2 in draft unless the user explicitly says otherwise.
- Pushing ordinary, verified task commits to `origin/fix/benchmark-integrity-disclosure` is within the current task scope. Never force-push.
- Do not run `git reset --hard`, `git clean -fd`, delete branches, amend published commits, bypass hooks, or overwrite unfamiliar user work.
- Do not publish a production release or describe a debug APK as a product release. A CI-generated feasibility APK is not evidence of a working detector.

## Source of truth and continuity

Read these files before doing project work, in this order:

1. `docs/PROJECT_BRIEF_FOR_CLAUDE.md` — full product purpose, history, actual state, V1 definition and roadmap.
2. `docs/WORK_TRACKER.md` — current state, evidence, completed work, blockers and next action.
3. The active plan named in the tracker (currently `docs/superpowers/plans/2026-12-07-scam-shield-sms-ingestion.md`).
4. `docs/CLAUDE_CODE_NEXT_TASK.md` — the current execution brief.
5. `docs/TRAINING_DATA_SOURCES.md`, `dataset_sources.json`, and the relevant implementation/tests.

Do not rely on chat history as the project record. Git history, the tracker, the plan, tests and CI output are the durable record.

### Required checkpoint updates

- Treat `docs/WORK_TRACKER.md` as the canonical continuity file. Update its current status and append a dated work-log entry after each meaningful task, test cycle, decision, blocker or commit.
- Record: task ID, status, branch, starting/ending commit SHA, files changed, exact commands run, test counts/results, CI run URL/conclusion, decisions, unresolved risks and the next concrete action.
- Before context compaction, ending a session, or stopping because of a blocker, write a checkpoint that lets a fresh Claude Code session resume without asking the user to repeat context.
- Update `reports/latest.md` at meaningful milestones, but only with evidence actually observed. Keep the tracker and report consistent.
- Never mark a checkbox complete without the corresponding test or evidence.

## Product truth and data safety

- The current app is an ONNX Runtime feasibility benchmark. The bundled generic feature-extraction model is **not** a trained scam classifier. Do not claim that Nocap AI currently detects scams.
- No model training or detection-quality evaluation has been completed. Keep these limitations explicit until actual evidence changes them.
- Keep downloaded corpora, generated datasets, model weights and other large data under the ignored `.training-data/` or other documented ignored paths. Never commit raw personal messages, secrets, API keys, downloaded corpora or model weights.
- Treat licensing, attribution, privacy, provenance and train/validation/test leakage as release-blocking data-quality requirements. Fail closed on unknown sources, schemas, labels, origins or licence status.
- Preserve the distinction between `safe`, `spam`, `phishing`, `scam` and `uncertain`. Do not relabel generic spam as scam.
- Never train on validation or test rows. Keep publisher-provided splits intact unless a documented audit proves they are invalid and the user-approved plan explicitly permits a replacement.

## Engineering workflow

- Investigate the existing code and authoritative source material before proposing or changing implementation.
- For implementation and bug fixes, use test-driven development: write a focused failing test, run it to prove it fails for the intended reason, implement the smallest correct change, then run the focused and full relevant suites.
- Diagnose failures from full logs and root causes. Do not make speculative multi-fix changes.
- Keep changes within the active task. Avoid unrelated refactors, dependency additions and scope expansion.
- Do not remove or weaken tests to obtain a green build.
- Before claiming success or committing, inspect `git diff --check`, `git diff`, relevant tests, static analysis/build output and the final Git status.
- If a real blocker appears (for example, ambiguous dataset redistribution terms), record it and stop that gated portion. Continue only with clearly independent work that does not bypass the blocker.

## Current task pointer

P0 inference/tokenizer safety is CI-verified on `db7e8eb` (100 upstream Hugging Face parity cases; 52 Flutter tests; debug APK build succeeded). Continue with Issue #4's opt-in, event-driven Android notification intake in observation-only mode, using `docs/CLAUDE_CODE_NEXT_TASK.md` as the execution brief. Preserve originals; never auto-delete, dismiss or mutate source messages. Do not begin model training or final-test evaluation without separate explicit approval.


## Prompting and agent-continuity references

Use Anthropic's current official guidance when shaping complex work:

- [Claude prompting best practices](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices)
- [Claude Code best practices](https://www.anthropic.com/research/claude-code-best-practices)
- [Steering Claude Code with CLAUDE.md, skills, hooks and subagents](https://claude.com/resources/articles/steering-claude-code-skills-hooks-rules-subagents-and-more)

Translate that guidance into project practice: state role and context explicitly; separate task, constraints, evidence and output contract with descriptive sections/XML tags; provide concrete acceptance criteria; use a persistent checklist and Git history across context windows; keep task-specific instructions in the plan/handoff rather than bloating this always-loaded file; and require tool/test evidence before reporting success. Use adaptive reasoning for multi-step engineering work, but avoid unnecessary subagents and speculative scope expansion.
