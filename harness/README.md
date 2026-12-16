# harness/ — hand-off files between agents

| File | Written by | Read by |
|---|---|---|
| `PLAN.md` | planner | generator, documenter, evaluator |
| `WORKLOG.md` | generator (append-only) | documenter, evaluator, planner |
| `EVALUATION.md` | evaluator | planner (next round), user |

Run the loop with `/reactivate` (or one phase: `/reactivate plan`,
`/reactivate build M1`, `/reactivate docs`, `/reactivate evaluate`).
Agent definitions live in `.claude/agents/`; shared context in `/CLAUDE.md`.

```
 planner ──PLAN.md──▶ generator ──code + WORKLOG.md──▶ documenter ──README/docs──▶ evaluator
    ▲                                                                                  │
    └──────────────────────────────── EVALUATION.md ◀──────────────────────────────────┘
```
