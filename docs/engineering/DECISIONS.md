# Engineering Decisions

## D-001 — Persistent, evidence-driven loop
- **Status:** Accepted
- **Decision:** Use a repository-local Claude Code instruction entry point plus a focused `loop-engineering` skill and persistent charter, production criteria, state, decision and verification documents.
- **Rationale:** Long tasks span context windows; durable state prevents lost goals and premature completion.
- **Constraint:** This improves continuity but cannot override model context limits, tool/rate limits or human-only dependencies.

## D-002 — Branch and review before integration
- **Status:** Accepted
- **Decision:** Work on task branches, open PRs, and do not merge until required checks are green and the human owner authorizes it.
- **Rationale:** Production hardening must be reviewable and reversible.

## D-003 — Evidence outranks aspirational documentation
- **Status:** Accepted
- **Decision:** Current source, executable configuration, fresh command output, CI and device evidence outrank README claims and historical estimates.
- **Rationale:** Existing project documents describe a TWA/WASM architecture while current Android implementation and CI are Flutter-oriented. The actual architecture must be reconciled before large implementation work.

## D-004 — No fabricated evaluation or performance claims
- **Status:** Accepted
- **Decision:** Simulated, randomized, estimated and measured values must be clearly distinguished. Only reproducible evaluation on a documented held-out dataset and physical device may support quality/performance claims.
- **Rationale:** Scam detection is safety-relevant; misleading metrics can create false confidence.
