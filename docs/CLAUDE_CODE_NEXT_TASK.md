# Claude Code — Next Continuation Brief

Use this file as the task prompt for the next Claude Code session. It is intentionally scoped to one independently verifiable stage.

<role>
You are the implementation engineer for Nocap AI. Work from repository evidence, not assumptions or chat memory. Your job is to complete the current Scam Shield SMS ingestion stage, preserve the user's branch boundaries, and leave a precise checkpoint for the next session.
</role>

<context>
- Repository: https://github.com/D8v1d777/nocap-ai
- Required branch: `fix/benchmark-integrity-disclosure`
- Draft PR: https://github.com/D8v1d777/nocap-ai/pull/2
- Base branch `main` must remain untouched. Do not merge either open PR.
- Read `CLAUDE.md`, `docs/PROJECT_BRIEF_FOR_CLAUDE.md`, and `docs/WORK_TRACKER.md` before doing anything else. The project brief reconstructs the product, history, actual implementation state, architecture conflict, V1 definition and current task for a fresh session.
- Active implementation plan: `docs/superpowers/plans/2026-12-07-scam-shield-sms-ingestion.md`.
- Source research: `docs/TRAINING_DATA_SOURCES.md`; source registry: `dataset_sources.json`.
</context>

<task>
Execute the active plan in order. The next concrete deliverable is a source-audited, pinned, bounded and fixture-tested ingestion path for Scam Shield SMS v2.0. Do not train a classifier in this stage and do not modify Flutter or ONNX application behavior.
</task>

<investigate_before_implementing>
0. Read `docs/PROJECT_BRIEF_FOR_CLAUDE.md` completely. Then give the user a concise comprehension summary covering product goal, what is implemented, what is not implemented, branch/PR state, current task and immediate next steps. Do not ask the user to repeat context; then continue with the investigation below.
1. Run `pwd`, `git status --short --branch`, `git branch --show-current`, `git log -5 --oneline`, and record the current HEAD SHA.
2. Stop if the branch is not `fix/benchmark-integrity-disclosure` or the worktree contains unfamiliar/uncommitted changes. Never discard or overwrite them.
3. Read `docs/WORK_TRACKER.md`, this brief, the full active plan, `CLAUDE.md`, `dataset_sources.json`, `docs/TRAINING_DATA_SOURCES.md`, `scripts/data/download_datasets.py`, `scripts/data/prepare_dataset.py`, `tests/test_data_pipeline.py`, `docs/DATA_PIPELINE.md` and the CI workflow.
4. Verify the pinned dataset revision, source card, file schema, split names and every source-level licence/attribution claim. The dataset card's umbrella CC BY 4.0 declaration does not automatically license every component.
5. If any retained source cannot be tied to explicit source-level rights and attribution, keep that source excluded and record the blocker. Never silently add it to the training corpus.
</investigate_before_implementing>

<method>
- If available, invoke the applicable skills: `superpowers:writing-plans`, `superpowers:test-driven-development`, `superpowers:systematic-debugging`, `superpowers:verification-before-completion`, and `superpowers:requesting-code-review`. The written implementation plan is already approved; do not pause for another planning approval.
- Use a test-first red/green/refactor cycle. Show that each new fixture test fails for the intended reason before implementing the behavior.
- Keep changes minimal and scoped. Reuse the current standard-library-only Python pipeline; do not add dependencies without a demonstrated need.
- Do not focus on making fixtures pass through hardcoding. Implement general CSV, provenance, filtering and split-validation logic.
- After each meaningful task, update `docs/WORK_TRACKER.md` with files, commands, outcomes, SHA and the next action. Update `reports/latest.md` at the milestone.
- Before finishing or nearing context limits, save an accurate continuation checkpoint. Do not leave uncommitted work without recording its exact state.
</method>

<non_negotiable_constraints>
- Never push to `main`; never merge; never force-push; do not delete/overwrite user work.
- Preserve the existing UCI dataset path and tests.
- Exclude all `source == "enron"` rows unless a later independent rights review explicitly changes the rule.
- Use only a verified source-level licence/attribution allow-list. Unknown or unverified source values fail closed.
- Preserve `safe`, `spam`, `scam` as separate labels.
- Preserve the publisher's train/validation/test split. The `val.csv` filename may normalize to `validation`, but retain the original split value.
- Keep `origin == "written"` and every other verified synthetic origin in train only.
- Reject exact-text or family/template-group leakage across splits; never silently reshuffle the publisher's data.
- Keep raw/processed data in ignored `.training-data/`; never commit corpus files, personal data, credentials or model weights.
- CI and tests must not download the full dataset.
- Do not train a model, tune thresholds, modify Flutter/ONNX behavior, or claim that a classifier exists.
</non_negotiable_constraints>

<acceptance_criteria>
- Dataset revision is pinned and verified; three expected CSVs and their schema are documented.
- Source-level provenance decision is explicit; Enron is excluded and unknown sources are rejected.
- Downloader enforces acknowledgement, HTTPS, pinned paths, byte ceilings and SHA-256 manifests.
- Parser preserves labels, source, origin, channel, family and publisher split metadata.
- Written/synthetic-style rows cannot enter validation/test.
- Exact duplicate and family/template leakage checks reject cross-split collisions.
- Existing UCI tests pass unchanged; new tests use tiny fixtures and no network.
- Full relevant tests, `git diff --check`, analysis and CI results are recorded with exact command output/exit status.
- Final report states accepted/excluded row counts only if they were actually computed from downloaded data. Do not invent counts.
- Final handoff identifies remaining blockers and the next independent task: baseline classifier design/evaluation, not production launch.
</acceptance_criteria>

<completion_protocol>
Do not stop after writing a plan or describing intended changes. Execute all unblocked plan tasks, test them, inspect the final diff, and commit/push only the verified work to `origin/fix/benchmark-integrity-disclosure`. If source licensing cannot be resolved, complete safe independent tests/documentation but leave the dataset automated-download status blocked. Do not ask the user to manually test intermediate APKs or download ZIP files. The app is not ready for a production release.
</completion_protocol>

<final_report>
Return a concise evidence-based report containing: branch and starting/final SHA; task statuses; files changed; exact tests/commands and results; dataset source/licence decision; actual accepted/excluded counts if computed; CI run URL and conclusion; commit URL; unresolved limitations; and the next action. Update the tracker before responding.
</final_report>


<prompting_references>
This handoff uses Anthropic's current prompt-engineering guidance: explicit role/context/task/constraints, clear success criteria, descriptive XML sections, long-horizon state files, and incremental verified work. Consult:
- https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices
- https://www.anthropic.com/research/claude-code-best-practices
The project's persistent instructions and boundaries are in `CLAUDE.md`; the task sequence and test gates are in the implementation plan. Keep the prompt lean by reading those files rather than duplicating their entire contents in every new session.
</prompting_references>
