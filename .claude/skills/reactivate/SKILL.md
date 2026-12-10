---
name: reactivate
description: Run the weatherongooglemaps re-activation harness (planner → generator → documenter → evaluator). Use when the user types /reactivate, optionally with a phase — plan, build [Mx], docs, evaluate, or all.
---

# /reactivate — orchestrate the harness

Arguments: `$ARGUMENTS` (one of `plan`, `build [Mx]`, `docs`, `evaluate`,
`all`; empty = `all`). Read `CLAUDE.md` for the role table.

You are the orchestrator. Delegate each phase to its subagent with the Agent
tool (`subagent_type`: `planner`, `generator`, `documenter`, `evaluator`),
one at a time, and pass only the phase-specific instruction — the agents
read their inputs from `harness/` themselves.

## Phases

1. **plan** → run `planner`. Then show the user the *Summary*, *Decisions
   needed*, and milestone titles from `harness/PLAN.md`, and **stop for
   approval**. Do not start building until the user approves and answers the
   decisions (record their answers in PLAN.md under the decisions section).
2. **build [Mx]** → make sure the working tree is clean, then run `generator`
   for the given milestone (or the next open one). Report the WORKLOG entry.
   If the result is DONE, offer to commit it on the `reactivate/<milestone>`
   branch; commit only when the user agrees. If PARTIAL/BLOCKED, stop and show why.
   Repeat for further milestones only when the user asks.
3. **docs** → run `documenter`; list the files it changed and any
   plan/code mismatches it reported.
4. **evaluate** → run `evaluator`; show the Verdict and the top 3
   recommendations from `harness/EVALUATION.md`, then offer to start the next
   round with `/reactivate plan`.

`all` runs plan → (approval) → build M1 → docs → evaluate, pausing at each
approval point above.

## Guardrails

- Never commit `googlemap.key`, `.env`, `config.local.js` or service-account JSON.
- Never push, open PRs, or touch `main` without the user asking.
- If an agent reports something it could not verify, pass that on as-is.
