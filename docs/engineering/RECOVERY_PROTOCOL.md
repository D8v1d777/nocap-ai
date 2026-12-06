# Session Recovery Protocol

## Purpose
Resume unfinished engineering work after context exhaustion, rate limits, process termination, device restart or a new Claude Code session without losing the product goal or repeating completed work.

## Resume sequence
1. Read `CLAUDE.md` and the loop-engineering skill.
2. Read the project charter, production criteria, engineering state, decisions and verification log.
3. Inspect `git status --short`, current branch, recent commits and diff. Preserve all existing changes.
4. Re-fetch current CI status and inspect fresh logs for the current commit.
5. Compare actual repository state with the last checkpoint. Re-run any critical check whose evidence is stale, missing or tied to another commit.
6. Identify the highest-priority unfinished task and its acceptance test.
7. Continue implementation; do not restart from phase zero unless the evidence shows the checkpoint is invalid.

## Before yielding or stopping
Persist:
- Current branch and HEAD SHA.
- What changed and exact paths.
- Commands run and exit codes.
- Checks passed, failed and not run.
- Known defects and risks.
- Decisions made and why.
- Human/external blockers, with the exact permission, resource or answer needed.
- One next action precise enough to execute without rediscovery.

## Interruption classes
| Interruption | Required behavior |
|---|---|
| Context window nearing limit | Write checkpoint; leave exact next action. |
| Rate limit/tool quota | Save state and evidence; retry only after available; do not claim completion. |
| CI failure | Capture run URL/log; diagnose and fix on branch. |
| Missing credential/permission | Continue independent work; request only the missing authorization. |
| Missing physical device | Complete code/CI/emulator checks; mark device gates BLOCKED, not passed. |
| Ambiguous product/privacy decision | Stop only the affected decision; continue independent tasks and present evidence/options. |
| External outage | Record source and timestamp; continue work not dependent on the outage. |

## Resume prompt
Use this exact prompt when starting a fresh session:

> Resume Nocap-ai using the repository's loop-engineering protocol. Read CLAUDE.md, the loop-engineering skill, PROJECT_CHARTER.md, PRODUCTION_CRITERIA.md, ENGINEERING_STATE.md, DECISIONS.md, VERIFICATION_LOG.md and RECOVERY_PROTOCOL.md. Inspect git status, branch, HEAD, diff and current CI before trusting the checkpoint. Continue the highest-priority unfinished task, implement and verify it, update persistent state after each meaningful unit, and keep looping. Do not claim completion without fresh evidence. Stop only at verified production readiness or a genuine human/external blocker; if interrupted, leave a complete checkpoint and exact next action.
